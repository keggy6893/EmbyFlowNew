#!/bin/sh
# EmbyFlow (neu): Musik ohne richtige Titel ("Track 01", leer) direkt auf der Box taggen.
# Holt die Titelliste des Albums bei iTunes und schreibt Titel, Nummer, Kuenstler, Album, Jahr, Genre
# (und das Cover, falls keins drin ist) in die MP3/FLAC-Dateien. Vor jedem Album wird gefragt.
# Aufruf: sh musik_taggen.sh            -> alle Musik-Orte durchsuchen
#         sh musik_taggen.sh /pfad/album -> nur dieses Album
python3 - "$@" <<'PY'
import json, os, re, ssl, sys, time, urllib.request, urllib.parse, zipimport

LIBDIR = "/etc/enigma2/embyflownext_lib"
AUDIO = (".mp3", ".flac")
VIDEO = (".mp4", ".mkv", ".m4v", ".avi", ".mov", ".ts", ".m2ts", ".iso", ".vob", ".wmv", ".mpg", ".mpeg", ".divx")
SKIP = ("@eadir", "#recycle", "#snapshot", "bdmv", "video_ts", "backdrops", "theme-music", ".thumbnails",
        "movie", "timeshift", "picon", "epg", "lost+found", "extras", "trailers")
CTX = ssl.create_default_context()


def say(text=""):
    print(text)
    sys.stdout.flush()


def get(url, binary=False):
    req = urllib.request.Request(url, headers={"User-Agent": "EmbyFlowNext-Tagger/1 ( https://github.com/keggy6893/EmbyFlowNew )"})
    data = urllib.request.urlopen(req, timeout=20, context=CTX).read()
    return data if binary else json.loads(data.decode("utf-8", "replace"))


# ---------------------------------------------------------------- mutagen besorgen (reines Python, keine Installation noetig)
def load_mutagen():
    try:
        import mutagen  # noqa
        return True
    except ImportError:
        pass
    os.makedirs(LIBDIR, exist_ok=True)
    wheel = os.path.join(LIBDIR, "mutagen.whl")
    if not os.path.isfile(wheel):
        say("Lade das Tag-Werkzeug (mutagen) einmalig herunter …")
        try:
            os.system("opkg install python3-mutagen >/dev/null 2>&1")
            import importlib
            importlib.invalidate_caches()
            import mutagen  # noqa
            return True
        except ImportError:
            pass
        try:
            info = get("https://pypi.org/pypi/mutagen/json")
            url = [u["url"] for u in info["urls"] if u["filename"].endswith("py3-none-any.whl")][0]
            with open(wheel + ".tmp", "wb") as fh:
                fh.write(get(url, binary=True))
            os.replace(wheel + ".tmp", wheel)
        except Exception as error:
            say("FEHLER: Tag-Werkzeug nicht ladbar (%s)." % type(error).__name__)
            return False
    sys.path.insert(0, wheel)
    try:
        import mutagen  # noqa
        return True
    except ImportError:
        say("FEHLER: Tag-Werkzeug kaputt, bitte %s loeschen und neu starten." % wheel)
        return False


# ---------------------------------------------------------------- Musik finden
def roots():
    out = ["/media/net", "/media/hdd", "/media/usb", "/media/usb2", "/media/usb3"]
    try:
        for line in open("/etc/auto.network"):
            line = line.strip()
            if line and not line.startswith("#"):
                out.append("/media/autofs/" + line.split()[0])
    except Exception:
        pass
    seen, res = set(), []
    for r in out:
        if os.path.isdir(r):
            rp = os.path.realpath(r)
            if rp not in seen:
                seen.add(rp)
                res.append(r)
    return res


def natkey(name):
    return [int(t) if t.isdigit() else t.lower() for t in re.split(r"(\d+)", name)]


def audio_files(folder):
    try:
        names = os.listdir(folder)
    except OSError:
        return []
    if any(n.lower().endswith(VIDEO) for n in names) or any(n.lower() in ("video_ts", "bdmv") for n in names):
        return []
    return sorted((n for n in names if n.lower().endswith(AUDIO) and not re.match(r"^theme\d*\.", n, re.I)),
                  key=natkey)


