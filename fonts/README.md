# Pivot 字体 · Pivot bitmap fonts

[简体中文](#中文) · [English](#english)

## 中文

播放器直接使用安装包内的七个 `.fnt` 文件。只有从源码打包或调整字体时才需要以下步骤。命令从仓库根目录运行。

### 从发布包准备字库

从本项目的 GitHub Releases 下载同版 Fonts 或 Full ZIP，把下面的 `Pivot-Fonts.zip` 换成下载路径。Python 3.9 及以上即可，无需 Pillow。

```sh
python3 -B fonts/build.py --extract Pivot-Fonts.zip
python3 -B fonts/build.py --verify
```

脚本只读取指定的七个字体，先在临时目录校验，再写入 `fonts/bin/`。遇到已有的不同内容会停止。可用 `--output 目录` 指定其他输出位置。

### 从原始字体重建

[manifest.json](manifest.json) 记录原始文件的下载地址、版本、SHA-256，以及七个成品的摘要和字宽测试数据。[下方命令](#build-commands) 演示如何在独立工作目录下载所需文件、编译工具、生成字体。需要 C 编译器、pkg-config、FreeType 开发文件和 Python 虚拟环境。只有转换工具依赖系统 FreeType。

已验证的环境为 Python 3.12.16、Pillow 13.0.0（内置 FreeType 2.14.3），以及链接 FreeType 2.15.0 的 [Rockbox v4.0-final convttf](https://github.com/Rockbox/rockbox/blob/v4.0-final/tools/convttf.c)。其他栅格化环境可能影响像素，Pillow 11.3.0 与 FreeType 2.13.3 的组合实测会出现哈希差异。使用其他环境时可直接提取发布包里的字库。

五款中英文字库以 [Outfit 1.100](https://github.com/googlefonts/Outfit-Fonts/tree/902773808eb372f70fb34e8946dd1ffe604efc79) 呈现拉丁字符，以 [思源黑体 SC 2.005](https://github.com/adobe-fonts/source-han-sans/releases/tag/2.005R) 补充中文等字符。两款大字号仅为时钟、秒表和音量等场景保留数字、符号和少量字母。全部采用等宽数字。覆盖范围限于部分基本多文种平面字符，缺字显示问号。

发布这些字库时请保留 [NOTICE.txt](NOTICE.txt)、[Outfit-OFL.txt](Outfit-OFL.txt) 和 [HanSans-OFL.txt](HanSans-OFL.txt)。字体为 OFL-1.1，本项目的构建脚本 `fonts/build.py` 采用 [MITNC-1.0](../LICENSE)。外部工具 `convttf` 保留上游许可。

## English

Players use the seven `.fnt` files from a release. These steps are for building the package or working on the fonts. Run the commands from the repository root.

### Use the release fonts

Download a matching Fonts or Full ZIP from this project's GitHub Releases. Replace `Pivot-Fonts.zip` with the local archive path. Python 3.9+ is sufficient for this step.

```sh
python3 -B fonts/build.py --extract Pivot-Fonts.zip
python3 -B fonts/build.py --verify
```

The script extracts only the seven named fonts into a temporary directory. It checks the digests and RB12 metrics before copying to `fonts/bin/`. It refuses to replace differing files. Use `--output DIRECTORY` to select another destination.

### Rebuild from upstream sources

[manifest.json](manifest.json) records the input URLs, versions and SHA-256 digests, together with the output hashes and sample widths. The following example needs a C compiler, pkg-config, FreeType development files and Python with venv support.

The reference build used Python 3.12.16, Pillow 13.0.0 with bundled FreeType 2.14.3, and [Rockbox v4.0-final convttf](https://github.com/Rockbox/rockbox/blob/v4.0-final/tools/convttf.c) linked against FreeType 2.15.0. Other rasterizers may give different pixels. Pillow 11.3.0 with FreeType 2.13.3 produced different hashes in testing. Use the release fonts if matching the reference environment is impractical.

Five multilingual fonts use [Outfit 1.100](https://github.com/googlefonts/Outfit-Fonts/tree/902773808eb372f70fb34e8946dd1ffe604efc79) for Latin text and [Source Han Sans SC 2.005](https://github.com/adobe-fonts/source-han-sans/releases/tag/2.005R) for Chinese and other supported characters. The two larger fonts contain only the characters needed for the clock, stopwatch and audio controls. All seven use tabular figures. Coverage is limited to a subset of the Basic Multilingual Plane. Missing characters fall back to a question mark.

Keep [NOTICE.txt](NOTICE.txt), [Outfit-OFL.txt](Outfit-OFL.txt) and [HanSans-OFL.txt](HanSans-OFL.txt) with the fonts. The fonts are OFL-1.1 and Pivot’s `fonts/build.py` uses [MITNC-1.0](../LICENSE). The external `convttf` utility retains its upstream license.

### Build commands

```sh
set -e
work=$(mktemp -d)
python3 -m venv "$work/venv"
py="$work/venv/bin/python"
"$py" -m pip install 'Pillow==13.0.0'
"$py" - "$work" <<'PY'
import hashlib, json, pathlib, sys, urllib.request
folder = pathlib.Path(sys.argv[1])
sources = json.loads(pathlib.Path("fonts/manifest.json").read_text(encoding="utf-8"))["inputs"]
sources.append({
    "file": "convttf.c",
    "url": "https://raw.githubusercontent.com/Rockbox/rockbox/v4.0-final/tools/convttf.c",
    "sha256": "47d158fe4efa7303ec7a7c8a0e282180e71b232851516616c3094660d5547152",
})
for item in sources:
    with urllib.request.urlopen(item["url"], timeout=60) as response:
        data = response.read()
    if hashlib.sha256(data).hexdigest() != item["sha256"]:
        raise SystemExit("Unexpected hash for " + item["file"])
    (folder / item["file"]).write_bytes(data)
PY
cc -std=c99 -O2 "$work/convttf.c" -o "$work/convttf" $(pkg-config --cflags --libs freetype2) -lm
"$py" -B fonts/build.py --inputs "$work" --convttf "$work/convttf"
"$py" -B fonts/build.py --verify
```
