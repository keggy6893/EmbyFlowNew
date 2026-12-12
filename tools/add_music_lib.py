import json, sys, urllib.request, urllib.parse, urllib.error
CONF = "/etc/enigma2/embyflownext.json"
MUSIC_PATH = "/volume1/music"
LIB_NAME = "Musik"
HOST = "192.168.1.107"

def req(base, path, body=None, token=None, method="POST"):
    hdr = {"Content-Type": "application/json",
           "X-Emby-Authorization": 'MediaBrowser Client="EmbyFlowSetup", Device="Box", DeviceId="efn-setup", Version="1.0"'}
    if token:
        hdr["X-Emby-Token"] = token
    data = json.dumps(body).encode("utf-8") if body is not None else None
    r = urllib.request.Request(base + path, data=data, headers=hdr, method=method)
    try:
        with urllib.request.urlopen(r, timeout=25) as resp:
            return resp.status, resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", "replace")
    except Exception as e:
        return 0, str(e)

try:
    data = json.load(open(CONF))
except Exception as e:
    print("FEHLER: Konfig nicht lesbar:", e); sys.exit(1)
servers = data.get("servers") or []
srv = next((s for s in servers if HOST in str(s.get("address", ""))), None)
if not srv:
    print("FEHLER: lokaler Emby (%s) nicht in der Server-Liste." % HOST)
    print("Vorhandene Server:", [s.get("address") for s in servers]); sys.exit(1)
base = str(srv["address"]).rstrip("/")
user = srv.get("username", "")
pw = srv.get("password", "")
print("Lokaler Emby:", base, "| Benutzer:", user)

st, raw = req(base, "/Users/AuthenticateByName", {"Username": user, "Pw": pw})
if st != 200:
    print("FEHLER bei der Anmeldung (HTTP %s): %s" % (st, raw[:160])); sys.exit(1)
tok = json.loads(raw).get("AccessToken")
print("Anmeldung ok.")

def locations_of(name):
    st, raw = req(base, "/Library/VirtualFolders", token=tok, method="GET")
    if st != 200:
        return None
    for vf in json.loads(raw):
        if str(vf.get("Name", "")).lower() == name.lower():
            return vf.get("Locations") or []
    return None

existing = locations_of(LIB_NAME)
if existing is None:
    q = urllib.parse.urlencode({"name": LIB_NAME, "collectionType": "music", "refreshLibrary": "false"})
    st, raw = req(base, "/Library/VirtualFolders?" + q,
                  {"LibraryOptions": {"PathInfos": [{"Path": MUSIC_PATH}]}}, token=tok)
    print("Bibliothek anlegen -> HTTP", st)
    existing = locations_of(LIB_NAME) or []
else:
    print("Bibliothek '%s' existiert bereits -> Pfad sicherstellen." % LIB_NAME)

if MUSIC_PATH not in (existing or []):
    q = urllib.parse.urlencode({"refreshLibrary": "false"})
    st, raw = req(base, "/Library/VirtualFolders/Paths?" + q,
                  {"Name": LIB_NAME, "Path": MUSIC_PATH, "PathInfo": {"Path": MUSIC_PATH}}, token=tok)
    print("Pfad hinzufuegen -> HTTP", st, (raw[:120] if raw else ""))

st, raw = req(base, "/Library/Refresh", token=tok)
print("Scan angestossen -> HTTP", st)

final = locations_of(LIB_NAME)
print("ERGEBNIS: Bibliothek '%s' Pfade = %s" % (LIB_NAME, final))
print("FERTIG. Emby liest jetzt die Musik ein (Tags + Cover). Das kann ein paar Minuten dauern.")