GENERIC = re.compile(r"^\s*(track|titel|title|audio|song|piste)?[\s_\-.]*\d{0,3}\s*$", re.I)


def tags_of(path):
    import mutagen
    try:
        f = mutagen.File(path, easy=True)
    except Exception:
        return {}
    if f is None or f.tags is None:
        return {}
    return {k: (v[0] if isinstance(v, list) and v else v) for k, v in f.tags.items()}


def needs_tagging(folder, files):
    """Album braucht Tags, wenn die meisten Titel fehlen oder nur 'Track N' heissen."""
    bad = 0
    for name in files:
        title = str(tags_of(os.path.join(folder, name)).get("title") or "")
        if not title or GENERIC.match(title):
            bad += 1
    return bad >= max(1, len(files) * 0.6)


def find_albums(start):
    out = []
    for root in start:
        base = root.rstrip("/").count("/")
        for folder, dirs, _f in os.walk(root):
            dirs[:] = [d for d in dirs if d.lower() not in SKIP and not d.startswith(".")]
            if folder.rstrip("/").count("/") - base > 5:
                dirs[:] = []
                continue
            files = audio_files(folder)
            if len(files) >= 3 and needs_tagging(folder, files):
                out.append((folder, files))
    return out


# ---------------------------------------------------------------- Titelliste bei iTunes
def norm(text):
    text = re.sub(r"\(.*?\)|\[.*?\]", " ", str(text or "").lower())
    text = text.replace("ß", "ss").replace("ä", "ae").replace("ö", "oe").replace("ü", "ue")
    return " ".join(re.findall(r"[a-z0-9]+", text))


def guess(folder, files):
    """(Kuenstler, Album) aus vorhandenen Tags oder dem Ordnernamen."""
    t = tags_of(os.path.join(folder, files[0]))
    artist, album = str(t.get("albumartist") or t.get("artist") or ""), str(t.get("album") or "")
    name = os.path.basename(folder.rstrip("/"))
    name = re.sub(r"[_.]+", " ", name)
    name = re.sub(r"\b(19|20)\d\d\b|\b(mp3|flac|web|cd|cdda|\d+\s?kbps|vbr|ddz|int|remastered)\b", " ", name, flags=re.I)
    if " - " in name:
        a, b = name.split(" - ", 1)
        artist, album = artist or a.strip(), album or b.strip()
    else:
        album = album or name.strip()
        if not artist:
            parent = os.path.basename(os.path.dirname(folder.rstrip("/")))
            if parent.lower() not in ("musik", "music", "mp3", "flac", "alben", "audio"):
                artist = parent
    return artist.strip(), re.sub(r"\s+", " ", album).strip(" -")


def lookup(artist, album, count):
    """Erst iTunes, dann MusicBrainz (kennt fast jede Ausgabe). Nur bei genau gleicher Titelzahl."""
    seen = []
    coll, songs = lookup_itunes(artist, album, count, seen)
    if not songs:
        coll, songs = lookup_mb(artist, album, count, seen)
    if not songs and seen:
        say("   Gefundene Ausgaben: " + ", ".join(sorted(set(seen))[:8]))
    return coll, songs


def lookup_itunes(artist, album, count, seen):
    term = urllib.parse.quote((artist + " " + album).strip())
    res = get("https://itunes.apple.com/search?term=%s&entity=album&limit=25&country=DE" % term).get("results") or []
    want = norm(album)
    best = None
    for r in res:
        name = norm(r.get("collectionName"))
        if want and (want in name or name in want):
            seen.append("%s (%s Titel)" % (r.get("collectionName"), r.get("trackCount")))
        if int(r.get("trackCount") or 0) != count:
            continue                                   # Anzahl muss genau passen, sonst lieber nichts
        score = 2 if name == want else (1 if want and (want in name or name in want) else 0)
        if artist and norm(artist) not in norm(r.get("artistName")) and norm(r.get("artistName")) not in norm(artist):
            continue
        if score and (not best or score > best[0]):
            best = (score, r)
    if not best:
        return None, []
    coll = best[1]
    coll["cover_url"] = (coll.get("artworkUrl100") or "").replace("100x100", "600x600")
    songs = get("https://itunes.apple.com/lookup?id=%s&entity=song&country=DE" % coll["collectionId"]).get("results") or []
    songs = [s for s in songs if s.get("wrapperType") == "track"]
    songs.sort(key=lambda s: (int(s.get("discNumber") or 1), int(s.get("trackNumber") or 0)))
    return coll, songs if len(songs) == count else []


