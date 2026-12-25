#!/usr/bin/env python3
# SPDX-License-Identifier: LicenseRef-MITNC-1.0
# Copyright 2026 kobonova
"""Build the three Pivot archives, using only allowlisted files."""
from pathlib import Path
from hashlib import sha256
import json
import os
import re
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
from progress import progress_images

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "dist"
VERSION = json.loads((ROOT / "package.json").read_text(encoding="utf-8"))["version"]
NAME = "Pivot-M3K-" + VERSION


def check(ok, why):
    if not ok:
        raise ValueError(why)


def digest(data):
    return sha256(data).hexdigest()


def checksum(files):
    return "".join(f"{digest(files[k])}  {k}\n" for k in sorted(files)).encode()


def package(label, payload):
    # No media, local index, bookmarks, configuration overrides or firmware.
    allowed = (r"\.rockbox/(?:themes/Pivot (?:Leaf|Coral)(?: EN)?\.cfg|fonts/\d+-Pivot-[\w-]+\.fnt|"
               r"rocks/apps/Pivot\.lua|wps/Pivot(?:Leaf\.wps|Coral\.wps|Glass\.sbs)|"
               r"wps/Pivot(?:Glass|Leaf|Coral)/[\w-]+\.bmp|Pivot/(?:v2/(?:c/)?)?[\w-]+\.bmp)")
    for name, data in payload.items():
        check(re.fullmatch(allowed, name), name)
        if name.endswith((".wps", ".sbs")):
            for file in re.findall(r"[\w-]+\.bmp", data.decode()):
                check(name.rsplit(".", 1)[0] + "/" + file in payload, file)
            for font in re.findall(r"[\w-]+\.fnt", data.decode()):
                check(".rockbox/fonts/" + font in payload, font)
        if name.endswith(".cfg"):
            for path in re.findall(r": /(.+)", data.decode()):
                check(path in payload or path == ".rockbox/langs/english.lng", path)
    files = dict(payload)
    files["Pivot-Docs/FILES.sha256"] = checksum(payload)
    for n in ("NOTICE.txt", "HanSans-OFL.txt", "Outfit-OFL.txt"):
        files["Pivot-Docs/" + n] = (ROOT / "fonts" / n).read_bytes()
    for n in ("LICENSES/CC-BY-SA-4.0.txt", "LICENSES/Source-Serif-4-OFL.txt", "NOTICE.md"):
        files["Pivot-Docs/" + n] = (ROOT / n).read_bytes()
    if label != "Fonts":
        files["Pivot-Docs/LICENSE"] = (ROOT / "LICENSE").read_bytes()
    if label == "Full":
        files["Pivot-Docs/LICENSES/GPL-2.0.txt"] = (ROOT / "LICENSES/GPL-2.0.txt").read_bytes()
    for lang in ("zh", "en"):
        files["INSTALL." + lang + ".md"] = (ROOT / "docs" / ("INSTALL." + lang + ".md")).read_bytes()
    if label == "Full":
        files["Pivot-Docs/pivot_index.py"] = (ROOT / "tools/pivot_index.py").read_bytes()
        for doc in ("INDEX.md", "INDEX.en.md"):
            files["Pivot-Docs/" + doc] = (ROOT / "docs" / doc).read_bytes()
    filename = OUT / f"{NAME}-{label}.zip"
    with ZipFile(filename, "w") as z:
        for k, data in sorted(files.items()):
            zi = ZipInfo(k, (2026, 1, 1, 0, 0, 0))
            zi.create_system = 3
            zi.external_attr = 0o100644 << 16
            z.writestr(zi, data, compress_type=ZIP_DEFLATED, compresslevel=7)
    with ZipFile(filename) as z:
        check(not z.testzip() and set(z.namelist()) == set(files), filename)
        for n, data in files.items():
            check(z.read(n) == data, n)
    print(label, len(payload), "device files,", filename.stat().st_size, "bytes")
    return filename


def build():
    os.chdir(ROOT)
    OUT.mkdir(exist_ok=True)
    subprocess.run([sys.executable, "-B", "fonts/build.py", "--verify"], check=True)
    # Render in a fresh directory, so stale BMPs cannot leak into the packages.
    with TemporaryDirectory(prefix="pivot-") as tmp:
        stage = Path(tmp) / "build/.rockbox"
        subprocess.run(["node", str(ROOT / "tools/render.cjs")], cwd=tmp, check=True)
        device = {".rockbox/" + f.relative_to(stage).as_posix(): f.read_bytes()
                  for f in stage.rglob("*.bmp")}
    for style in ("Leaf", "Coral"):
        for n, b in progress_images().items():
            device[".rockbox/wps/Pivot" + style + "/" + n] = bytes(b)
    for n in ("themes/Pivot Leaf.cfg", "themes/Pivot Coral.cfg",
              "themes/Pivot Leaf EN.cfg", "themes/Pivot Coral EN.cfg", "wps/PivotLeaf.wps",
              "wps/PivotCoral.wps", "wps/PivotGlass.sbs", "rocks/apps/Pivot.lua"):
        device[".rockbox/" + n] = (ROOT / "src" / n).read_bytes()
    fonts = {".rockbox/fonts/" + f.name: f.read_bytes() for f in (ROOT/"fonts/bin").glob("*.fnt")}
    check(len(fonts) == 7, "font count")
    device.update(fonts)
    lite = {k: v for k, v in device.items() if k.startswith((".rockbox/themes/", ".rockbox/wps/", ".rockbox/fonts/"))}
    releases = [package("Full", device), package("Theme", lite), package("Fonts", fonts)]
    (OUT / "SHA256SUMS.txt").write_bytes(checksum({p.name:p.read_bytes() for p in releases}))


if __name__ == "__main__":
    build()
