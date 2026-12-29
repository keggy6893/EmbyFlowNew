#!/bin/sh
# EmbyFlow Glass-Test: Optik auf Glass stellen, dann Testversion E3h.192 installieren
python3 - <<'PY'
import json
p = "/etc/enigma2/embyflownext.json"
try:
    d = json.load(open(p))
except Exception:
    d = {}
d["look"] = "glass"
json.dump(d, open(p, "w"), indent=1)
print("Optik: Glass")
PY
wget -q -O /tmp/EmbyFlowNext_E3h.192.sh "https://raw.githubusercontent.com/keggy6893/EmbyFlowNew/main/localtest/EmbyFlowNext_E3h.192.sh" && sh /tmp/EmbyFlowNext_E3h.192.sh
