# SPDX-License-Identifier: LicenseRef-MITNC-1.0
# Copyright (c) 2026 kobonova
"""Rebuild Pivot RB12 fonts or extract verified copies from a release archive.
The bitmap fonts themselves are distributed under OFL-1.1.
"""

import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parent
LOCK = json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))
SIZES = {
    11: ("Hint", 16, 13),
    12: ("Sans", 16, 13),
    14: ("Menu", 27, 19),
    15: ("Bold", 20, 16),
    19: ("Sans", 24, 19),
    26: ("Digits", 26, 21),
    46: ("Sans", 47, 41),
}


def sha(data):
    return hashlib.sha256(data).hexdigest()


def render(n, convttf, work, paths):
    opts = ["-r", "6", "-Ta", "-6"] if n == 14 else []
    target = work / f"{n}.fnt"
    face = paths[1 if n == 15 else 0]
    cmd = [
        convttf,
        *opts,
        "-p",
        str(n),
        "-X",
        "72",
        "-s",
        "32",
        "-l",
        "65535",
        "-o",
        str(target),
        str(face),
    ]
    log = subprocess.check_output(cmd, stderr=subprocess.STDOUT).decode(
        errors="replace"
    )
    if re.search(r"Error!|[1-9]\d* glyphs had errors", log):
        raise ValueError(log[-300:])


HDR = struct.Struct("<4s4H6I")


def load(blob):
    """Read RB12 data. Offsets shared with the fallback are unassigned."""
    ident, maxw, h, a, bpp, first, default, num, nbytes, nof, nw = HDR.unpack_from(blob)
    assert ident == b"RB12" and bpp == 1 and nof == nw == num and 0 < a <= h
    step = 4 if nbytes >= 0xFFDB else 2
    of = (HDR.size + nbytes + step - 1) & -step
    offsets = struct.unpack_from("<%d%s" % (num, "I" if step == 4 else "H"), blob, of)
    widths = blob[of + step * num :]
    assert len(widths) == num and max(widths) == maxw
    glyphs = {}
    for i, (p, w) in enumerate(zip(offsets, widths)):
        code = first + i
        if code != default and p == offsets[default - first]:
            continue
        if w == 0:
            continue
        size = (w * h + 1) // 2
        assert p + size <= nbytes
        glyphs[code] = (w, blob[HDR.size + p : HDR.size + p + size])
    return glyphs, h, a


def serialize(glyphs, h, a):
    """Store glyphs in codepoint order using Rockbox’s 16/32-bit offset convention."""
    first, last = min(glyphs), max(glyphs)
    size = last - first + 1
    offsets = {}
    ink = bytearray()
    fallback = ord("?")
    for c, (w, pixels) in sorted(glyphs.items()):
        assert len(pixels) == (w * h + 1) // 2
        offsets[c] = len(ink)
        ink.extend(pixels)
        if len(ink) & 1:
            ink.append(255)
    widths = bytes(glyphs.get(i, glyphs[fallback])[0] for i in range(first, last + 1))
    step = 4 if len(ink) >= 0xFFDB else 2
    header = HDR.pack(
        b"RB12", max(widths), h, a, 1, first, fallback, size, len(ink), size, size
    )
    table = struct.pack(
        "<%d%s" % (size, "I" if step == 4 else "H"),
        *(offsets.get(i, offsets[fallback]) for i in range(first, last + 1)),
    )
    return header + ink + bytes((-len(ink)) % step) + table + widths


def packed(block):
    if len(block) % 2:
        block.append(15)
    return bytes(low + (r << 4) for low, r in zip(block[::2], block[1::2]))


