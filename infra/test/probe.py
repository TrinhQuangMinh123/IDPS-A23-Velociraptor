#!/usr/bin/env python3
"""Công cụ nhỏ cho test_fw01_netns.sh.

  probe.py listen PORT/tcp PORT/udp[@IP] ...  mở cổng, trả về IP nguồn mà máy đích nhìn thấy
                                             (@IP: bind đúng một địa chỉ, cần cho UDP khi máy
                                             có nhiều IP để gói trả lời mang đúng IP nguồn)
  probe.py connect HOST PORT/proto        in "OPEN <ip nguồn đích thấy>" hoặc "BLOCKED"
"""
import socket
import sys
import threading

TIMEOUT = 1.5


def serve_tcp(port, addr="0.0.0.0"):
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    s.bind((addr, port))
    s.listen(16)
    while True:
        c, peer = s.accept()
        try:
            c.sendall(peer[0].encode())
        finally:
            c.close()


def serve_udp(port, addr="0.0.0.0"):
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.bind((addr, port))
    while True:
        _, peer = s.recvfrom(512)
        s.sendto(peer[0].encode(), peer)


def listen(specs):
    for spec in specs:
        spec, _, addr = spec.partition("@")
        port, proto = spec.split("/")
        fn = serve_tcp if proto == "tcp" else serve_udp
        threading.Thread(target=fn, args=(int(port), addr or "0.0.0.0"), daemon=True).start()
    threading.Event().wait()


def connect(host, spec):
    port, proto = spec.split("/")
    try:
        if proto == "tcp":
            with socket.create_connection((host, int(port)), timeout=TIMEOUT) as s:
                seen = s.recv(64).decode()
        else:
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
                s.settimeout(TIMEOUT)
                s.sendto(b"x", (host, int(port)))
                seen = s.recv(64).decode()
        print("OPEN", seen)
        return 0
    except OSError:
        print("BLOCKED")
        return 1


if __name__ == "__main__":
    if sys.argv[1] == "listen":
        listen(sys.argv[2:])
    else:
        sys.exit(connect(sys.argv[2], sys.argv[3]))
