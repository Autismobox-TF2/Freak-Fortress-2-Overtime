/*
	Keeps the files that File Stream sends off the line between the game server and a VPS that passes the
	traffic on. One program for both ends:

	  relay home QUEUE VPS-ADDRESS PORT LIST...		on the machine of the game servers
	  relay vps QUEUE OWN-ADDRESS PORT HOME-ADDRESS FOLDER [MB]	on the VPS
	  relay check QUEUE OWN-ADDRESS PORT			on the VPS, before the first time: can it change packets here?

	Home looks for pieces of known files in the packets, takes the piece out and puts a note in its place.
	The VPS has the same files, puts the piece back and sends on exactly the packet that the game server made.
	Players notice nothing of it, and the plugin doesn't know about it.

	What happens when something breaks:
	- A program isn't running: the kernel passes everything on as it is ("bypass" in the rules).
	- The VPS doesn't answer for a second: home stops making notes.
	- The notes don't get to the program on the VPS, for example because its rule is wrong: home stops after 2 seconds.
	- A note that isn't put back is thrown away by the player's computer, because its checksum is wrong on purpose.
	  The plugin sends that part again.
	- A rebuilt packet that differs is thrown away, and home doesn't use that file any more.
	- A file gets shorter while it's in use: the missing part reads as zeros, until home sees that the file changed.

	One thread only handles packets, so they never wait for the disk or for the other files. The main thread does the rest.

	Packets reach it through NFQUEUE, see README.md for the rules. LIST is tf/streamcache/files.txt of a game server.
*/
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/netlink.h>
#include <linux/netfilter.h>
#include <linux/netfilter/nfnetlink.h>
#include <linux/netfilter/nfnetlink_queue.h>
#include <linux/openat2.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/random.h>
#include <sys/resource.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

#define PART		256				// The game cuts files in parts of this size
#define KEY			16				// Bytes that have to be the same before the rest is compared
#define SMALLEST	96				// A shorter piece isn't worth a note
#define SEARCH_FROM	300				// Smaller packets have no part in them
#define MAGIC		0x4E53467Fu
#define WRONG		0x5A5A			// How much the checksum of a note is off
#define NOTE		23
#define LINE_MOST	1420			// The largest packet of a WireGuard line. A note without a piece makes a packet longer
#define MAXFILES	200000
#define MAXPACKET	65535
#define FLOWS		4096
#define PUSH_RATE	1500000.0		// Bytes per second, for files that the VPS doesn't have yet
#define MAXFILE		(256u << 20)
#define FOLDER_MB	1024			// The most that the VPS keeps, when it isn't told otherwise
#define KEEP_FREE	(1536ull << 20)	// The VPS leaves this much of its disk alone
#define VPS_MEMORY	(64u << 20)		// The program on the VPS stops before it takes more. Files don't count, the kernel can drop those

typedef struct
{
	char *path;
	int root;			// Which list it came from
	const uint8_t *data;
	uint32_t size;
	struct timespec changed;
	uint8_t hash[32];
	int state;			// STATE_
	uint32_t pushed;
	uint32_t name;		// Hash of the path, to find it fast
} File;

enum
{
	STATE_OFF,			// Don't use it
	STATE_NEW,			// Still has to be read
	STATE_READ,
	STATE_TOLD,			// The VPS knows about it
	STATE_MOVING,		// The VPS doesn't have it yet
	STATE_READY,		// The VPS has it
	STATE_WRONG			// A packet was put back wrong
};

typedef struct
{
	uint32_t file;		// Plus one, 0 for an empty place
	uint32_t part;
} Entry;

static File Files[MAXFILES];
static uint32_t FileCount;
#define BLOOM_BITS 23

typedef struct
{
	Entry *list;
	uint32_t mask, used;
	uint8_t bloom[1 << (BLOOM_BITS - 3)];
} Index;

// Between the threads. A thing that isn't in use any more stays for a while, until the other thread is surely done with it
#define GET(x)		__atomic_load_n(&(x), __ATOMIC_ACQUIRE)
#define SET(x, y)	__atomic_store_n(&(x), y, __ATOMIC_RELEASE)
#define PAUSE		1.0
static Index *Current;
static int Home, Checking, Session, Wrongs;
static uint64_t AliveUntil;		// In milliseconds. No notes after this
static int Lost;				// The notes don't arrive, so no more of them until the line opens again

static int Queue = -1, Line = -1;
static double HeardAt, NotesAt[FLOWS];
static unsigned long long Packets, Notes, Empty, BytesIn, BytesOut, Bad, Unknown;

// A place behind the new end of a file that was overwritten. Without this the kernel would end the program
static void Shorter(int number, siginfo_t *info, void *nothing)
{
	static long page;
	if(!page)
		page = sysconf(_SC_PAGESIZE);
	void *place = (void *)((uintptr_t)info->si_addr & ~(uintptr_t)(page - 1));
	if(info->si_code != BUS_ADRERR || mmap(place, page, PROT_READ, MAP_PRIVATE | MAP_ANONYMOUS | MAP_FIXED, -1, 0) == MAP_FAILED)
	{
		signal(SIGBUS, SIG_DFL);
		raise(SIGBUS);
	}
}

static double Now(void)
{
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return t.tv_sec + t.tv_nsec / 1e9;
}

static uint64_t Millis(void)
{
	return Now() * 1000;
}

static void Log(const char *format, ...)
{
	char stamp[32];
	time_t now = time(NULL);
	strftime(stamp, sizeof(stamp), "%F %T", localtime(&now));
	printf("%s ", stamp);
	va_list args;
	va_start(args, format);
	vprintf(format, args);
	va_end(args);
	putchar('\n');
	fflush(stdout);
}

static void Die(const char *what)
{
	Log("%s: %s", what, strerror(errno));
	exit(1);
}

/* SHA-256, so both ends surely have the same file */

static const uint32_t K[64] =
{
	0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,
	0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,
	0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,
	0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,
	0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,
	0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
};

