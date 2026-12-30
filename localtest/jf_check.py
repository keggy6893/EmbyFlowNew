# EmbyFlow: liest den AKTIVEN Server direkt aus (Bibliotheken, Zahlen, Weiterschauen) – ohne Passwoerter
import sys, time
sys.path.insert(0, "/usr/lib/enigma2/python")
from Plugins.Extensions.EmbyFlowNext.core import settings as S
from Plugins.Extensions.EmbyFlowNext.core.emby import EmbyClient

st = S.get()
srv = st.active_server
c = EmbyClient(srv["address"], srv["username"], srv["password"])
c.kind = c.kind or srv.get("kind") or ""
info = c.public_info()
print("SERVER  :", info.get("ServerName"), "|", info.get("ProductName") or "Emby", info.get("Version"),
      "| erkannt als:", c.kind)
c.ensure_login()
views = c.get("/Users/{user}/Views").get("Items") or []
print("\nBIBLIOTHEKEN auf dem Server (%d):" % len(views))
for v in views:
    def n(t):
        time.sleep(0.3)                     # sanft zum Server
        try:
            return c.get("/Users/{user}/Items", {"ParentId": v["Id"], "Recursive": "true", "IncludeItemTypes": t,
                                                  "Limit": "0"}).get("TotalRecordCount", 0)
        except Exception:
            return "?"
    print("  %-24s Typ=%-10s Filme=%-6s Serien=%-6s Folgen=%-7s Hoerbuch=%-5s Musik=%s" % (
        v.get("Name"), v.get("CollectionType") or "-", n("Movie"), n("Series"), n("Episode"),
        n("AudioBook"), n("Audio")))
res = c.get("/Users/{user}/Items/Resume", {"Limit": "6", "MediaTypes": "Video"}).get("Items") or []
print("\nWEITERSCHAUEN laut Server:", ", ".join(i.get("Name", "?") for i in res) or "(leer)")
lat = c.get("/Users/{user}/Items", {"SortBy": "DateCreated", "SortOrder": "Descending", "Recursive": "true",
                                     "IncludeItemTypes": "Movie", "Limit": "6"}).get("Items") or []
print("NEUESTE FILME laut Server:", ", ".join(i.get("Name", "?") for i in lat))
