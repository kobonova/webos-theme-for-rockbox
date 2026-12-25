# Pivot · webOS Theme for Rockbox

[简体中文](README.md) · **English** · [What’s new in 1.2 and screenshots](https://github.com/kobonova/webos-theme-for-rockbox/releases/tag/v1.2.1) · [MITNC-1.0](LICENSE)

Pivot brings two webOS-inspired Rockbox themes, Leaf and Coral, to the **FiiO M3K (240 × 320)**. Keep the native Rockbox menus or open the optional Pivot launcher to reach music, books, tools and settings from the dock. The launcher, menu skin and playback controls follow the Rockbox language.

Version 1.2 pairs concentric rounded corners with more space around the status bar and controls. It also updates the playback progress bar and the bookmark dialog. The interface uses bitmap fonts built from Outfit and Source Han Sans SC.

For the rectangular layout and Chinese-only interface, see [Pivot 1.1](https://github.com/kobonova/webos-theme-for-rockbox/releases/tag/v1.1.0). To upgrade from Full 1.1, back up bookmarks and indexes and merge Full 1.2.

## Downloads

Your player must already run Rockbox. These packages contain no firmware, bootloader, music or books. **Choose one ZIP.**

| v1.2.1 | What you get |
| --- | --- |
| [Full](https://github.com/kobonova/webos-theme-for-rockbox/releases/download/v1.2.1/Pivot-M3K-1.2.1-Full.zip) | Both themes, seven fonts, the Pivot launcher, music browser, TXT reader, clock, stopwatch and a desktop indexing tool. Requires the Rockbox Lua plugin |
| [Theme](https://github.com/kobonova/webos-theme-for-rockbox/releases/download/v1.2.1/Pivot-M3K-1.2.1-Theme.zip) | Both native menu and playback skins with seven fonts. No Lua required |
| [Fonts](https://github.com/kobonova/webos-theme-for-rockbox/releases/download/v1.2.1/Pivot-M3K-1.2.1-Fonts.zip) | Seven Rockbox bitmap fonts only |

Check the download against the [SHA-256 checksums](https://github.com/kobonova/webos-theme-for-rockbox/releases/download/v1.2.1/SHA256SUMS.txt). GitHub’s Source code archives are for development.

## Installation and controls

1. Note your current theme and font. Back up the card’s `.rockbox` folder. If upgrading Pivot, save your bookmarks and library index separately.
2. Extract the ZIP on your computer. **Merge the contents** of its `.rockbox` folder into the existing folder at the root of the card. Never replace the whole folder. In macOS Finder, press **⌘⇧.** to reveal hidden files.
3. Eject safely. Go to **Settings → Theme Settings → Browse Theme Files** and choose **Pivot Leaf** or **Pivot Coral**. For Fonts alone, restart and select a font instead.
4. **For Full, open Plugins → Applications → Pivot to launch the home screen.** Installing the files leaves startup options and hotkeys unchanged. Pivot’s theme screen only previews the design. To switch themes, select one in Rockbox and reopen Pivot.

**English setup**  Choose **Pivot Leaf EN** or **Pivot Coral EN** to switch both the theme and Rockbox to English, including **Plugins → Applications**. These presets use the existing `/.rockbox/langs/english.lng`. If the file is missing, select English manually in Rockbox. The two presets without EN keep your current system language. Switching back to them does not reset your language.

**Language**  In Rockbox, open Settings → General Settings → Language. Select English or Simplified Chinese, then reopen Pivot. Chinese language packs use Simplified Chinese for Pivot labels. Other languages use English. Track names and book text stay in their original language.

In Pivot, slide to select, tap the center to confirm and use the upper right button to go back. On Home, the upper left opens shortcuts and the upper right shows the clock. Exit via **设置 → 系统 → 系统主菜单** (Settings → System → System menu).

- **Music** — Put tracks in `MUSIC/` at the card root and play them from 音乐 → 文件浏览 (Music → Files). For album and artist groups, [build a local index](docs/INDEX.en.md).
- **Books** — Put UTF-8 `.txt` files in `Books/` at the card root. Slide to turn pages and tap the center for bookmarks.
- **Help** — See the [installation and removal guide](docs/INSTALL.en.md) for missing launcher files, font problems and restoring your previous theme.

This release was tested in the M3K Rockbox simulator. Hardware testing is still pending. Black corner pixels simulate a rounded screen while the LCD backlight stays on. System dialogs, USB screens and other plugins may use their own layouts.

## Build from source

Use Node.js 22.12 or later, npm and Python 3.9 or later. Run these commands from the repository root, adjusting the path to the matching Fonts ZIP.

```sh
npm ci --ignore-scripts --no-audit --no-fund
python3 -B fonts/build.py --extract ./Pivot-M3K-1.2.1-Fonts.zip
python3 -B tools/build.py
python3 -B tools/verify.py
```

The three ZIP files and checksums appear in `dist/`. To build fonts from upstream sources, follow the [font guide](fonts/README.md#english) in place of the second command. Browse [src](src/) for skins and Lua, [assets](assets/) for icons and wallpapers, and [tools](tools/) for rendering and packaging.

## Licensing and provenance

Starting with **v1.2.1**, Pivot’s own theme settings, playback and menu skins, layout data and standalone tools use [MIT + NO CLAUDE (MITNC-1.0)](LICENSE). Section 2 excludes Anthropic and other specified parties. This source-available license falls outside [section 5 of the Open Source Definition](https://opensource.org/osd). Keep the full license when redistributing.

The Lua launcher retains [GPL-2.0-or-later](LICENSES/GPL-2.0.txt). Fonts retain [OFL 1.1](fonts/NOTICE.txt). The author’s original artwork and documentation contributions remain under [CC BY-SA 4.0](LICENSES/CC-BY-SA-4.0.txt) to the extent the author holds those rights. The GPL grants for code in v1.1.0 and v1.2.0 remain in effect.

Pivot is an independent, unofficial project. Some redrawn icons and the Coral wallpaper reference historical webOS designs. Separate clearance for third-party artwork and trademarks has not been verified. Read the [provenance and license notice](NOTICE.md) before reuse.
