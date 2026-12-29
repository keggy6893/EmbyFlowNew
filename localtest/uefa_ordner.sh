#!/bin/sh
# Neuer Ordner "UEFA" neben "FIFA" auf der NAS, EM-Aufnahmen hineinkopieren, in Emby einbinden
echo "=== UEFA-Ordner anlegen ==="
FIFA=$(find /media -maxdepth 5 -type d -name FIFA 2>/dev/null | head -n 1)
if [ -z "$FIFA" ]; then echo "FEHLER: Ordner FIFA nicht gefunden"; exit 1; fi
UEFA="$(dirname "$FIFA")/UEFA"
mkdir -p "$UEFA" && echo "Ordner: $UEFA" || { echo "FEHLER: Ordner nicht angelegt"; exit 1; }

SRC=$(find /media/hdd /media/usb /media/mmc -maxdepth 3 -type d -name "UEFA EURO 2024" 2>/dev/null | head -n 1)
if [ -n "$SRC" ]; then
  echo "Aufnahmen: $SRC"
  echo "Kopiere im Hintergrund (dauert, ca. 17 GB) – Stand: cat /tmp/uefa.log"
  ( cp -n "$SRC"/* "$UEFA"/ && echo "KOPIEREN FERTIG" || echo "KOPIEREN FEHLER" ) > /tmp/uefa.log 2>&1 &
else
  echo "Hinweis: Ordner 'UEFA EURO 2024' auf dieser Box nicht gefunden – Ordner UEFA ist trotzdem angelegt"
fi

python3 - <<'PY'
import json, sys, urllib.request
sys.path.insert(0, "/usr/lib/enigma2/python")
try:
    from Plugins.Extensions.EmbyFlowNext.core import settings as S
    st = S.get(); srv = st.servers[st.active]
except Exception as e:
    print("Emby: Zugangsdaten nicht lesbar (%s) – Ordner in Emby bitte von Hand hinzufügen" % e.__class__.__name__); sys.exit(0)
base = S.normalize_address(srv.get("address"))
auth = 'Emby UserId="", Client="EmbyFlow", Device="Box", DeviceId="uefa-setup", Version="1"'
def call(method, path, body=None, token=None):
    h = {"Content-Type": "application/json", "X-Emby-Authorization": auth}
    if token: h["X-Emby-Token"] = token
    data = json.dumps(body).encode() if body is not None else None
    r = urllib.request.urlopen(urllib.request.Request(base + path, data=data, headers=h, method=method), timeout=20)
    txt = r.read()
    return json.loads(txt) if txt else None
try:
    token = call("POST", "/Users/AuthenticateByName", {"Username": srv.get("username"), "Pw": srv.get("password")})["AccessToken"]
    for lib in call("GET", "/Library/VirtualFolders", token=token):
        for loc in lib.get("Locations") or []:
            if loc.rstrip("/\\").split("/")[-1].split("\\")[-1] == "FIFA":
                new = loc.rstrip("/\\")[:-4] + "UEFA"
                if new in lib["Locations"]:
                    print("Emby: UEFA ist schon in '%s'" % lib["Name"]); sys.exit(0)
                call("POST", "/Library/VirtualFolders/Paths?refreshLibrary=true",
                     {"Name": lib["Name"], "PathInfo": {"Path": new}}, token)
                print("Emby: UEFA zur Bibliothek '%s' hinzugefügt" % lib["Name"]); sys.exit(0)
    print("Emby: keine Bibliothek mit FIFA gefunden – bitte von Hand hinzufügen")
except Exception as e:
    print("Emby: nicht möglich (%s) – evtl. kein Admin-Benutzer" % e.__class__.__name__)
PY
echo "=== fertig ==="