def lookup_mb(artist, album, count, seen):
    """MusicBrainz: Ausgabe mit genau count Titeln suchen (1 Abruf/Sekunde, wie von MusicBrainz verlangt)."""
    q = 'release:"%s" AND tracks:%d' % (album.replace('"', ""), count)
    if artist:
        q += ' AND artist:"%s"' % artist.replace('"', "")
    time.sleep(1)
    data = get("https://musicbrainz.org/ws/2/release/?fmt=json&limit=15&query=" + urllib.parse.quote(q))
    want = norm(album)
    rel = None
    for r in data.get("releases") or []:
        name = norm(r.get("title"))
        seen.append("%s (%s Titel)" % (r.get("title"), r.get("track-count")))
        if int(r.get("track-count") or 0) == count and want and (name == want or want in name or name in want):
            rel = r
            break
    if not rel:
        return None, []
    time.sleep(1)
    full = get("https://musicbrainz.org/ws/2/release/%s?fmt=json&inc=recordings+artist-credits" % rel["id"])
    album_artist = "".join((c.get("name") or "") + (c.get("joinphrase") or "") for c in full.get("artist-credit") or [])
    media = full.get("media") or []
    songs = []
    for m in media:
        for t in m.get("tracks") or []:
            credit = "".join((c.get("name") or "") + (c.get("joinphrase") or "")
                             for c in t.get("artist-credit") or []) or album_artist
            songs.append({"trackName": t.get("title") or "", "trackNumber": t.get("position") or len(songs) + 1,
                          "trackCount": len(m.get("tracks") or []), "discNumber": m.get("position") or 1,
                          "discCount": len(media), "artistName": credit})
    coll = {"artistName": album_artist, "collectionName": full.get("title") or album,
            "releaseDate": full.get("date") or "",
            "cover_url": "https://coverartarchive.org/release/%s/front-500" % rel["id"]}
    return coll, songs if len(songs) == count else []


# ---------------------------------------------------------------- schreiben
def write(folder, files, coll, songs, cover):
    import mutagen
    from mutagen.easyid3 import EasyID3
    from mutagen.id3 import ID3, APIC, ID3NoHeaderError
    from mutagen.flac import FLAC, Picture
    year = str(coll.get("releaseDate") or "")[:4]
    discs = max(int(s.get("discCount") or 1) for s in songs)
    for name, s in zip(files, songs):
        path = os.path.join(folder, name)
        values = {"title": s.get("trackName") or "", "artist": s.get("artistName") or coll.get("artistName") or "",
                  "albumartist": coll.get("artistName") or "", "album": coll.get("collectionName") or "",
                  "tracknumber": "%s/%s" % (s.get("trackNumber"), s.get("trackCount")),
                  "genre": s.get("primaryGenreName") or ""}
        if year:
            values["date"] = year
        if discs > 1:
            values["discnumber"] = "%s/%s" % (s.get("discNumber") or 1, discs)
        if name.lower().endswith(".mp3"):
            try:
                tags = EasyID3(path)
            except ID3NoHeaderError:
                f = mutagen.File(path, easy=True)
                f.add_tags()
                f.save()
                tags = EasyID3(path)
            for k, v in values.items():
                if v:
                    tags[k] = v
            tags.save(v2_version=3)
            if cover:
                id3 = ID3(path)
                if not id3.getall("APIC"):
                    id3.add(APIC(encoding=3, mime="image/jpeg", type=3, desc="Cover", data=cover))
                    id3.save(v2_version=3)
        else:
            f = FLAC(path)
            for k, v in values.items():
                if v:
                    f[k] = v
            if cover and not f.pictures:
                pic = Picture()
                pic.type, pic.mime, pic.data = 3, "image/jpeg", cover
                f.add_picture(pic)
            f.save()
        say("   ✓ %s  ->  %s" % (name[:40], values["title"]))


