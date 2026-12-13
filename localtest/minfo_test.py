# -*- coding: utf-8 -*-
# EmbyFlowNext – Diagnose: antworten die Musik-Datenbanken direkt von der Box?
# Aufruf auf der Box:  python3 /tmp/mt.py
import socket, ssl, http.client, json
from urllib.parse import urlsplit

UA_OLD = "Mozilla/5.0 (EmbyFlowE2)"
UA_NEW = "EmbyFlowE2/0.6 ( https://github.com/keggy6893 )"


def http(url, ua, timeout=12):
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


def test(name, url, ua):
    try:
        st, body = http(url, ua)
        print("%-18s HTTP %s  %d Bytes" % (name, st, len(body)))
        return st, body
    except Exception as e:
        print("%-18s FEHLER %s: %s" % (name, type(e).__name__, e))
        return None, b""


print("===== EmbyFlow Musik-DB Test =====")
st, body = test("TheAudioDB", "https://www.theaudiodb.com/api/v1/json/2/searchalbum.php?s=Pink%20Floyd&a=The%20Wall", UA_OLD)
if body:
    try:
        a = (json.loads(body.decode("utf-8", "replace")).get("album") or [None])[0]
        print("   -> Album gefunden:", bool(a), "| Beschreibung-DE Zeichen:", len((a or {}).get("strDescriptionDE") or ""))
    except Exception as e:
        print("   -> JSON-Fehler:", e)

test("MusicBrainz alt", "https://musicbrainz.org/ws/2/artist?query=artist:Pink%20Floyd&fmt=json&limit=1", UA_OLD)
st, body = test("MusicBrainz neu", "https://musicbrainz.org/ws/2/artist?query=artist:Pink%20Floyd&fmt=json&limit=1", UA_NEW)
if body:
    try:
        ar = (json.loads(body.decode("utf-8", "replace")).get("artists") or [{}])[0]
        print("   -> Treffer:", ar.get("name"), ar.get("id"))
    except Exception as e:
        print("   -> JSON-Fehler:", e)

test("Wikidata", "https://www.wikidata.org/w/api.php?action=wbgetclaims&entity=Q191389&property=P18&format=json", UA_NEW)
print("===== fertig =====")
