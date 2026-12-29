#!/bin/sh
# UEFA wie FIFA: eigene NAS-Freigabe "UEFA" einbinden, links in die Navigation heften, EM-Aufnahmen hinein
echo "=== UEFA einbinden (wie FIFA) ==="
python3 - <<'PY'
import json, os, sys, time
sys.path.insert(0, "/usr/lib/enigma2/python")
from Plugins.Extensions.EmbyFlowNext.core import automap as am
AUTO = "/etc/auto.network"
lines = open(AUTO).read().splitlines() if os.path.isfile(AUTO) else []
fifa = None
for line in lines:
    f = am.split_line(line)
    if len(f) >= 2 and "FIFA" in f[0].upper():
        fifa = f
        break
if not fifa:
    print("FEHLER: FIFA-Eintrag in auto.network nicht gefunden"); sys.exit(1)
loc = fifa[-1]
if loc.startswith("://"):
    new_loc = loc.rstrip("/").rsplit("/", 1)[0] + "/UEFA"
else:
    server, path = loc.split(":", 1)
    new_loc = server + ":" + path.rstrip("/").rsplit("/", 1)[0] + "/UEFA"
opts = [x for x in fifa[1:-1]]
new_line = " ".join(["DISKUEFA"] + [am.escape(x) for x in opts] + [am.escape(new_loc)])
if not any(am.split_line(l)[:1] == ["DISKUEFA"] for l in lines):
    lines.append(new_line)
    open(AUTO, "w").write("\n".join(lines) + "\n")
print("Eintrag: DISKUEFA -> " + new_loc)
os.system("/etc/init.d/autofs reload >/dev/null 2>&1 || /etc/init.d/autofs restart >/dev/null 2>&1")
time.sleep(3)
target = "/media/autofs/DISKUEFA"
try:
    os.listdir(target)
except Exception:
    print("FEHLER: Freigabe UEFA auf der NAS nicht erreichbar.")
    print("Bitte auf der NAS einen Ordner UEFA freigeben – mit den gleichen Rechten wie FIFA – und den Befehl nochmal ausführen.")
    sys.exit(1)
PF = "/etc/enigma2/embyflownext_pins.json"
try:
    pins = json.load(open(PF))
except Exception:
    pins = []
pins = [p for p in pins if p.get("name") != "UEFA"] + [{"path": target, "name": "UEFA"}]
json.dump(pins, open(PF, "w"), indent=1)
open("/tmp/uefa_ziel", "w").write(target)
print("UEFA ist eingebunden: " + target)
PY
[ -f /tmp/uefa_ziel ] || exit 1
ZIEL=$(cat /tmp/uefa_ziel); rm -f /tmp/uefa_ziel
SRC=$(find /media/hdd /media/usb /media/mmc -maxdepth 3 -type d -name "UEFA EURO 2024" 2>/dev/null | head -n 1)
if [ -n "$SRC" ]; then
  echo "Kopiere EM-Aufnahmen im Hintergrund (ca. 17 GB) – Stand: cat /tmp/uefa.log"
  nohup sh -c 'cp -n "$1"/* "$2"/ && echo "KOPIEREN FERTIG" || echo "KOPIEREN FEHLER"' x "$SRC" "$ZIEL" > /tmp/uefa.log 2>&1 &
fi
echo "=== fertig – Enigma2 startet neu ==="
sleep 2
init 4 && sleep 3 && init 3