def ask(text):
    try:
        with open("/dev/tty") as tty:
            sys.stdout.write(text)
            sys.stdout.flush()
            return tty.readline().strip().lower()
    except Exception:
        return ""


def main():
    say("=== EmbyFlow: Musik richtig taggen ===")
    if not load_mutagen():
        return
    start = [a for a in sys.argv[1:] if os.path.isdir(a)]
    if not start:
        word = ask("Welches Album? Ein Wort aus dem Namen eingeben (z. B. freiheit)\n"
                   "oder nur Enter fuer alle Alben: ")
        if word:
            say("Suche Ordner mit '%s' …" % word)
            hits = []
            for root in roots():
                base = root.rstrip("/").count("/")
                for folder, dirs, _f in os.walk(root):
                    dirs[:] = [d for d in dirs if d.lower() not in SKIP and not d.startswith(".")]
                    if folder.rstrip("/").count("/") - base > 5:
                        dirs[:] = []
                    elif word.lower() in os.path.basename(folder).lower() and audio_files(folder):
                        hits.append(folder)
            if not hits:
                say("Kein Album-Ordner mit '%s' gefunden." % word)
                return
            if len(hits) > 1:
                for i, h in enumerate(hits[:20], 1):
                    say("  %d = %s" % (i, h))
                pick = ask("Welche Nummer? ")
                if not pick.isdigit() or not 1 <= int(pick) <= len(hits[:20]):
                    say("Abbruch.")
                    return
                hits = [hits[int(pick) - 1]]
            folder = hits[0]
            files = audio_files(folder)
            say("Album-Ordner: %s" % folder)
            albums = [(folder, files)] if len(files) >= 1 else []
        else:
            start = roots()
    if start:
        say("Suche Alben ohne richtige Titel in: %s" % ", ".join(start))
        albums = find_albums(start)
    if not albums:
        say("Alles gut: kein Album mit 'Track 01' oder leeren Titeln gefunden.")
        return
    say("%d Album/Alben gefunden.\n" % len(albums))
    auto = False
    done = 0
    for folder, files in albums:
        say("-" * 60)
        say("Ordner: %s (%d Dateien)" % (folder, len(files)))
        if not os.access(folder, os.W_OK):
            say("   uebersprungen: Ordner ist nur lesbar eingebunden (NAS-Freigabe ohne Schreibrecht).")
            continue
        artist, album = guess(folder, files)
        try:
            coll, songs = lookup(artist, album, len(files))
            time.sleep(1)                               # iTunes schonen
        except Exception as error:
            say("   uebersprungen: iTunes nicht erreichbar (%s)" % type(error).__name__)
            continue
        if not coll or not songs:
            say("   uebersprungen: keine Ausgabe mit genau %d Titeln gefunden (gesucht: %s – %s)" % (len(files), artist, album))
            continue
        say("   Gefunden: %s – %s (%s) [%s]" % (coll.get("artistName"), coll.get("collectionName"),
                                              str(coll.get("releaseDate") or "")[:4],
                                              "MusicBrainz" if "musicbrainz" in coll.get("cover_url", "") or
                                              "coverartarchive" in coll.get("cover_url", "") else "iTunes"))
        for name, s in list(zip(files, songs))[:len(files)]:
            say("   %-34s -> %d. %s" % (name[:34], int(s.get("trackNumber") or 0), s.get("trackName")))
        answer = "j" if auto else ask("   Schreiben? j = ja, n = nein, a = ja fuer alle, q = beenden: ")
        if answer == "q":
            break
        if answer == "a":
            auto, answer = True, "j"
        if answer != "j":
            say("   nicht geaendert.")
            continue
        cover = b""
        try:
            url = coll.get("cover_url") or ""
            cover = get(url, binary=True) if url else b""
            if cover[:2] != b"\xff\xd8":
                cover = b""                            # nur echtes JPEG als Cover
        except Exception:
            pass
        try:
            write(folder, files, coll, songs, cover)
            done += 1
        except Exception as error:
            say("   FEHLER beim Schreiben: %s" % error)
    say("\nFertig: %d Album/Alben getaggt. In EmbyFlow 'Musik (NAS)' neu oeffnen." % done)


main()
PY
