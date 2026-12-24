#!/usr/bin/env python3
"""A bad Wi-Fi link for tests: sits between a friend and the host on this computer.
   badwifi.py LISTEN_PORT HOST_PORT LOSS_PERCENT JITTER_MS [STALL_AT_S STALL_S] [LIFE_S]
   The stall is counted from when the friend is in the game (it sends 20 moves a second), not from its first packet:
   on a busy computer loading can take longer than the stall, and then the test saw no silence at all."""
import socket, sys, time, random, heapq, select
a = [float(x) for x in sys.argv[1:]] + [0.0] * 7
lp, hp, loss, jit, stall_at, stall_s, life = int(a[0]), int(a[1]), a[2] / 100.0, a[3] / 1000.0, a[4], a[5], a[6] or 90.0
sc = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); sc.bind(("127.0.0.1", lp))
sh = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); sh.bind(("127.0.0.1", 0))
client, q, n, t0, first, sent, lost, big = None, [], 0, time.time(), None, 0, 0, 0
recent, live = [], None
while time.time() - t0 < life:
    r, _, _ = select.select([sc, sh], [], [], 0.004)
    now = time.time()
    for s in r:
        data, addr = s.recvfrom(65535)
        if s is sc:
            client = addr
            first = first or now
            dst = (sh, ("127.0.0.1", hp))
            recent = [t for t in recent if now - t < 1.0] + [now]
            if live is None and len(recent) >= 12:
                live = now
        elif client:
            dst = (sc, client)
        else:
            continue
        el = now - live if live else -1.0
        big += len(data) > 1300
        if (stall_s > 0 and stall_at <= el < stall_at + stall_s) or random.random() < loss:
            lost += 1
            continue
        n += 1
        heapq.heappush(q, (now + random.random() * jit, n, dst, data))
    while q and q[0][0] <= time.time():
        _, _, (sock, to), data = heapq.heappop(q)
        sock.sendto(data, to)
        sent += 1
print("LINK passed %d packets, lost %d, %d were bigger than 1300 bytes" % (sent, lost, big))
