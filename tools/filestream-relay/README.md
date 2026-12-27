# File Stream relay

🤖 Written by an agent. No human has reviewed it.

For a game server that reaches its players through a VPS. `relay` runs on both sides, and the files that File Stream sends then go over the line between them only once. After that a packet with a piece of a file goes over the line as a short note, and the VPS puts the piece back. The top of `relay.c` says how it works and what happens when something breaks.

You don't need it for File Stream itself.

## Building

`gcc -O2 -Wall -pthread -o relay relay.c`. It needs no libraries, and Linux 5.6 or newer on the side of the game servers. The VPS can be older, 5.4 works.

## Rules

`IN` is the network of the game servers, `TUN` the line between both sides, and the ports are those of the game servers.

At home:

```
iptables -t mangle -A FORWARD -i IN -o TUN -p udp --sport 27000:27050 -j NFQUEUE --queue-num 71 --queue-bypass
```

When Docker's own proxy passes the packets on, they don't go through `FORWARD`. This one sees both kinds:

```
iptables -t mangle -A POSTROUTING -o TUN -p udp --sport 27000:27050 -j NFQUEUE --queue-num 71 --queue-bypass
```

On the VPS, only for packets that carry a note, so all other traffic never reaches the program. It has to come before the kernel follows connections, so in `raw`:

```
iptables -t raw -A PREROUTING -i TUN -p udp -m u32 --u32 "0>>22&0x3C@8=0x7F46534E" -j NFQUEUE --queue-num 72 --queue-bypass
```

Some rented servers don't have `u32`. The same with `bpf`:

```
iptables -t raw -A PREROUTING -i TUN -p udp -m bpf --bytecode "5,177 0 0 0,64 0 0 8,21 0 1 2135315278,6 0 0 65535,6 0 0 0" -j NFQUEUE --queue-num 72 --queue-bypass
```

With `--queue-bypass` everything passes as it is while the program doesn't run.

## Running

Both need the right to change network settings (`CAP_NET_ADMIN`). On the VPS, first:

```
relay vps 72 TUNNEL-ADDRESS-OF-THE-VPS 27900 TUNNEL-ADDRESS-OF-HOME /var/lib/filestream-relay
```

At home, with `tf/streamcache/files.txt` of every game server, which File Stream writes:

```
relay home 71 TUNNEL-ADDRESS-OF-THE-VPS 27900 /path/to/tf/streamcache/files.txt
```

The port only has to be open between the two. The folder on the VPS keeps up to 1024 MB, or the number of MB behind the folder's name. The files that weren't used for the longest time go first, and 1.5 GB of the disk always stays free. A file that has no room is sent by home as before. The program on the VPS never takes more than 64 MB of memory for itself, and when memory runs out the kernel stops it before anything else.

## Can the VPS do it?

Some rented servers can't hand packets to a program. With the rule above in place, `relay check 72 TUNNEL-ADDRESS-OF-THE-VPS 27900` waits 30 seconds. Send it a marked packet from home in that time:

```
printf '\x7F\x46\x53\x4E' > /dev/udp/TUNNEL-ADDRESS-OF-THE-VPS/27900
```

It works when "arrived changed" isn't 0.
