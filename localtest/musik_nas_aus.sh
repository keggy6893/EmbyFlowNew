#!/bin/sh
# EmbyFlow: "Musik (NAS)" wieder einblenden (die Emby-Musik blendet EmbyFlow ab E3h.189 selbst aus) und aktualisieren
python3 - <<'PY'
import json, os
p = "/etc/enigma2/embyflownext_nav.json"
try:
    d = json.load(open(p)) if os.path.exists(p) else {}
except Exception:
    d = {}
d["hidden"] = [k for k in d.get("hidden") or [] if k != "act:music"]
json.dump(d, open(p, "w"))
print("Musik (NAS) ist wieder eingeblendet")
PY
wget -q -O /tmp/embyflow_install.sh https://raw.githubusercontent.com/keggy6893/EmbyFlowNew/main/install.sh && sh /tmp/embyflow_install.sh
