# -*- coding: utf-8 -*-
# EmbyFlowNext – Diagnose v2: welche Musik-DB/Schluessel/Kennung antwortet von der Box?
# Aufruf auf der Box:  python3 /tmp/mt.py
import socket
import ssl
import http.client
import json
import time
from urllib.parse import urlsplit

UA_NEW = "EmbyFlowE2/0.6 ( https://github.com/keggy6893 )"
PF_MBID = "83d91898-7763-47d7-b03b-b92132375c47"   # Pink Floyd (bekannt)


def req(url, ua, timeout=12):
    parts = urlsplit(url)
    host = parts.hostname
    path = (parts.path or "/") + ("?" + parts.query if parts.query else "")
    ctx = ssl.create_default_context()
    addr = socket.getaddrinfo(host, 443, socket.AF_INET, socket.SOCK_STREAM)[0][4][0]
    raw = socket.create_connection((addr, 443), timeout=timeout)
    conn = http.client.HTTPSConnection(host, 443, timeout=timeout, context=ctx)
    conn.sock = ctx.wrap_socket(raw, server_hostname=host)
    conn.request("GET", path, headers={"User-Agent": ua, "Host": host, "Accept": "application/json"})
    r = conn.getresponse()
    body = r.read(200000)
    conn.close()
    return r.status, body


def show(name, url, ua=UA_NEW, retries=0):
    for attempt in range(retries + 1):
        try:
            st, body = req(url, ua)
            if st == 503 and attempt < retries:
                time.sleep(2)
                continue
            txt = body.decode("utf-8", "replace").replace("\n", " ")[:120]
            print("%-16s HTTP %s %4dB  %s" % (name, st, len(body), txt))
            return st, body
        except Exception as e:
            print("%-16s FEHLER %s: %s" % (name, type(e).__name__, e))
            return None, b""


print("===== EmbyFlow Musik-DB Test v2 =====")
print("-- TheAudioDB Schluessel-Test --")
for key in ("2", "1", "123"):
    show("TADB key " + key,
         "https://www.theaudiodb.com/api/v1/json/%s/searchalbum.php?s=Pink%%20Floyd&a=The%%20Wall" % key)

print("-- MusicBrainz (mit Wiederholung bei 503) --")
show("MB suche", "https://musicbrainz.org/ws/2/artist?query=artist:Pink%20Floyd&fmt=json&limit=1", retries=3)
time.sleep(1)
show("MB direkt", "https://musicbrainz.org/ws/2/artist/%s?inc=artist-rels&fmt=json" % PF_MBID, retries=3)

print("-- Wikidata --")
show("Wikidata", "https://www.wikidata.org/w/api.php?action=wbgetclaims&entity=Q191389&property=P18&format=json")
print("===== fertig =====")