static void HashBlock(uint32_t h[8], const uint8_t *p)
{
	#define ROR(x, n) ((x) >> (n) | (x) << (32 - (n)))
	uint32_t w[64], s[8];
	for(int i = 0; i < 16; i++)
		w[i] = (uint32_t)p[i * 4] << 24 | p[i * 4 + 1] << 16 | p[i * 4 + 2] << 8 | p[i * 4 + 3];
	for(int i = 16; i < 64; i++)
		w[i] = w[i - 16] + w[i - 7] + (ROR(w[i - 15], 7) ^ ROR(w[i - 15], 18) ^ w[i - 15] >> 3)
			+ (ROR(w[i - 2], 17) ^ ROR(w[i - 2], 19) ^ w[i - 2] >> 10);

	memcpy(s, h, 32);
	for(int i = 0; i < 64; i++)
	{
		uint32_t a = s[7] + (ROR(s[4], 6) ^ ROR(s[4], 11) ^ ROR(s[4], 25)) + ((s[4] & s[5]) ^ (~s[4] & s[6])) + K[i] + w[i];
		uint32_t b = (ROR(s[0], 2) ^ ROR(s[0], 13) ^ ROR(s[0], 22)) + ((s[0] & s[1]) ^ (s[0] & s[2]) ^ (s[1] & s[2]));
		memmove(s + 1, s, 28);
		s[4] += a;
		s[0] = a + b;
	}
	for(int i = 0; i < 8; i++)
		h[i] += s[i];
}

static void Hash(const uint8_t *data, uint64_t size, uint8_t out[32])
{
	uint32_t h[8] = {0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19};
	uint64_t at = 0;
	for(; at + 64 <= size; at += 64)
		HashBlock(h, data + at);

	uint8_t end[128] = {0};
	uint64_t left = size - at, length = left < 56 ? 64 : 128;
	memcpy(end, data + at, left);
	end[left] = 0x80;
	for(int i = 0; i < 8; i++)
		end[length - 1 - i] = size * 8 >> i * 8;
	HashBlock(h, end);
	if(length == 128)
		HashBlock(h, end + 64);
	for(int i = 0; i < 32; i++)
		out[i] = h[i / 4] >> (24 - i % 4 * 8);
}

static uint32_t Check(const uint8_t *data, uint32_t size)
{
	uint64_t sum = 0x9E3779B97F4A7C15ull ^ size, word;
	for(; size >= 8; data += 8, size -= 8)
	{
		memcpy(&word, data, 8);
		sum = (sum ^ word) * 0xFF51AFD7ED558CCDull;
		sum ^= sum >> 32;
	}
	word = 0;
	memcpy(&word, data, size);
	sum = (sum ^ word) * 0xC4CEB9FE1A85EC53ull;
	return sum ^ sum >> 32;
}

/* Finding pieces */

static uint64_t KeyOf(const uint8_t *data)
{
	uint64_t a, b;
	memcpy(&a, data, 8);
	memcpy(&b, data + 8, 8);
	a = (a ^ b * 0x9E3779B97F4A7C15ull) * 0xFF51AFD7ED558CCDull;
	return a ^ a >> 29;
}

static int AllSame(const uint8_t *data)
{
	return !memcmp(data, data + 1, KEY - 1);
}

// Only files that the VPS has are in it
static void IndexBuild(void)
{
	static Index *old;
	if(old)
	{
		free(old->list);
		free(old);
	}

	uint64_t parts = 0;
	for(uint32_t i = 0; i < FileCount; i++)
		if(GET(Files[i].state) == STATE_READY)
			parts += Files[i].size / PART + 1;

	uint32_t size = 1 << 12;
	while(size < parts * 2)
		size *= 2;
	Index *index = calloc(1, sizeof(Index));
	if(!index || !(index->list = calloc(size, sizeof(Entry))))
		Die("no memory");
	index->mask = size - 1;

	for(uint32_t i = 0; i < FileCount; i++)
	{
		if(GET(Files[i].state) != STATE_READY)
			continue;
		for(uint32_t part = 0; (uint64_t)part * PART + KEY <= Files[i].size; part++)
		{
			const uint8_t *data = Files[i].data + (size_t)part * PART;
			if(AllSame(data))
				continue;
			uint64_t key = KeyOf(data);
			uint32_t at = key & index->mask;
			while(index->list[at].file)
				at = (at + 1) & index->mask;
			index->list[at] = (Entry){i + 1, part};
			index->used++;
			key >>= 64 - BLOOM_BITS;
			index->bloom[key >> 3] |= 1 << (key & 7);
		}
	}
	old = Current;
	SET(Current, index);
}

typedef struct
{
	uint32_t file, place;
	uint16_t at, length;
	uint8_t bits;
} Piece;

// The game writes bits lowest first, so a piece can start in the middle of a byte
static void Shift(const uint8_t *in, uint32_t size, int bits, uint8_t *out)
{
	if(!bits)
	{
		memcpy(out, in, size);
		return;
	}

	uint32_t i = 0;
	uint64_t word;
	for(; i + 9 <= size; i += 8)
	{
		memcpy(&word, in + i, 8);
		word = word >> bits | (uint64_t)in[i + 8] << (64 - bits);
		memcpy(out + i, &word, 8);
	}
	for(; i < size; i++)
		out[i] = in[i] >> bits | (i + 1 < size ? in[i + 1] << (8 - bits) : 0);
}

static int Find(const uint8_t *packet, uint32_t size, Piece *best)
{
	static uint8_t view[MAXPACKET + 8];
	static int last;
	const Index *index = GET(Current);
	best->length = 0;
	if(!index || !index->used)
		return 0;

	for(int turn = 0; turn < 8; turn++)
	{
		int bits = (last + turn) & 7;
		uint32_t usable = size - (bits ? 1 : 0);
		Shift(packet, size, bits, view);
		for(uint32_t at = 0; at + KEY <= usable; at++)
		{
			uint64_t key = KeyOf(view + at), bloom = key >> (64 - BLOOM_BITS);
			if(!(index->bloom[bloom >> 3] >> (bloom & 7) & 1))
				continue;

			// Files can have the same part, so try a few
			int tries = 0;
			for(uint32_t i = key & index->mask; index->list[i].file && tries < 32; i = (i + 1) & index->mask, tries++)
			{
				const Entry *entry = &index->list[i];
				const File *file = &Files[entry->file - 1];
				uint32_t place = entry->part * PART;
				if(GET(file->state) != STATE_READY || memcmp(file->data + place, view + at, KEY))
					continue;

				uint32_t back = 0, length = KEY;
				while(back < at && back < place && view[at - back - 1] == file->data[place - back - 1])
					back++;
				while(at + length < usable && place + length < file->size && view[at + length] == file->data[place + length])
					length++;
				if(back + length > best->length)
					*best = (Piece){entry->file - 1, place - back, at - back, back + length, bits};
			}
			if(best->length >= PART)
				break;
		}
		if(best->length >= PART)
			break;
	}

	if(best->length < SMALLEST)
		return 0;
	last = best->bits;
	return 1;
}

