# File Stream relay

🤖 Written by an agent. No human has reviewed it.

For a game server that reaches its players through a VPS. `relay` runs on both sides, and the files that File Stream sends then go over the line between them only once. After that a packet with a piece of a file goes over the line as a short note, and the VPS puts the piece back. The top of `relay.c` says how it works and what happens when something breaks.

You don't need it for File Stream itself.

## Building

`gcc -O2 -Wall -pthread -o relay relay.c`. It needs Linux 5.6 or newer and no libraries.

## Rules

`IN` is the network of the game servers, `TUN` the line between both sides, and the ports are those of the game servers.

At home:

```
iptables -t mangle -A FORWARD -i IN -o TUN -p udp --sport 27000:27050 -j NFQUEUE --queue-num 71 --queue-bypass
```

On the VPS, only for packets that carry a note, so all other traffic never reaches the program. It has to come before the kernel follows connections, so in `raw`:

```
iptables -t raw -A PREROUTING -i TUN -p udp -m u32 --u32 "0>>22&0x3C@8=0x7F46534E" -j NFQUEUE --queue-num 72 --queue-bypass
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

The port only has to be open between the two. The folder on the VPS keeps up to 20 GB, and the files that weren't used for the longest time go first.
