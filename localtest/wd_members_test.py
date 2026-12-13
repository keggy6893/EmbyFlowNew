# -*- coding: utf-8 -*-
# EmbyFlow – Diagnose: Bandmitglieder + Fotos direkt aus Wikidata (ohne MusicBrainz). Liest nur.
import json
import time
import urllib.parse
import urllib.request

WD = "https://www.wikidata.org/w/api.php"
UA = "EmbyFlowE2/0.6 ( https://github.com/keggy6893 )"
BANDS = [("Pink Floyd", "83d91898-7763-47d7-b03b-b92132375c47"),
         ("Queen", "0383dadf-2a4e-4d10-a46a-e9e041da8eb3"),
         ("Metallica", "65f4f0c5-ef9e-490c-aee3-909e7ae6b2ab"),
         ("Die Ärzte", "")]                     # ohne MBID: Suche per Name


def get(params):
    url = WD + "?" + urllib.parse.urlencode(dict(params, format="json"))
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    return json.loads(urllib.request.urlopen(req, timeout=15).read().decode("utf-8"))


def claim_ids(ent, prop):
    out = []
    for c in ent.get("claims", {}).get(prop, []):
        v = c.get("mainsnak", {}).get("datavalue", {}).get("value")
        if isinstance(v, dict) and v.get("id"):
            out.append(v["id"])
        elif isinstance(v, str):
            out.append(v)
    return out


def label(ent):
    lab = ent.get("labels", {})
    return (lab.get("de") or lab.get("en") or {}).get("value", "?")


for name, mbid in BANDS:
    t0 = time.time()
    try:
        if mbid:
            r = get({"action": "query", "list": "search", "srsearch": "haswbstatement:P434=%s" % mbid})
            hits = r.get("query", {}).get("search", [])
            qid = hits[0]["title"] if hits else ""
        else:
            r = get({"action": "wbsearchentities", "search": name, "language": "de", "type": "item", "limit": 1})
            qid = (r.get("search") or [{}])[0].get("id", "")
        t1 = time.time()
        band = get({"action": "wbgetentities", "ids": qid, "props": "claims"})["entities"][qid]
        mids = claim_ids(band, "P527")
        t2 = time.time()
        print("== %s -> %s  (Suche %.2fs, Band %.2fs, %d Mitglieder)" % (name, qid, t1 - t0, t2 - t1, len(mids)))
        if not mids:
            continue
        ents = get({"action": "wbgetentities", "ids": "|".join(mids[:20]), "props": "labels|claims",
                    "languages": "de|en"})["entities"]
        instr = set()
        for m in mids[:20]:
            instr.update(claim_ids(ents.get(m, {}), "P1303")[:3])
        ilab = {}
        if instr:
            ie = get({"action": "wbgetentities", "ids": "|".join(list(instr)[:50]), "props": "labels",
                      "languages": "de|en"})["entities"]
            ilab = {k: label(v) for k, v in ie.items()}
        t3 = time.time()
        for m in mids[:8]:
            e = ents.get(m, {})
            foto = (claim_ids(e, "P18") or [""])[0]
            rolle = ", ".join(ilab.get(i, "") for i in claim_ids(e, "P1303")[:3])
            print("   %-22s %-34s Foto: %s" % (label(e)[:22], rolle[:34], "ja" if foto else "NEIN"))
        print("   (Mitglieder+Instrumente %.2fs, gesamt %.2fs)" % (t3 - t2, t3 - t0))
    except Exception as e:
        print("== %s FEHLER %s nach %.2fs" % (name, e, time.time() - t0))
print("FERTIG")