// Copies bits, lowest first. The place behind the last bit has to be zero already
static void CopyBits(uint8_t *to, uint32_t toBit, const uint8_t *from, uint32_t fromBit, uint32_t count)
{
	while(count)
	{
		if(!(toBit & 7) && !(fromBit & 7) && count >= 8)
		{
			memcpy(to + toBit / 8, from + fromBit / 8, count / 8);
			toBit += count & ~7u;
			fromBit += count & ~7u;
			count &= 7;
			continue;
		}
		uint32_t take = 8 - (toBit & 7);
		if(take > 8 - (fromBit & 7))
			take = 8 - (fromBit & 7);
		if(take > count)
			take = count;
		to[toBit / 8] |= (from[fromBit / 8] >> (fromBit & 7) & ((1 << take) - 1)) << (toBit & 7);
		toBit += take;
		fromBit += take;
		count -= take;
	}
}

static void Put(uint8_t *to, uint32_t value, int bytes)
{
	for(int i = 0; i < bytes; i++)
		to[i] = value >> i * 8;
}

static uint32_t Take(const uint8_t *from, int bytes)
{
	uint32_t value = 0;
	for(int i = 0; i < bytes; i++)
		value |= (uint32_t)from[i] << i * 8;
	return value;
}

// Note: magic 4, session 2, bits 1, at 2, length 2, file 4, place 4, check of the whole packet 4. Then what is left of the packet
static uint32_t MakeNote(const uint8_t *packet, uint32_t size, const Piece *piece, uint8_t *out)
{
	uint32_t left = size - piece->length;
	Put(out, MAGIC, 4);
	Put(out + 4, GET(Session), 2);
	out[6] = piece->bits;
	Put(out + 7, piece->at, 2);
	Put(out + 9, piece->length, 2);
	Put(out + 11, piece->file, 4);
	Put(out + 15, piece->place, 4);
	Put(out + 19, Check(packet, size), 4);

	uint32_t before = piece->at * 8 + piece->bits, after = before + piece->length * 8;
	memset(out + NOTE, 0, left);
	CopyBits(out + NOTE, 0, packet, 0, before);
	CopyBits(out + NOTE, before, packet, after, size * 8 - after);
	return NOTE + left;
}

// 0 when it can't be put back
static uint32_t PutBack(const uint8_t *note, uint32_t size, uint8_t *out)
{
	uint32_t bits = note[6], at = Take(note + 7, 2), length = Take(note + 9, 2), number = Take(note + 11, 4), place = Take(note + 15, 4);
	uint32_t left = size - NOTE, whole = left + length, before = at * 8 + bits;
	if(!GET(Session) || (int)Take(note + 4, 2) != GET(Session) || bits > 7 || before > left * 8 || whole > 1472)
	{
		Unknown++;
		return 0;
	}
	if(length && (number >= GET(FileCount) || GET(Files[number].state) != STATE_READY || place > Files[number].size || length > Files[number].size - place))
	{
		Unknown++;
		return 0;
	}

	memset(out, 0, whole);
	CopyBits(out, 0, note + NOTE, 0, before);
	if(length)
		CopyBits(out, before, Files[number].data + place, 0, length * 8);
	CopyBits(out, before + length * 8, note + NOTE, before, left * 8 - before);
	if(Check(out, whole) == Take(note + 19, 4))
		return whole;

	Bad++;
	if(length)
	{
		SET(Files[number].state, STATE_WRONG);
		SET(Wrongs, 1);
	}
	return 0;
}

/* Packets from the kernel */

static uint32_t Sum(const uint8_t *data, uint32_t size, uint32_t sum)
{
	for(; size > 1; data += 2, size -= 2)
		sum += data[0] << 8 | data[1];
	return size ? sum + (data[0] << 8) : sum;
}

static uint16_t Fold(uint32_t sum)
{
	while(sum >> 16)
		sum = (sum & 0xFFFF) + (sum >> 16);
	return sum;
}

// The sum over the whole datagram, 0xFFFF when its checksum is right
static uint16_t UdpSum(const uint8_t *ip, uint32_t header, uint32_t size)
{
	return Fold(Sum(ip + header, size, Sum(ip + 12, 8, 17 + size)));
}

// A new packet with the same addresses and other contents behind the UDP header
static void Finish(uint8_t *ip, uint32_t header, uint32_t payload, int note)
{
	uint32_t total = header + 8 + payload;
	ip[2] = total >> 8;
	ip[3] = total;
	ip[10] = ip[11] = 0;
	uint16_t sum = ~Fold(Sum(ip, header, 0));
	ip[10] = sum >> 8;
	ip[11] = sum;

	uint8_t *udp = ip + header;
	udp[4] = (payload + 8) >> 8;
	udp[5] = payload + 8;
	udp[6] = udp[7] = 0;
	sum = ~UdpSum(ip, header, payload + 8);
	if(note)
		sum = Fold((uint32_t)sum + WRONG);
	if(!sum)
		sum = 0xFFFF;
	udp[6] = sum >> 8;
	udp[7] = sum;
}

// Returns the size of the new packet in out, 0 to leave it as it is, -1 to throw it away
static int HomePacket(const uint8_t *ip, uint32_t size, uint8_t *out)
{
	uint32_t header = (ip[0] & 15) * 4;
	if(size < header + 8 || ip[0] >> 4 != 4 || ip[9] != 17 || ((ip[6] << 8 | ip[7]) & 0x3FFF))
		return 0;

	const uint8_t *data = ip + header + 8;
	uint32_t length = size - header - 8;
	Packets++;
	BytesIn += size;
	BytesOut += size;

	double now = Now();
	if(!GET(Session) || GET(Lost) || Millis() > GET(AliveUntil))
		return 0;

	uint32_t flow = (Take(ip + 16, 4) * 2654435761u ^ Take(ip + header, 4) * 40503u) >> 20;
	Piece piece = {0};
	if(length >= SEARCH_FROM && length <= 1400 && Find(data, length, &piece))
	{
		NotesAt[flow] = now;
		Notes++;
	}
	else
	{
		// The packets that go through the VPS's program are a little slower than others, and TF2 throws away what comes
		// too late. So for a moment all packets of this player take the same way
		if(now - NotesAt[flow] > 0.25 || size + NOTE > LINE_MOST)
			return 0;
		piece = (Piece){0};
		Empty++;
	}

	memcpy(out, ip, header + 8);
	uint32_t payload = MakeNote(data, length, &piece, out + header + 8);
	Finish(out, header, payload, 1);
	BytesOut -= (int)length - (int)payload;
	return header + 8 + payload;
}

