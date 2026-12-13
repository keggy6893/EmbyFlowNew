# -*- coding: utf-8 -*-
# EmbyFlowNext – Diagnose: antwortet die iTunes/Apple-Suche von der Box?
# Aufruf:  python3 /tmp/it.py
import socket
import ssl
import http.client
import json
from urllib.parse import urlsplit, quote

UA = "EmbyFlowE2/0.6 ( https://github.com/keggy6893 )"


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
    body = r.read(400000)
    conn.close()
    return r.status, body


def show(name, url, ua=UA):
    try:
        st, body = req(url, ua)
        print("%-22s HTTP %s  %d Bytes" % (name, st, len(body)))
        return st, body
    except Exception as e:
        print("%-22s FEHLER %s: %s" % (name, type(e).__name__, e))
        return None, b""


print("===== iTunes-Test =====")
st, body = show("Suche (Künstler)", "https://itunes.apple.com/search?term=%s&entity=musicArtist&limit=1&country=DE"
                % quote("Pink Floyd", safe=""))
aid = ""
if body:
    try:
        res = json.loads(body.decode("utf-8", "replace")).get("results") or []
        aid = str((res[0] or {}).get("artistId") or "") if res else ""
        print("   -> artistId:", aid or "(keiner)")
    except Exception as e:
        print("   -> JSON-Fehler:", e)

if aid:
    st, body = show("Alben (lookup)", "https://itunes.apple.com/lookup?id=%s&entity=album&limit=100&country=DE" % aid)
    if body:
        try:
            res = json.loads(body.decode("utf-8", "replace")).get("results") or []
            albs = [r.get("collectionName") for r in res if r.get("wrapperType") == "collection"]
            print("   -> Alben gefunden:", len(albs))
            for a in albs[:5]:
                print("        -", a)
        except Exception as e:
            print("   -> JSON-Fehler:", e)

# Rückfall-Quellen auch kurz prüfen
show("TheAudioDB (Rückfall)", "https://www.theaudiodb.com/api/v1/json/123/searchalbum.php?s=Pink%20Floyd&a=Animals")
print("===== fertig =====")
