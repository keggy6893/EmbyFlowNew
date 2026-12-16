# EmbyFlow: Bild vom Box-Display (Framebuffer) als /tmp/display.png speichern. Nur lesen, aendert nichts.
import glob, os, struct, sys, zlib


def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)


def shot(fbname):
    base = "/sys/class/graphics/%s/" % fbname
    w, h = map(int, open(base + "virtual_size").read().strip().split(","))
    bpp = int(open(base + "bits_per_pixel").read().strip())
    try:
        vw, vh = map(int, open(base + "modes").read().split("\n")[0].split(":")[-1].split("p")[0].split("x"))
        h = min(h, vh)
    except Exception:
        h = min(h, 240) if w <= 480 else h
    stride = w * bpp // 8
    try:
        stride = int(open(base + "stride").read().strip())
    except Exception:
        pass
    raw = open("/dev/" + fbname, "rb").read(stride * h)
    rows = []
    for y in range(h):
        r = raw[y * stride:y * stride + w * bpp // 8]
        if bpp == 32:
            px = b"".join(bytes((r[i + 2], r[i + 1], r[i])) for i in range(0, len(r), 4))
        elif bpp == 16:
            px = b"".join(bytes((((v >> 11) & 31) << 3, ((v >> 5) & 63) << 2, (v & 31) << 3))
                          for v in struct.unpack("<%dH" % (len(r) // 2), r))
        else:
            px = b"".join(bytes((v, v, v)) for v in r)
        rows.append(b"\0" + px)
    out = "/tmp/display.png"
    with open(out, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">2I5B", w, h, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(b"".join(rows), 6)) + chunk(b"IEND", b""))
    print("fertig: %s  (%s %dx%d, %d bit)" % (out, fbname, w, h, bpp))


names = sorted(os.path.basename(p) for p in glob.glob("/sys/class/graphics/fb*"))
print("Framebuffer gefunden:", ", ".join(names) or "keiner")
pick = [n for n in names if n != "fb0"] or names
if not pick:
    sys.exit("Kein Display-Framebuffer gefunden.")
shot(pick[0])
