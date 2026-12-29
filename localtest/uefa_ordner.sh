#!/bin/sh
# UEFA wie FIFA: Ordner UEFA auf der FIFA-Platte der NAS, EM-Aufnahmen hinein, links in die Navigation heften
echo "=== UEFA einbinden ==="
python3 - <<'PY'
import json, os, sys
f = "/etc/enigma2/embyflownext_pins.json"
try:
    pins = json.load(open(f))
except Exception:
    pins = []
fifa = [p for p in pins if str(p.get("name", "")).upper().startswith("FIFA")]
if not fifa or not os.path.isdir(fifa[0]["path"]):
    print("FEHLER: FIFA-Platte nicht gefunden"); sys.exit(1)
uefa = os.path.join(fifa[0]["path"], "UEFA")
os.makedirs(uefa, exist_ok=True)
if not any(p.get("name") == "UEFA" for p in pins):
    pins.append({"path": uefa, "name": "UEFA"})
    json.dump(pins, open(f, "w"), indent=1)
print("Ordner und Eintrag: " + uefa)
open("/tmp/uefa_ziel", "w").write(uefa)
PY
[ -f /tmp/uefa_ziel ] || exit 1
ZIEL=$(cat /tmp/uefa_ziel)
SRC=$(find /media/hdd /media/usb /media/mmc -maxdepth 3 -type d -name "UEFA EURO 2024" 2>/dev/null | head -n 1)
if [ -n "$SRC" ]; then
  echo "Kopiere EM-Aufnahmen im Hintergrund (ca. 17 GB) – Stand: cat /tmp/uefa.log"
  nohup sh -c 'cp -n "$1"/* "$2"/ && echo "KOPIEREN FERTIG" || echo "KOPIEREN FEHLER"' x "$SRC" "$ZIEL" > /tmp/uefa.log 2>&1 &
fi
echo "=== fertig – Enigma2 startet neu ==="
sleep 2
init 4 && sleep 3 && init 3