static int VpsPacket(const uint8_t *ip, uint32_t size, uint8_t *out)
{
	uint32_t header = (ip[0] & 15) * 4;
	if(size < header + 8 + NOTE || ip[0] >> 4 != 4 || ip[9] != 17 || ((ip[6] << 8 | ip[7]) & 0x3FFF))
		return 0;

	const uint8_t *data = ip + header + 8;
	if(Take(data, 4) != MAGIC || UdpSum(ip, header, size - header) != WRONG)
		return 0;	// A packet of a game that only looks like a note

	Packets++;
	BytesIn += size;
	memcpy(out, ip, header + 8);
	uint32_t payload = PutBack(data, size - header - 8, out + header + 8);
	if(!payload)
		return -1;

	Notes++;
	Finish(out, header, payload, 0);
	BytesOut += header + 8 + payload;
	return header + 8 + payload;
}

// Answers a mark with a longer packet, so it's clear that packets can be changed and grow
static int CheckPacket(const uint8_t *ip, uint32_t size, uint8_t *out)
{
	uint32_t header = (ip[0] & 15) * 4;
	if(size < header + 12 || ip[0] >> 4 != 4 || ip[9] != 17 || Take(ip + header + 8, 4) != MAGIC)
		return 0;

	Packets++;
	memcpy(out, ip, header + 8);
	memset(out + header + 8, 'x', 1200);
	Finish(out, header, 1200, 0);
	return header + 8 + 1200;
}

static void Netlink(int type, int queue, uint32_t id, const void *attributes, uint32_t size)
{
	static uint8_t buffer[MAXPACKET + 512];
	struct nlmsghdr *head = (struct nlmsghdr *)buffer;
	struct nfgenmsg *gen = NLMSG_DATA(head);
	memset(buffer, 0, NLMSG_LENGTH(sizeof(*gen)));
	head->nlmsg_type = NFNL_SUBSYS_QUEUE << 8 | type;
	head->nlmsg_flags = NLM_F_REQUEST | (type == NFQNL_MSG_CONFIG ? NLM_F_ACK : 0);
	gen->res_id = htons(queue);
	memcpy(buffer + NLMSG_LENGTH(sizeof(*gen)), attributes, size);
	head->nlmsg_len = NLMSG_LENGTH(sizeof(*gen)) + size;
	head->nlmsg_seq = id;
	if(send(Queue, buffer, head->nlmsg_len, 0) < 0)
		Log("could not answer the kernel: %s", strerror(errno));
}

static uint32_t Attribute(uint8_t *to, int type, const void *data, uint32_t size)
{
	struct nlattr *head = (struct nlattr *)to;
	head->nla_type = type;
	head->nla_len = NLA_HDRLEN + size;
	memcpy(to + NLA_HDRLEN, data, size);
	memset(to + NLA_HDRLEN + size, 0, NLA_ALIGN(size) - size);
	return NLA_HDRLEN + NLA_ALIGN(size);
}

static void Configure(int queue, const void *attributes, uint32_t size)
{
	uint8_t answer[4096];
	Netlink(NFQNL_MSG_CONFIG, queue, 1, attributes, size);
	if(recv(Queue, answer, sizeof(answer), 0) < 0)
		Die("queue");
	struct nlmsghdr *head = (struct nlmsghdr *)answer;
	if(head->nlmsg_type == NLMSG_ERROR && (errno = -((struct nlmsgerr *)NLMSG_DATA(head))->error))
		Die("queue");
}

static void OpenQueue(int number)
{
	Queue = socket(AF_NETLINK, SOCK_RAW | SOCK_CLOEXEC, NETLINK_NETFILTER);
	struct sockaddr_nl own = {.nl_family = AF_NETLINK};
	if(Queue < 0 || bind(Queue, (struct sockaddr *)&own, sizeof(own)))
		Die("netlink");

	int size = Home ? 8 << 20 : 2 << 20, on = 1;
	if(setsockopt(Queue, SOL_SOCKET, SO_RCVBUFFORCE, &size, sizeof(size)))
		setsockopt(Queue, SOL_SOCKET, SO_RCVBUF, &size, sizeof(size));
	setsockopt(Queue, SOL_NETLINK, NETLINK_NO_ENOBUFS, &on, sizeof(on));

	uint8_t buffer[64];
	struct nfqnl_msg_config_cmd command = {.command = NFQNL_CFG_CMD_BIND, .pf = htons(AF_INET)};
	Configure(number, buffer, Attribute(buffer, NFQA_CFG_CMD, &command, sizeof(command)));

	struct nfqnl_msg_config_params params = {.copy_range = htonl(MAXPACKET), .copy_mode = NFQNL_COPY_PACKET};
	uint32_t length = Attribute(buffer, NFQA_CFG_PARAMS, &params, sizeof(params));
	uint32_t most = htonl(Home ? 8192 : 1024), flags = htonl(NFQA_CFG_F_FAIL_OPEN);
	length += Attribute(buffer + length, NFQA_CFG_QUEUE_MAXLEN, &most, 4);
	length += Attribute(buffer + length, NFQA_CFG_FLAGS, &flags, 4);
	length += Attribute(buffer + length, NFQA_CFG_MASK, &flags, 4);
	Configure(number, buffer, length);
}

