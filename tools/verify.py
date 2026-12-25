#!/usr/bin/env python3
# SPDX-License-Identifier: LicenseRef-MITNC-1.0
# Copyright 2026 kobonova
"""Verify the three published Pivot packages without mounting a player."""
from hashlib import sha256
import json
from pathlib import Path
import stat
from struct import unpack_from
from tempfile import TemporaryDirectory
from zipfile import ZipFile

import pivot_index

ROOT = Path(__file__).resolve().parents[1]
DIST = ROOT / "dist"
VERSION = json.loads((ROOT / "package.json").read_text(encoding="utf-8"))["version"]


def check(ok, message):
    if not ok:
        raise ValueError(message)


def checksums(text):
    result = {}
    for line in text.splitlines():
        digest, name = line.split("  ", 1)
        check(name not in result, f"Duplicate entry in checksum file: {name}")
        result[name] = digest
    return result


def layout(kind):
    """Exact allowlist. Excludes local lists, configuration, media and firmware."""
    manifest = json.loads((ROOT / "fonts/manifest.json").read_text(encoding="utf-8"))
    files = {".rockbox/fonts/" + f["font"]: f["sha256"] for f in manifest["outputs"]}

    def source(name, path):
        files[name] = sha256((ROOT / path).read_bytes()).hexdigest()

    def images(folder, names):
        for name in names.split():
            files[f".rockbox/{folder}/{name}.bmp"] = None

    for file in ("NOTICE.txt", "HanSans-OFL.txt", "Outfit-OFL.txt"):
        source("Pivot-Docs/" + file, "fonts/" + file)
    for file in ("LICENSES/CC-BY-SA-4.0.txt", "LICENSES/Source-Serif-4-OFL.txt", "NOTICE.md"):
        source("Pivot-Docs/" + file, file)
    for file in ("INSTALL.en.md", "INSTALL.zh.md"):
        source(file, "docs/" + file)
    files["Pivot-Docs/FILES.sha256"] = None

    if kind != "Fonts":
        source("Pivot-Docs/LICENSE", "LICENSE")
        source(".rockbox/wps/PivotGlass.sbs", "src/wps/PivotGlass.sbs")
        images("wps/PivotGlass", "battery coral leaf menu-bg menu-focus menu-row")
        for style in ("Leaf", "Coral"):
            for file in (f"themes/Pivot {style}.cfg", f"themes/Pivot {style} EN.cfg", f"wps/Pivot{style}.wps"):
                source(".rockbox/" + file, "src/" + file)
            images("wps/Pivot" + style, "battery coral cover-corners leaf no-cover "
                   "progress-end progress-track progress transport wps-bg")

    if kind == "Full":
        source("Pivot-Docs/LICENSES/GPL-2.0.txt", "LICENSES/GPL-2.0.txt")
        for file in ("INDEX.md", "INDEX.en.md"):
            source("Pivot-Docs/" + file, "docs/" + file)
        source("Pivot-Docs/pivot_index.py", "tools/pivot_index.py")
        source(".rockbox/rocks/apps/Pivot.lua", "src/rocks/apps/Pivot.lua")
        images("Pivot", "focus nocover")
        images("Pivot/v2", "books0 books1 books2 paper")
        for folder in ("Pivot/v2", "Pivot/v2/c"):
            images(folder, "about bar battery brightness dialogfocus display eq fader files "
                   "glance glanceplay glassfocus knob language library lit menu off on plugins "
                   "power prefs preview1 preview2 selector sleep sound theme1 theme2 time tools "
                   "usb volume watch win wps")
            for prefix in ("files", "home", "plugins", "quick", "tools"):
                images(folder, " ".join(prefix + str(i) for i in range(1, 5)))
    return files


def check_bitmap(name, data):
    magic, size, start, header, w, h, planes, depth, compression = unpack_from("<2sI4xIIiiHHI", data)
    stride = (w * 3 + 3) & ~3
    check((magic, start, header, planes, depth, compression) == (b"BM", 54, 40, 1, 24, 0)
          and 0 < w <= 240 and 0 < h <= 320 and size == len(data) == start + h * stride, name)
    if (w, h) != (240, 320):
        return 0
    # Leave one pixel for antialiasing along the R34 arc.
    for y in range(34):
        for x in range(34):
            if (33.5 - y) ** 2 + (33.5 - x) ** 2 > 35 ** 2:
                for row in (y, h - y - 1):
                    for col in (x, w - x - 1):
                        pos = start + row * stride + col * 3
                        check(data[pos:pos + 3] == bytes(3), f"Lit corner in {name}")
    return 1


def verify(kind, release):
    path = DIST / f"Pivot-M3K-{VERSION}-{kind}.zip"
    check(sha256(path.read_bytes()).hexdigest() == release[path.name], path.name)
    expected = layout(kind)
    hashes = {}
    screens = 0
    with ZipFile(path) as archive:
        names = archive.namelist()
        check(len(names) == len(set(names)) and set(names) == set(expected),
              f"{kind} duplicate or unexpected paths: {set(names) ^ set(expected)}")
        for info in archive.infolist():
            name = info.filename
            check(stat.S_ISREG(info.external_attr >> 16) and info.file_size < 16 * 1024 ** 2, name)
            data = archive.read(info)  # Also checks CRC.
            digest = sha256(data).hexdigest()
            check(expected[name] in (None, digest), f"Source mismatch: {name}")
            if name.startswith(".rockbox/"):
                hashes[name] = digest
            if name.endswith(".bmp"):
                screens += check_bitmap(name, data)
        check(hashes == checksums(archive.read("Pivot-Docs/FILES.sha256").decode()), kind)
    print(f"{kind}: {len(hashes)} device files, {screens} full-screen bitmaps verified")
    return hashes


def check_index():
    with TemporaryDirectory() as tmp:
        src, dest = Path(tmp) / "MUSIC", Path(tmp) / "lists"
        album = src / "Artist" / "Vol 1"
        album.mkdir(parents=True)
        for name in ("10 Demo.flac", "2 试听.mp3", ".hidden.wav", "cover.jpg"):
            (album / name).touch()
        check(pivot_index.build(src, dest) == (2, 1, 1), "Index counts")
        paths = ["/MUSIC/Artist/Vol 1/" + f for f in ("2 试听.mp3", "10 Demo.flac")]
        for group in ("all", "a1", "r1"):
            lines = (dest / (group + ".m3u8")).read_text(encoding="utf-8").splitlines()
            check(lines == paths, group)
        for unsafe in (dest, src / "lists"):
            try:
                pivot_index.build(src, unsafe)
            except ValueError:
                continue
            raise ValueError("Indexer accepted an existing or in-library destination")
    print("Synthetic index passed")


if __name__ == "__main__":
    sums = checksums((DIST / "SHA256SUMS.txt").read_text(encoding="utf-8"))
    full, theme, fonts = (verify(k, sums) for k in ("Full", "Theme", "Fonts"))
    check(fonts.items() < theme.items() < full.items(), "Packages disagree on shared files")
    check_index()