def render_glyph(font, ch, h, a):
    mask, (left, y) = font.getmask2(ch, mode="L", anchor="ls")
    w = max(1, round(font.getlength(ch)))
    bb = mask.getbbox()
    if not bb:
        return w, b"\xff" * ((w * h + 1) // 2)
    left_edge, t, r, b = bb
    x = max(0, left + left_edge)
    w = max(w, x + r - left_edge)
    assert b - t <= h, ch
    baseline = max(0, min(h - (b - t), a + y + t))
    pixels = bytearray([15]) * (w * h)
    for row in range(b - t):
        idx = (row + t) * mask.size[0]
        dest = (row + baseline) * w + x
        pixels[dest : dest + r - left_edge] = bytes(
            15 - (mask[q] + 8) // 17 for q in range(idx + left_edge, idx + r)
        )
    return w, packed(pixels)


def add_tracking(items, h):
    """Reserve a pixel of breathing room for CJK glyphs in the hint row."""
    for code, (w, blob) in list(items.items()):
        if not (0x2E80 <= code <= 0x9FFF or 0xFF01 <= code <= 0xFFEF):
            continue
        mask = (1 << (4 * w)) - 1
        src = int.from_bytes(blob, "little")
        val = 0
        for i in range(h):
            val |= ((src >> (w * i * 4)) & mask | 15 << (w * 4)) << ((w + 1) * i * 4)
        items[code] = (w + 1, val.to_bytes(((w + 1) * h + 1) // 2, "little"))


def figures(d):
    """Use Outfit’s GSUB tabular numerals only when rasterizing digits."""

    def u(i):
        return struct.unpack_from(">H", d, i)[0]

    tabs = {d[i : i + 4]: i for i in range(12, 12 + 16 * u(4), 16)}

    def ptr(tag):
        return struct.unpack_from(">I", d, tabs[tag] + 8)[0]

    g = ptr(b"GSUB")
    f = g + u(g + 6)
    lookups = g + u(g + 8)
    t = next(i for i in range(f + 2, f + 2 + 6 * u(f), 6) if d[i : i + 4] == b"tnum")
    p = f + u(t + 4)
    assert u(p + 2) == 1
    lo = lookups + u(lookups + 2 + 2 * u(p + 4))
    assert u(lo) == 1 and u(lo + 4) == 1
    s = lo + u(lo + 6)
    c = s + u(s + 2)
    assert u(s) == 1 and u(c) == 2 and u(c + 2) == 1 and u(c + 6) - u(c + 4) == 9
    delta = struct.unpack_from(">h", d, s + 4)[0]
    mp = ptr(b"cmap")
    t = next(
        i
        for i in range(mp + 4, mp + 4 + 8 * u(mp + 2), 8)
        if (u(i), u(i + 2)) == (3, 1)
    )
    q = mp + struct.unpack_from(">I", d, t + 4)[0]
    assert u(q) == 4
    n = u(q + 6) // 2
    gids = []
    for ch in range(48, 58):
        end = next(e for e in range(q + 14, q + 14 + n * 2, 2) if u(e) >= ch)
        start = end + 2 * n + 2
        ro = start + 4 * n
        assert u(start) <= ch
        gid = u(ro + u(ro) + 2 * (ch - u(start))) if u(ro) else ch
        gids.append((gid + u(start + 2 * n)) % 65536)
    assert sorted(gids) == list(range(u(c + 4), u(c + 6) + 1))
    # A temporary cmap for digit rasterization only. No TTF is saved.
    sub = struct.pack(
        ">26H",
        4,
        52,
        0,
        4,
        4,
        1,
        0,
        57,
        65535,
        0,
        48,
        65535,
        0,
        1,
        4,
        0,
        *[i + delta for i in gids],
    )
    table = struct.pack(">HHHHI", 0, 1, 3, 1, 12) + sub

    def check(data):
        return sum(t[0] for t in struct.iter_unpack(">I", data)) % 2**32

    out = bytearray(d + b"\0" * (-len(d) % 4))
    struct.pack_into(">III", out, tabs[b"cmap"] + 4, check(table), len(out), len(table))
    out.extend(table)
    struct.pack_into(">I", out, ptr(b"head") + 8, 0)
    struct.pack_into(">I", out, ptr(b"head") + 8, (0xB1B0AFBA - check(out)) % 2**32)
    return io.BytesIO(out)


weights = {11: 450, 12: 400, 14: 400, 15: 650, 19: 400, 26: 500, 46: 400}


def cmap4(d):
    """Get Unicode BMP codepoints from the Latin input’s format 4 cmap."""
    off = next(
        off
        for tag, _, off, _ in struct.iter_unpack(
            ">4sIII", d[12 : 12 + 16 * struct.unpack_from(">H", d, 4)[0]]
        )
        if tag == b"cmap"
    )
    for j in range(struct.unpack_from(">H", d, off + 2)[0]):
        platform, enc, p = struct.unpack_from(">HHI", d, off + 4 + j * 8)
        p += off
        if platform == 3 and enc == 1 and struct.unpack_from(">H", d, p)[0] == 4:
            break
    else:
        raise ValueError("No Windows BMP cmap")
    n = struct.unpack_from(">H", d, p + 6)[0] // 2

    def u(q):
        return struct.unpack_from(">H", d, q)[0]

    chars = set()
    for j in range(n):
        end = p + 14 + j * 2
        start = end + 2 * n + 2
        delta = start + 2 * n
        ro = delta + 2 * n
        for c in range(u(start), u(end) + 1):
            k = u(ro + u(ro) + 2 * (c - u(start))) if u(ro) else c
            if k and (k + u(delta)) % 65536:
                chars.add(c)
    return chars


def adapt(w, blob, oh, oa, h, a):
    # Move the entire glyph when a nonempty row would be outside the target cell.
    bits = ~int.from_bytes(blob, "little") & ((1 << (w * oh * 4)) - 1)
    row = w * 4
    if bits:
        top = ((bits & -bits).bit_length() - 1) // row
        bot = (bits.bit_length() - 1) // row + 1
        if bot - top > h:
            return None
        shift = min(max(a - oa, -top), h - bot)
        bits = bits << row * shift if shift >= 0 else bits >> row * (-shift)
    return (w, ((1 << (row * h)) - 1 - bits).to_bytes((w * h + 1) // 2, "little"))


def tabular(g, h):
    digits = list(range(48, 58))
    mx = max(g[c][0] for c in digits)
    for c in digits:
        w, b = g[c]
        bits = ~int.from_bytes(b, "little") & ((1 << (w * h * 4)) - 1)
        shift = (mx - w) // 2
        val = sum(
            ((bits >> (w * i * 4)) & ((1 << (w * 4)) - 1)) << ((i * mx + shift) * 4)
            for i in range(h)
        )
        g[c] = mx, ((1 << (4 * h * mx)) - 1 - val).to_bytes((mx * h + 1) // 2, "little")
    return mx


def create(n, paths, lat, work):
    from PIL import ImageFont

    suffix, h, a = SIZES[n]
    label = f"{n}-Pivot-{suffix}.fnt"
    outfit = ImageFont.truetype(str(paths[2]), n, layout_engine=ImageFont.Layout.BASIC)
    outfit.set_variation_by_axes([weights[n]])
    cjk = ImageFont.truetype(
        str(paths[1 if n == 15 else 0]), n, layout_engine=ImageFont.Layout.BASIC
    )
    g = {}
    resized = 0
    if n < 26:
        src, oh, oa = load((work / f"{n}.fnt").read_bytes())
        for code, (w, blob) in src.items():
            val = adapt(w, blob, oh, oa, h, a)
            if val is None:
                # Only very tall marks. Keep the entire shape via a smaller optical size.
                f = cjk
                for sz in range(n, max(4, n // 2 - 2), -1):
                    try:
                        val = render_glyph(f, chr(code), h, a)
                        break
                    except AssertionError:
                        f = cjk.font_variant(size=sz - 1)
                assert val is not None, code
                resized += 1
            g[code] = val
        for ch in "　、。，．：；！？（）【】［］｛｝《》〈〉％＃＋＝／｜－›…·":
            g[ord(ch)] = render_glyph(cjk, ch, h, a)
        letters = {
            c
            for c in lat
            if 32 <= c <= 126
            or 160 <= c <= 0x24F
            or 0x1E00 <= c <= 0x1EFF
            or chr(c) in "‘’“”–—…›·‹"
        }
        assert set(range(32, 127)) <= letters
    else:
        letters = set(map(ord, " %+-.:0123456789?Bd" + ("/" if n == 26 else "")))
    assert letters <= lat
    for c in letters:
        g[c] = render_glyph(outfit, chr(c), h, a - int(n == 15))
    digits = ImageFont.truetype(
        figures(paths[2].read_bytes()), n, layout_engine=ImageFont.Layout.BASIC
    )
    digits.set_variation_by_axes([weights[n]])
    for code in range(48, 58):
        g[code] = render_glyph(digits, chr(code), h, a - int(n == 15))
    if n == 11:
        add_tracking(g, h)
    step = tabular(g, h)
    data = serialize(g, h, a)
    path = work / label
    path.write_bytes(data)
    decoded, rh, ra = load(path.read_bytes())
    assert (h, a) == (rh, ra) and decoded == g
    assert set(g[c][0] for c in range(48, 58)) == {step}

    def width(s):
        return sum(g[ord(c)][0] for c in s)

    probes = {
        11: [("滑动音量", 76), ("侧键暂停", 76)],
        12: [
            ("100%", 38),
            ("Pivot", 58),
            ("-100.5 dB", 57),
            ("23:59", 84),
            ("滑动选择", 74),
        ],
        14: [("Pivot  1.2", 126), ("中文、 English、 123", 190), ("240 × 320", 126)],
        15: [("01 Paper Moon", 154), ("确认应用", 132)],
        19: [("FiiO M3K", 196), ("Pivot Coral", 195), ("音乐资料库", 145)],
        26: [("59:59.99", 203), ("-100.5 dB", 203)],
        46: [("23", 110), ("59", 111)],
    }[n]
    widths = {s: width(s) for s, _ in probes}
    print(label, len(g), "mappings, adjusted", resized, "glyphs", flush=True)
    for s, limit in probes:
        assert widths[s] <= limit, (s, widths[s], limit)
    assert width("00:00.00") == width("11:11.11") == width("59:59.99")
    return dict(
        font=label,
        source_weight=weights[n],
        height=h,
        ascent=a,
        latin=len(letters),
        total=len(g),
        numeric_advance=step,
        metrics=widths,
        sha256=sha(data),
    )


def validate(folder):
    for f in LOCK["outputs"]:
        name = f["font"]
        data = (folder / name).read_bytes()
        if sha(data) != f["sha256"]:
            raise ValueError(
                f"Font mismatch: {name} ({sha(data)}). Check the rasterizer versions in README.md."
            )
        g, h, a = load(data)
        assert (len(g), h, a) == (f["total"], f["height"], f["ascent"])
        assert all(g[c][0] == f["numeric_advance"] for c in range(48, 58))
    print("All seven RB12 files match the distribution.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument(
        "--verify", action="store_true", help="check font files in --output"
    )
    mode.add_argument(
        "--inputs", type=Path, help="rebuild from the three original OpenType files"
    )
    mode.add_argument(
        "--extract",
        type=Path,
        help="extract the seven verified fonts from a release ZIP",
    )
    parser.add_argument("--output", type=Path, default=ROOT / "bin")
    parser.add_argument(
        "--convttf",
        default="convttf",
        help="path to a local Rockbox convttf executable",
    )
    args = parser.parse_args()
    if not __debug__:
        parser.error("Run without -O to enable format checks.")
    if args.verify:
        validate(args.output)
        return
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        if args.extract:
            with zipfile.ZipFile(args.extract) as z:
                for f in LOCK["outputs"]:
                    name = f["font"]
                    key = ".rockbox/fonts/" + name
                    if (
                        z.namelist().count(key) != 1
                        or z.getinfo(key).file_size != f["bytes"]
                    ):
                        raise ValueError("Wrong archive or invalid font entry: " + key)
                    (work / name).write_bytes(z.read(key))
        else:
            paths = []
            for source in LOCK["inputs"]:
                p = args.inputs / source["file"]
                if sha(p.read_bytes()) != source["sha256"]:
                    raise ValueError("Incorrect source file: " + p.name)
                paths.append(p)
            latin = cmap4(paths[2].read_bytes())
            for n in SIZES:
                if n < 26:
                    render(n, args.convttf, work, paths)
                create(n, paths, latin, work)
        validate(work)
        args.output.mkdir(exist_ok=True, parents=True)
        for f in LOCK["outputs"]:
            dst = args.output / f["font"]
            if dst.is_symlink() or (
                dst.exists() and sha(dst.read_bytes()) != f["sha256"]
            ):
                raise FileExistsError(
                    f"Refusing to replace {dst}. Select another --output directory."
                )
        for f in LOCK["outputs"]:
            dst = args.output / f["font"]
            if not dst.exists():
                shutil.copyfile(work / dst.name, dst)


if __name__ == "__main__":
    main()