static void ReadQueue(void)
{
	static uint8_t buffer[1 << 17], out[MAXPACKET + 512], answer[MAXPACKET + 512];
	for(int turn = 0; turn < 64; turn++)
	{
		ssize_t size = recv(Queue, buffer, sizeof(buffer), MSG_DONTWAIT);
		if(size <= 0)
			return;

		for(struct nlmsghdr *head = (struct nlmsghdr *)buffer; NLMSG_OK(head, size); head = NLMSG_NEXT(head, size))
		{
			if(head->nlmsg_type != (NFNL_SUBSYS_QUEUE << 8 | NFQNL_MSG_PACKET))
				continue;

			struct nfgenmsg *gen = NLMSG_DATA(head);
			uint8_t *at = (uint8_t *)gen + NLMSG_ALIGN(sizeof(*gen)), *end = (uint8_t *)head + head->nlmsg_len, *packet = NULL;
			uint32_t length = 0, id = 0;
			while(at + NLA_HDRLEN <= end)
			{
				struct nlattr *part = (struct nlattr *)at;
				if(part->nla_len < NLA_HDRLEN || at + part->nla_len > end)
					break;
				if((part->nla_type & NLA_TYPE_MASK) == NFQA_PACKET_HDR)
					id = ((struct nfqnl_msg_packet_hdr *)(at + NLA_HDRLEN))->packet_id;
				else if((part->nla_type & NLA_TYPE_MASK) == NFQA_PAYLOAD)
				{
					packet = at + NLA_HDRLEN;
					length = part->nla_len - NLA_HDRLEN;
				}
				at += NLA_ALIGN(part->nla_len);
			}

			int made = packet && length >= 28 ? (Checking ? CheckPacket : Home ? HomePacket : VpsPacket)(packet, length, out) : 0;
			struct nfqnl_msg_verdict_hdr verdict = {.verdict = htonl(made < 0 ? NF_DROP : NF_ACCEPT), .id = id};
			uint32_t used = Attribute(answer, NFQA_VERDICT_HDR, &verdict, sizeof(verdict));
			if(made > 0)
				used += Attribute(answer + used, NFQA_PAYLOAD, out, made);
			Netlink(NFQNL_MSG_VERDICT, ntohs(gen->res_id), 0, answer, used);
		}
	}
}

static void *PacketThread(void *nothing)
{
	struct pollfd wait = {Queue, POLLIN, 0};
	for(;;)
	{
		if(poll(&wait, 1, -1) > 0)
			ReadQueue();
	}
	return nothing;
}

/* The line between the two programs. Home: 'F' number size hash, 'D' number size bytes. VPS: 'S' session, 'P' every
   quarter of a second with how many notes it saw, 'W' number (send it), 'H' number (have it), 'X' number (differs) */

static uint8_t *OutBuffer, InBuffer[1 << 17];
static uint32_t OutUsed, OutSize, InUsed;

static void Say(const void *data, uint32_t size)
{
	if(OutUsed + size > OutSize)
	{
		OutSize = (OutUsed + size) * 2;
		OutBuffer = realloc(OutBuffer, OutSize);
		if(!OutBuffer)
			Die("no memory");
	}
	memcpy(OutBuffer + OutUsed, data, size);
	OutUsed += size;
}

static void SayNumber(char kind, uint32_t number)
{
	uint8_t message[5] = {kind};
	Put(message + 1, number, 4);
	Say(message, 5);
}

static void Hang(const char *why)
{
	if(Line == -1)
		return;
	Log("line closed: %s", why);
	SET(Session, 0);
	close(Line);
	Line = -1;
	OutUsed = InUsed = 0;
}

static void Flush(void)
{
	if(Line == -1 || !OutUsed)
		return;
	ssize_t sent = send(Line, OutBuffer, OutUsed, MSG_NOSIGNAL | MSG_DONTWAIT);
	if(sent < 0 && errno != EAGAIN)
		Hang(strerror(errno));
	else if(sent > 0)
	{
		OutUsed -= sent;
		memmove(OutBuffer, OutBuffer + sent, OutUsed);
	}
}

static void SetLine(int line)
{
	int on = 1;
	Line = line;
	HeardAt = Now();
	OutUsed = InUsed = 0;
	setsockopt(Line, IPPROTO_TCP, TCP_NODELAY, &on, sizeof(on));
	fcntl(Line, F_SETFL, O_NONBLOCK);
}

static int ReadLine(void)
{
	ssize_t size = recv(Line, InBuffer + InUsed, sizeof(InBuffer) - InUsed, MSG_DONTWAIT);
	if(size == 0 || (size < 0 && errno != EAGAIN))
	{
		Hang(size ? strerror(errno) : "the other side stopped");
		return 0;
	}
	if(size > 0)
		InUsed += size;
	return size > 0;
}

static void Eat(uint32_t size)
{
	InUsed -= size;
	memmove(InBuffer, InBuffer + size, InUsed);
}

/* Home */

typedef struct
{
	char *path;
	int folder;		// The game's folder, tf
	struct timespec changed;
} List;

static List Lists[64];
static int ListCount;

static int OpenInside(int folder, const char *path)
{
	// The list comes from a game server, so it must not reach other files of this machine
	struct open_how how = {.flags = O_RDONLY | O_CLOEXEC | O_NONBLOCK, .resolve = RESOLVE_BENEATH | RESOLVE_NO_SYMLINKS};
	return syscall(SYS_openat2, folder, path, &how, sizeof(how));
}

static void Load(uint32_t number)
{
	File *file = &Files[number];
	SET(file->state, STATE_OFF);
	int f = OpenInside(Lists[file->root].folder, file->path);
	struct stat info;
	if(f < 0)
		return;
	if(!fstat(f, &info) && S_ISREG(info.st_mode) && info.st_size >= PART && info.st_size <= MAXFILE)
	{
		void *data = mmap(NULL, info.st_size, PROT_READ, MAP_SHARED, f, 0);
		if(data != MAP_FAILED)
		{
			file->data = data;
			file->size = info.st_size;
			file->changed = info.st_mtim;
			Hash(file->data, file->size, file->hash);
			SET(file->state, STATE_READ);
		}
	}
	close(f);
}

static void ReadList(int number)
{
	FILE *list = fopen(Lists[number].path, "r");
	char path[512];
	if(!list)
		return;
	while(fgets(path, sizeof(path), list))
	{
		path[strcspn(path, "\r\n")] = 0;
		uint32_t name = Check((uint8_t *)path, strlen(path)) + number, i = 0;
		while(i < FileCount && (Files[i].name != name || Files[i].root != number || strcmp(Files[i].path, path)))
			i++;
		if(!path[0] || i < FileCount || FileCount == MAXFILES)
			continue;
		Files[FileCount] = (File){.path = strdup(path), .root = number, .name = name, .state = STATE_NEW};
		SET(FileCount, FileCount + 1);
	}
	fclose(list);
}

static int Stale = 1;		// The index has to be built again

