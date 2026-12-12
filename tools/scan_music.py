import json, sys, time, urllib.request, urllib.parse, urllib.error
CONF = "/etc/enigma2/embyflownext.json"; MUSIC_PATH = "/volume1/music"; LIB_NAME = "Musik"; HOST = "192.168.1.107"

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

data = json.load(open(CONF)); servers = data.get("servers") or []
srv = next((s for s in servers if HOST in str(s.get("address", ""))), None)
base = str(srv["address"]).rstrip("/"); user = srv.get("username", ""); pw = srv.get("password", "")
st, raw = req(base, "/Users/AuthenticateByName", {"Username": user, "Pw": pw})
if st != 200:
    print("Login-Fehler", st, raw[:120]); sys.exit(1)
j = json.loads(raw); tok = j["AccessToken"]; uid = j["User"]["Id"]

st, raw = req(base, "/Library/VirtualFolders", token=tok, method="GET")
libid = None; locs = []
for vf in json.loads(raw):
    if str(vf.get("Name", "")).lower() == LIB_NAME.lower():
        libid = vf.get("ItemId"); locs = vf.get("Locations") or []
print("Musik-Bibliothek Pfade:", locs)
if MUSIC_PATH not in locs:
    print("ACHTUNG: Pfad /volume1/music haengt nicht an der Bibliothek!")

req(base, "/Library/Refresh", token=tok)
print("Scan gestartet, warte auf Titel ...")
count = 0
for i in range(18):
    time.sleep(5)
    q = urllib.parse.urlencode({"ParentId": libid or "", "Recursive": "true", "IncludeItemTypes": "Audio", "Limit": "1"})
    st, raw = req(base, "/Users/%s/Items?%s" % (uid, q), token=tok, method="GET")
    if st == 200:
        count = json.loads(raw).get("TotalRecordCount", 0)
        if count > 0:
            break
    print("  ... bisher", count, "Titel")
print("ERGEBNIS:", count, "Musiktitel gefunden.")
if count == 0:
    print("Noch leer -> sehr wahrscheinlich darf der Emby-Benutzer den Ordner /volume1/music nicht lesen (Rechte auf dem Ordner).")
else:
    print("FERTIG! Die Musik ist in Emby. Cover/Details laden evtl. noch ein paar Minuten nach.")
