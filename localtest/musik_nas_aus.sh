#!/bin/sh
# EmbyFlow: "Musik (NAS)" in der linken Leiste ausblenden und auf die aktuelle Version bringen
python3 - <<'PY'
import json, os
p = "/etc/enigma2/embyflownext_nav.json"
try:
    d = json.load(open(p)) if os.path.exists(p) else {}
except Exception:
    d = {}
h = d.setdefault("hidden", [])
if "act:music" not in h:
    h.append("act:music")
json.dump(d, open(p, "w"))
print("Musik (NAS) wird ausgeblendet")
PY
wget -q -O /tmp/embyflow_install.sh https://raw.githubusercontent.com/keggy6893/EmbyFlowNew/main/install.sh && sh /tmp/embyflow_install.sh