static void HomeSecond(void)
{
	static uint32_t next;
	static struct { void *data; uint32_t size; double when; } gone[256];
	struct stat info;
	double now = Now();

	for(int i = 0; i < 256; i++)
	{
		if(gone[i].data && now - gone[i].when > PAUSE * 3)
		{
			munmap(gone[i].data, gone[i].size);
			gone[i].data = NULL;
		}
	}

	for(int i = 0; i < ListCount; i++)
	{
		if(!stat(Lists[i].path, &info) && memcmp(&info.st_mtim, &Lists[i].changed, sizeof(info.st_mtim)))
		{
			Lists[i].changed = info.st_mtim;
			ReadList(i);
		}
	}

	for(int i = 0; i < 2000 && i < (int)FileCount; i++, next = (next + 1) % FileCount)
	{
		File *file = &Files[next];
		if(!file->data)
			continue;
		int here = !fstatat(Lists[file->root].folder, file->path, &info, AT_SYMLINK_NOFOLLOW);
		if(here && info.st_size == file->size && !memcmp(&info.st_mtim, &file->changed, sizeof(info.st_mtim)))
			continue;

		// A changed file gets a new number, because packets with the old one can still be on their way
		int place = 0;
		while(place < 256 && gone[place].data)
			place++;
		if(place == 256)
			break;
		if(GET(file->state) == STATE_READY)
			Stale = 1;
		SET(file->state, STATE_OFF);
		gone[place].data = (void *)file->data;
		gone[place].size = file->size;
		gone[place].when = now;
		file->data = NULL;
		file->name = 0;
		if(here && FileCount < MAXFILES)
		{
			Files[FileCount] = (File){.path = file->path, .root = file->root, .state = STATE_NEW,
				.name = Check((uint8_t *)file->path, strlen(file->path)) + file->root};
			SET(FileCount, FileCount + 1);
		}
	}
	if(Stale)
		IndexBuild();
	Stale = 0;
}

// A little at a time, so the other side keeps hearing something
static void HomeLoad(void)
{
	static uint32_t next;
	double until = Now() + 0.05;
	for(; next < FileCount && Now() < until; next++)
	{
		if(Files[next].state == STATE_NEW)
			Load(next);
	}
}

static void HomeSay(void)
{
	static double at;
	static double credit;
	double now = Now();
	credit += (now - at) * PUSH_RATE;
	at = now;
	if(credit > 1 << 18)
		credit = 1 << 18;

	for(uint32_t i = 0; i < FileCount && OutUsed < 1 << 18; i++)
	{
		File *file = &Files[i];
		if(file->state == STATE_READ)
		{
			uint8_t message[41] = {'F'};
			Put(message + 1, i, 4);
			Put(message + 5, file->size, 4);
			memcpy(message + 9, file->hash, 32);
			Say(message, 41);
			SET(file->state, STATE_TOLD);
		}
		else if(file->state == STATE_MOVING && file->pushed < file->size)
		{
			while(credit > 0 && OutUsed < 1 << 18 && file->pushed < file->size)
			{
				uint32_t size = file->size - file->pushed < 32768 ? file->size - file->pushed : 32768;
				uint8_t message[9] = {'D'};
				Put(message + 1, i, 4);
				Put(message + 5, size, 4);
				Say(message, 9);
				Say(file->data + file->pushed, size);
				file->pushed += size;
				credit -= size;
			}
			break;		// One at a time
		}
	}
}

// Compares the notes that left with those that the VPS saw
static void HomeCompare(uint32_t seen, int start)
{
	static uint32_t last;
	static unsigned long long left;
	static double since;
	unsigned long long made = GET(Notes) + GET(Empty);
	double now = Now();
	if(start || seen != last || made == left)
	{
		last = seen;
		left = made;
		since = now;
	}
	else if(!Lost && made - left >= 50 && now - since > 2)
	{
		Log("%llu notes left and the other side saw none of them, so no more notes. Look at its rule", made - left);
		SET(Lost, 1);
	}
}

static void HomeHear(void)
{
	while(ReadLine())
	{
		HeardAt = Now();
		SET(AliveUntil, Millis() + 1000);
		uint32_t at = 0;
		while(InUsed - at >= 5)
		{
			uint32_t number = Take(InBuffer + at + 1, 4);
			char kind = InBuffer[at];
			at += 5;
			if(kind == 'S')
			{
				HomeCompare(0, 1);
				SET(Lost, 0);
				SET(Session, (int)number);
				continue;
			}
			if(kind == 'P')
			{
				HomeCompare(number, 0);
				continue;
			}
			if(number >= FileCount || !Files[number].data)
				continue;
			if(kind == 'W')
			{
				Files[number].pushed = 0;
				SET(Files[number].state, STATE_MOVING);
			}
			else if(kind == 'H')
			{
				SET(Files[number].state, STATE_READY);
				Stale = 1;
			}
			else if(kind == 'X')
			{
				Log("%s was put back wrong, so it isn't used any more", Files[number].path);
				SET(Files[number].state, STATE_OFF);
			}
		}
		Eat(at);
	}
}

/* VPS */

static int Folder;
static unsigned long long FolderMost = (unsigned long long)FOLDER_MB << 20, FolderUsed, Owed;	// Owed: asked for and not here yet
static time_t SessionStart;

static int VpsRoom(unsigned long long size);

static void NameOf(const uint8_t hash[32], char name[65])
{
	for(int i = 0; i < 32; i++)
		sprintf(name + i * 2, "%02x", hash[i]);
}

static int VpsOpen(uint32_t number, const char *name)
{
	File *file = &Files[number];
	struct stat info;
	int f = openat(Folder, name, O_RDONLY | O_CLOEXEC | O_NOFOLLOW);
	if(f < 0)
		return 0;

	void *data = MAP_FAILED;
	if(!fstat(f, &info) && info.st_size == file->size)
		data = mmap(NULL, file->size, PROT_READ, MAP_SHARED, f, 0);
	futimens(f, NULL);		// The files that nobody asked for the longest go first
	close(f);
	if(data == MAP_FAILED)
		return 0;

	uint8_t hash[32];
	Hash(data, file->size, hash);
	if(memcmp(hash, file->hash, 32))
	{
		munmap(data, file->size);
		unlinkat(Folder, name, 0);
		return 0;
	}
	file->data = data;
	SET(file->state, STATE_READY);
	return 1;
}

