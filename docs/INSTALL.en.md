# Install Pivot 1.1 on the FiiO M3K

For a **FiiO M3K running Rockbox at 240 × 320**. The stock player cannot load these files. This package contains no firmware or bootloader.

| Choose one ZIP | Contents |
| --- | --- |
| Full | Recommended. Both themes, seven fonts, the Pivot launcher and a local indexer |
| Theme | Both native menu and playback skins with fonts. No Lua required |
| Fonts | Pivot bitmap fonts only. Back up existing copies first |

1. Note your current theme and font. Back up the card's `.rockbox` folder. If upgrading Pivot, also save `.rockbox/Pivot/marks.txt` and `.rockbox/Pivot/lists`.
2. Extract the ZIP on your computer. Open its hidden `.rockbox` folder. In macOS Finder use **⌘⇧.** to reveal it. Merge the subfolders into the matching folders inside the card's existing `.rockbox` directory. If you see only a folder replacement option, cancel and copy files within each folder. Keep Pivot-Docs and the instructions on your computer.
3. Look for `/.rockbox/themes/Pivot Leaf.cfg` and `Pivot Coral.cfg` on the card. Eject safely. Select one under **Settings → Theme Settings → Browse Theme Files**. Menu labels vary by build. For Fonts alone, check `/.rockbox/fonts/`, restart and select the desired font.
4. For Full, open **Plugins → Applications → Pivot** after selecting a theme. This requires Rockbox's own `/.rockbox/rocks/viewers/lua.rock` and matching Lua modules. Startup, hotkeys, language and shortcuts stay as configured. Launch from Applications. Setting just the startup plugin can break navigation back from playback.

## Updating Pivot

Exit Pivot and back up bookmarks and the local library index. Merge the new Full package into the existing installation for a complete update. Theme alone updates native skins and fonts, leaving the Lua launcher unchanged. Eject safely, reselect a theme in Rockbox and reopen Pivot.

## Controls

- Slide or use left and right to select. Tap the center to confirm and the upper right to go back. On Home, the upper left opens shortcuts and the upper right previews the clock. To exit, scroll to **设置 → 系统 → 系统主菜单** (Settings → System → System menu).
- The theme screen in Pivot is a preview. Apply Leaf or Coral in Rockbox and reopen Pivot. Brightness and EQ previews are temporary. The launcher labels are in Simplified Chinese.
- Place your music in `MUSIC` at the root of the card. Use **音乐 → 文件浏览** (Music → Files). Album and artist groups are optional. See Pivot-Docs/INDEX.en.md. Rockbox handles playback and cover art. A record graphic appears if the cover is missing.
- Put UTF-8 `.txt` files in `Books` at the root. Slide to turn pages. Tap the center to save a bookmark.
- Missing Home? Check for the Full ZIP, `/.rockbox/rocks/apps/Pivot.lua` and `/.rockbox/Pivot/v2/`. Avoid double nesting. If Chinese glyphs are missing, check all seven fonts and reload the theme. The Rockbox language is a separate setting.
- To uninstall, switch back to your original theme and font. Use Pivot-Docs/FILES.sha256 to identify added paths. Restore any previously existing files from backup. Keep your music, books and bookmarks. Never remove the whole .rockbox folder.

Tested in the M3K simulator. This release has not been verified on hardware. Native dialogs, USB screens and other plugins can use different layouts.
