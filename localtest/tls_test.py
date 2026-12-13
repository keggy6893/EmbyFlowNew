# -*- coding: utf-8 -*-
# EmbyFlow – Diagnose: warum haengt der TLS-Handshake? Liest nur, aendert nichts.
import os
import socket
import ssl
import sys
import threading
import time

HOSTS = ["is1-ssl.mzstatic.com", "www.theaudiodb.com", "musicbrainz.org", "itunes.apple.com"]
TIMEOUT = 15


def ctx(mode):
    c = ssl.create_default_context()
    if mode == "tls12":
        c.maximum_version = ssl.TLSVersion.TLSv1_2
    return c


CTX = {"tls13": ctx("tls13"), "tls12": ctx("tls12")}


def one(host, ip, mode):
    t0 = time.time()
    try:
        raw = socket.create_connection((ip, 443), timeout=TIMEOUT)
    except Exception as e:
        return "TCP FEHLER %s nach %.2fs" % (str(e)[:30], time.time() - t0)
    t1 = time.time()
    try:
        s = CTX[mode].wrap_socket(raw, server_hostname=host)
        t2 = time.time()
        grp = getattr(s, "group", lambda: "")() if hasattr(s, "group") else ""
        info = "%s %s" % (s.version(), grp or "")
        s.close()
        return "TCP %.2fs  TLS %.2fs  (%s)" % (t1 - t0, t2 - t1, info.strip())
    except Exception as e:
        raw.close()
        return "TCP %.2fs  TLS FEHLER nach %.2fs (%s)" % (t1 - t0, time.time() - t1, str(e)[:35])


def main():
    print("Python %s" % sys.version.split()[0])
    print("OpenSSL %s" % ssl.OPENSSL_VERSION)
    for nic in ("eth0", "wlan0", "ppp0"):
        p = "/sys/class/net/%s/mtu" % nic
        if os.path.exists(p):
            print("MTU %s = %s" % (nic, open(p).read().strip()))
    print("=" * 60)
    plan = []
    for host in HOSTS:
        try:
            ips = []
            for info in socket.getaddrinfo(host, 443, socket.AF_INET, socket.SOCK_STREAM):
                if info[4][0] not in ips:
                    ips.append(info[4][0])
        except Exception as e:
            print("%s: DNS FEHLER %s" % (host, e))
            continue
        plan.append((host, ips[:2]))
    print("--- A) nacheinander, TLS 1.3 (wie jetzt) ---")
    for host, ips in plan:
        for ip in ips:
            print("%-22s %-15s %s" % (host[:22], ip, one(host, ip, "tls13")))
    print("--- B) nacheinander, nur TLS 1.2 ---")
    for host, ips in plan:
        for ip in ips:
            print("%-22s %-15s %s" % (host[:22], ip, one(host, ip, "tls12")))
    print("--- C) 4 gleichzeitig zu mzstatic, TLS 1.3 ---")
    host, ips = plan[0]
    res = {}

    def job(i):
        res[i] = one(host, ips[i % len(ips)], "tls13")
    th = [threading.Thread(target=job, args=(i,)) for i in range(4)]
    [t.start() for t in th]
    [t.join() for t in th]
    for i in range(4):
        print("parallel %d %s" % (i, res.get(i)))
    print("FERTIG")


main()