static void VpsNew(uint32_t number)
{
	File *file = &Files[number];
	char name[65];
	NameOf(file->hash, name);
	if(VpsOpen(number, name))
		SayNumber('H', number);
	else if(VpsRoom(file->size))
	{
		file->pushed = 0;
		FolderUsed += file->size;
		Owed += file->size;
		SET(file->state, STATE_MOVING);
		SayNumber('W', number);
	}
	else
	{
		// Home keeps sending this file itself
		static time_t told;
		if(time(NULL) - told > 60)
			Log("no room for a file of %u bytes", file->size);
		told = time(NULL);
		SET(file->state, STATE_OFF);
	}
}

static int VpsData(uint32_t number, const uint8_t *data, uint32_t size)
{
	File *file = &Files[number];
	char name[65], part[80];
	NameOf(file->hash, name);
	snprintf(part, sizeof(part), "%s.part", name);
	int f = openat(Folder, part, O_WRONLY | O_CREAT | O_CLOEXEC | O_NOFOLLOW | (file->pushed ? 0 : O_TRUNC), 0600);
	if(f < 0 || pwrite(f, data, size, file->pushed) != (ssize_t)size)
	{
		Log("can't write a file: %s", strerror(errno));
		if(f >= 0)
			close(f);
		return 0;
	}
	close(f);
	file->pushed += size;
	Owed -= size;
	if(file->pushed == file->size)
	{
		if(renameat(Folder, part, Folder, name) || !VpsOpen(number, name))
		{
			Log("a file didn't arrive as it was");
			return 0;
		}
		SayNumber('H', number);
	}
	return 1;
}

static void VpsForget(void)
{
	// There is no session now, so after a moment the other thread is done with the files
	usleep(50000);
	for(uint32_t i = 0; i < FileCount; i++)
		if(Files[i].data)
			munmap((void *)Files[i].data, Files[i].size);
	memset(Files, 0, FileCount * sizeof(File));
	SET(FileCount, 0);
	Owed = 0;
}

static void VpsHear(void)
{
	while(ReadLine())
	{
		HeardAt = Now();
		uint32_t at = 0;
		while(InUsed > at)
		{
			uint8_t *message = InBuffer + at;
			uint32_t left = InUsed - at;
			if(message[0] == 'P' && left >= 5)
				at += 5;
			else if(message[0] == 'F' && left >= 41)
			{
				uint32_t number = Take(message + 1, 4);
				if(number >= MAXFILES || (number < FileCount && Files[number].size))
					return Hang("home made a mistake with a number");
				if(number >= FileCount)
					SET(FileCount, number + 1);
				Files[number].size = Take(message + 5, 4);
				if(Files[number].size < PART || Files[number].size > MAXFILE)
					return Hang("home made a mistake with a size");
				memcpy(Files[number].hash, message + 9, 32);
				VpsNew(number);
				at += 41;
			}
			else if(message[0] == 'D' && left >= 9)
			{
				uint32_t number = Take(message + 1, 4), size = Take(message + 5, 4);
				if(size > 32768 || number >= FileCount || Files[number].state != STATE_MOVING || size > Files[number].size - Files[number].pushed)
					return Hang("home made a mistake with a file");
				if(left < 9 + size)
					break;
				if(!VpsData(number, message + 9, size))
					return Hang("a file could not be kept");
				at += 9 + size;
			}
			else if(message[0] != 'P' && message[0] != 'F' && message[0] != 'D')
				return Hang("not a message of home");
			else
				break;
		}
		Eat(at);
	}
}

static void Usage(void)
{
	fputs("relay home QUEUE VPS-ADDRESS PORT LIST...\nrelay vps QUEUE OWN-ADDRESS PORT HOME-ADDRESS FOLDER [MB]\nrelay check QUEUE OWN-ADDRESS PORT\n", stderr);
	exit(2);
}

#ifndef TEST
#include <dirent.h>

