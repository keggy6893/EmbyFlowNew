#!/bin/sh
# EmbyFlow (neu): Seerr-Anmeldung pruefen. Zeigt nur HTTP-Code und Meldung, nie das Passwort.
URL=${1:-https://wunsch.streamboy.tv}
printf "Seerr-E-Mail: "; read EMAIL
printf "Seerr-Passwort (wird nicht angezeigt): "; stty -echo 2>/dev/null; read PASS; stty echo 2>/dev/null; echo
EMAIL="$EMAIL" PASS="$PASS" URL="$URL" python3 - <<'PY'
import json, os, ssl, urllib.request, urllib.error
url, email, pw = os.environ["URL"].rstrip("/"), os.environ["EMAIL"].strip(), os.environ["PASS"]
ctx = ssl.create_default_context()
def call(path, body=None):
    req = urllib.request.Request(url + "/api/v1" + path, data=None if body is None else json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json", "Accept": "application/json",
                                          "User-Agent": "EmbyFlowNext-Seerr/1"})
    try:
        r = urllib.request.urlopen(req, timeout=12, context=ctx)
        return r.status, r.read()[:400].decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read()[:300].decode("utf-8", "replace")
    except Exception as e:
        return 0, type(e).__name__
code, txt = call("/settings/public")
try:
    d = json.loads(txt)
    print("Server: localLogin=%s mediaServerLogin=%s" % (d.get("localLogin"), d.get("mediaServerLogin")))
except Exception:
    print("settings/public HTTP", code)
print("E-Mail hat @:", "@" in email, "| Laenge E-Mail:", len(email), "| Laenge Passwort:", len(pw),
      "| Leerzeichen am Rand:", pw != pw.strip() or email != os.environ["EMAIL"])
for kind, body in (("local", {"email": email, "password": pw}), ("jellyfin", {"username": email, "password": pw})):
    code, txt = call("/auth/" + kind, body)
    msg = ""
    try:
        msg = json.loads(txt).get("message") or ""
    except Exception:
        msg = txt[:80] if code != 200 else ""
    print("Anmeldung %-8s HTTP %s %s" % (kind, code, ("OK" if code == 200 else msg)))
PY
