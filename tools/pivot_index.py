#!/usr/bin/env python3
# SPDX-License-Identifier: LicenseRef-MITNC-1.0
# Copyright 2026 kobonova
"""Build optional local folder indexes for Pivot on the FiiO M3K.

Python 3.9+, standard library only. Never opens an audio file. The input must
be a local mirror of /MUSIC, the output a NEW local directory (default lists).
Copy the resulting files into /.rockbox/Pivot/lists/ yourself.
The generated files contain your library names. Keep them private.
"""
import argparse
import os
from collections import defaultdict
from pathlib import Path
import re
import stat
import tempfile
import unicodedata

EXT = {".mp3", ".wav", ".ogg", ".flac", ".m4a", ".aac", ".ape", ".wma", ".opus"}
IGNORED = {"system volume information", "$recycle.bin", "__macosx"}
INVALID = re.compile(r'[\x00-\x1f\x7f<>:"/\\|?*]')
RESERVED = re.compile(r"^(?:con|prn|aux|nul|com[1-9]|lpt[1-9])(?:\.|$)", re.I)


def local_path(arg):
    """Reject common device locations and Rockbox trees before writing."""
    def check_location(candidate):
        parts = [p.casefold() for p in candidate.parts]
        if os.name == "nt":
            external = candidate.drive.casefold() != os.environ.get("SystemDrive", "C:").casefold()
        else:
            external = parts[1:2] in (["volumes"], ["media"], ["mnt"]) or parts[1:3] == ["run", "media"]
        if external or ".rockbox" in parts:
            raise ValueError("请使用电脑本地文件夹，勿直接读写播放器或外接卷")
    path = Path(arg).expanduser().absolute()
    check_location(path)
    if path.is_symlink():
        raise ValueError("请指定实际目录，请勿使用符号链接")
    path = path.resolve()
    check_location(path)
    if any((p / ".rockbox").is_dir() for p in path.parents):
        raise ValueError("请使用电脑本地文件夹，勿直接读写播放器或外接卷")
    return path


def folded(s):
    return unicodedata.normalize("NFC", s).casefold()


def natural(s):
    return tuple(int(v) if i % 2 else v for i, v in enumerate(re.split(r"([0-9]+)", folded(s))))


def scan(source):
    """Yield artist, album, title and Rockbox path, without reading file contents."""
    def descend(folder):
        seen = set()
        for item in sorted(folder.iterdir(), key=lambda p: (natural(p.name), p.name)):
            key = folded(item.name)
            if key.startswith(".") or key in IGNORED:
                continue
            info = item.lstat()
            if stat.S_ISLNK(info.st_mode) or getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
                continue
            directory = stat.S_ISDIR(info.st_mode)
            if directory and (os.path.ismount(item) or (item / ".rockbox").is_dir()):
                continue
            if not directory and (not stat.S_ISREG(info.st_mode) or item.suffix.lower() not in EXT):
                continue
            rel = item.relative_to(source)
            if key in seen:
                raise ValueError(f"卡上可能重名，请先改名再生成：{rel}")
            seen.add(key)
            if INVALID.search(item.name) or RESERVED.match(item.name) or item.name.endswith((" ", ".")):
                raise ValueError(f"文件名不适用于存储卡，请先改名：{rel!s}")
            if directory:
                yield from descend(item)
                continue
            path = "/MUSIC/" + rel.as_posix()
            if len(path.encode("utf-8")) >= 250:
                raise ValueError(f"卡上路径过长，请缩短至 249 个 UTF-8 字节以内：{rel}")
            dirs = rel.parts[:-1]
            artist = dirs[0] if len(dirs) >= 2 else "未知艺术家"
            album = dirs[1] if len(dirs) >= 2 else (dirs[0] if dirs else "未知专辑")
            yield artist, album, item.stem, path

    yield from descend(source)


def build(source, dest):
    source, dest = local_path(source), local_path(dest)
    if not source.is_dir() or source == source.parent or (source / ".rockbox").exists():
        raise ValueError("请选择电脑本地的 MUSIC 文件夹副本")
    if dest == source or source in dest.parents:
        raise ValueError("请将输出目录设在音乐文件夹之外")
    if not dest.parent.is_dir() or os.path.lexists(dest):
        raise ValueError("请指定尚不存在的输出目录，且上级目录已存在")

    songs = list(scan(source))
    albums = defaultdict(list)
    artists = defaultdict(list)
    for song in songs:
        artist, album = song[:2]
        albums[artist, album].append(song)
        artists[artist].append(song)

    # Build the entire index in a sibling directory before publishing it.
    with tempfile.TemporaryDirectory(dir=dest.parent, prefix=".pivot-") as tmp:
        work = Path(tmp)

        def lines(name, rows):
            with (work / name).open("x", encoding="utf-8", newline="\n") as f:
                for row in rows:
                    f.write(row + "\n")

        def playlist(stem, group):
            lines(stem + ".txt", (s[2] for s in group))
            lines(stem + ".m3u8", (s[3] for s in group))

        playlist("all", songs)
        rows = []
        for i, ((artist, album), group) in enumerate(albums.items(), 1):
            playlist("a" + str(i), group)
            rows.append(f"{album}\t{artist}\t{len(group)}\t0")
        lines("a.tsv", rows)
        rows = []
        for i, (artist, group) in enumerate(artists.items(), 1):
            playlist("r" + str(i), group)
            titles = {s[1] for s in group}
            subtitle = group[0][1] if len(titles) == 1 else f"{len(titles)} 张专辑"
            rows.append(f"{artist}\t{subtitle}\t{len(group)}\t0")
        lines("r.tsv", rows)
        if os.path.lexists(dest):
            raise ValueError("输出目录已存在，未覆盖")
        work.rename(dest)
    return len(songs), len(albums), len(artists)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="为 Pivot 生成本地曲库索引。仅读取文件名，请勿指定播放器。")
    parser.add_argument("music", type=Path, help="本地 MUSIC 副本，按 艺术家/专辑/曲目 排列")
    parser.add_argument("output", type=Path, nargs="?", default=Path("lists"),
                        help="尚不存在的本地输出目录，默认 ./lists")
    args = parser.parse_args()
    try:
        tracks, albums, artists = build(args.music, args.output)
    except (OSError, ValueError, RuntimeError) as exc:
        parser.exit(1, f"未生成索引。{exc}\n")
    print(f"已生成 {tracks} 首曲目、{albums} 张专辑、{artists} 位艺术家的索引。")
    print(f"本地输出目录 {args.output.resolve()}")
    print("仅将目录内的文件复制到 /.rockbox/Pivot/lists/ ，请勿公开个人曲库索引。")