// Files that weren't used for the longest time go away first, and never one of this session
static int VpsRoom(unsigned long long size)
{
	while(size > FolderMost || FolderUsed + size > FolderMost)
	{
		int copy = openat(Folder, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
		DIR *all = copy < 0 ? NULL : fdopendir(copy);
		struct dirent *entry;
		struct stat info;
		unsigned long long total = 0, bytes = 0;
		char oldest[256] = "";
		time_t when = 0;
		if(!all)
			return 0;
		while((entry = readdir(all)))
		{
			if(fstatat(Folder, entry->d_name, &info, AT_SYMLINK_NOFOLLOW) || !S_ISREG(info.st_mode) || strspn(entry->d_name, "0123456789abcdef") != 64)
				continue;
			total += info.st_size;
			if(info.st_mtime < SessionStart && (!oldest[0] || info.st_mtime < when))
			{
				when = info.st_mtime;
				bytes = info.st_size;
				snprintf(oldest, sizeof(oldest), "%s", entry->d_name);
			}
		}
		closedir(all);
		FolderUsed = total + Owed;
		if(FolderUsed + size <= FolderMost)
			break;
		if(size > FolderMost || !oldest[0] || unlinkat(Folder, oldest, 0))
			return 0;
		FolderUsed -= bytes;
	}

	struct statvfs disk;
	return !fstatvfs(Folder, &disk) && (unsigned long long)disk.f_bavail * disk.f_frsize >= KEEP_FREE + Owed + size;
}

// When memory runs out this program has to go, and nothing else on the VPS
static void VpsModest(void)
{
	struct rlimit most = {VPS_MEMORY, VPS_MEMORY};
	if(setrlimit(RLIMIT_DATA, &most))
		Die("memory limit");
	int f = open("/proc/self/oom_score_adj", O_WRONLY | O_CLOEXEC);
	if(f < 0 || write(f, "1000", 4) != 4)
		Log("can't ask to be stopped first when memory runs out: %s", strerror(errno));
	if(f >= 0)
		close(f);
}

// Waits 30 seconds for marked packets that come in through the rule, and says what became of them
static int CheckHere(const struct sockaddr_in *address)
{
	int line = socket(AF_INET, SOCK_DGRAM | SOCK_CLOEXEC, 0), changed = 0, same = 0;
	if(line < 0 || bind(line, (const struct sockaddr *)address, sizeof(*address)))
		Die("line");
	Log("the queue is open, waiting 30 seconds for marked packets");
	for(double until = Now() + 30; Now() < until;)
	{
		static uint8_t buffer[2048];
		struct pollfd wait[2] = {{Queue, POLLIN, 0}, {line, POLLIN, 0}};
		poll(wait, 2, 100);
		if(wait[0].revents)
			ReadQueue();
		ssize_t size;
		while((size = recv(line, buffer, sizeof(buffer), MSG_DONTWAIT)) >= 0)
			size == 1200 && buffer[0] == 'x' ? changed++ : same++;
	}
	Log("from the queue %llu, arrived changed %d, arrived as they were %d", Packets, changed, same);
	return !changed;
}

int main(int count, char **args)
{
	Checking = count == 5 && !strcmp(args[1], "check");
	if(!Checking && (count < 6 || (strcmp(args[1], "home") && strcmp(args[1], "vps"))))
		Usage();

	Home = args[1][0] == 'h';
	int home = Home, listener = -1;
	struct sockaddr_in address = {.sin_family = AF_INET, .sin_port = htons(atoi(args[4]))}, peer = {0};
	if(!inet_aton(args[3], &address.sin_addr))
		Usage();

	if(!home)
		VpsModest();
	if(Checking)
	{
		OpenQueue(atoi(args[2]));
		return CheckHere(&address);
	}

	if(home)
	{
		for(int i = 5; i < count && ListCount < 64; i++)
		{
			char *real = realpath(args[i], NULL), *slash;
			if(!real || !(slash = strrchr(real, '/')) || (*slash = 0, !(slash = strrchr(real, '/'))))
			{
				Log("no list at %s", args[i]);
				free(real);
				continue;
			}
			*slash = 0;
			Lists[ListCount].path = args[i];
			Lists[ListCount].folder = open(real, O_PATH | O_DIRECTORY | O_CLOEXEC);
			if(Lists[ListCount].folder >= 0)
				ListCount++;
			free(real);
		}
		if(!ListCount)
			return 1;
	}
	else
	{
		if(count > 8 || count < 7 || !inet_aton(args[5], &peer.sin_addr))
			Usage();
		Folder = open(args[6], O_RDONLY | O_DIRECTORY | O_CLOEXEC);
		if(Folder < 0)
			Die(args[6]);
		if(count == 8 && (FolderMost = strtoull(args[7], NULL, 10) << 20) == 0)
			Usage();
		SessionStart = time(NULL);
		FolderUsed = FolderMost + 1;	// Not known yet
		VpsRoom(0);
		int on = 1;
		listener = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC, 0);
		setsockopt(listener, SOL_SOCKET, SO_REUSEADDR, &on, sizeof(on));
		if(bind(listener, (struct sockaddr *)&address, sizeof(address)) || listen(listener, 1))
			Die("line");
	}

	struct sigaction shorter = {.sa_sigaction = Shorter, .sa_flags = SA_SIGINFO};
	sigaction(SIGBUS, &shorter, NULL);
	OpenQueue(atoi(args[2]));
	pthread_t thread;
	if(pthread_create(&thread, NULL, PacketThread, NULL))
		Die("thread");
	Log("started");

	double second = 0, beat = 0, minute = Now(), called = 0;
	for(;;)
	{
		double now = Now();
		if(home && Line == -1 && now - called > 2)
		{
			// Without waiting, so packets keep going
			static int calling = -1;
			if(calling != -1)
			{
				int error = 0;
				socklen_t size = sizeof(error);
				struct pollfd ready = {calling, POLLOUT, 0};
				if(poll(&ready, 1, 0) == 1 && !getsockopt(calling, SOL_SOCKET, SO_ERROR, &error, &size) && !error)
				{
					SetLine(calling);
					calling = -1;
					for(uint32_t i = 0; i < FileCount; i++)
						if(Files[i].state != STATE_NEW && Files[i].state != STATE_OFF)
							SET(Files[i].state, STATE_READ);
					Stale = 1;
					Log("line open");
				}
				else
				{
					close(calling);
					calling = -1;
				}
			}
			if(Line == -1)
			{
				called = now - 1.8;		// Look at the answer soon
				calling = socket(AF_INET, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
				connect(calling, (struct sockaddr *)&address, sizeof(address));
				static int tries;
				if(++tries > 5)
					called = now;
			}
		}

		struct pollfd wait[2] = {{Line, POLLIN | (OutUsed ? POLLOUT : 0), 0}, {listener, POLLIN, 0}};
		poll(wait, 2, 20);
		if(Line != -1 && wait[0].revents)
			home ? HomeHear() : VpsHear();

		if(!home && wait[1].revents)
		{
			struct sockaddr_in from;
			socklen_t size = sizeof(from);
			int line = accept4(listener, (struct sockaddr *)&from, &size, SOCK_CLOEXEC);
			if(line >= 0 && from.sin_addr.s_addr != peer.sin_addr.s_addr)
				close(line);
			else if(line >= 0)
			{
				Hang("home called again");
				VpsForget();
				SessionStart = time(NULL);
				FolderUsed = FolderMost + 1;
				VpsRoom(0);
				SetLine(line);
				uint16_t session = 0;
				if(getrandom(&session, sizeof(session), 0) != sizeof(session))
					session = time(NULL);
				session |= 1;
				SET(Session, session);
				SayNumber('S', session);
				Log("line open");
			}
		}

		now = Now();
		if(Line != -1 && now - beat > 0.25)
		{
			beat = now;
			SayNumber('P', home ? 0 : (uint32_t)GET(Packets));
		}
		if(Line != -1 && now - HeardAt > 10)
			Hang("nothing heard");
		if(!home && GET(Wrongs))
		{
			SET(Wrongs, 0);
			for(uint32_t i = 0; i < FileCount && Line != -1; i++)
			{
				if(GET(Files[i].state) == STATE_WRONG)
				{
					SET(Files[i].state, STATE_OFF);
					SayNumber('X', i);
				}
			}
		}
		if(home && now - second > PAUSE)
		{
			second = now;
			HomeSecond();
		}
		if(home)
			HomeLoad();
		if(home && Line != -1 && GET(Session))
			HomeSay();
		Flush();

		if(now - minute > 60)
		{
			minute = now;
			if(Packets)
				Log("packets %llu, with a note %llu, without a piece but noted %llu, bytes in %llu, bytes out %llu, unknown %llu, wrong %llu, files %u",
					Packets, Notes, Empty, BytesIn, BytesOut, Unknown, Bad, FileCount);
		}
	}
}
#endif
