# Pivot · webOS Theme for Rockbox

**简体中文** · [English](README.en.md) · [1.2 更新与界面预览](https://github.com/kobonova/webos-theme-for-rockbox/releases/tag/v1.2.1) · [MITNC-1.0](LICENSE)

Pivot 为 **飞傲 FiiO M3K（240 × 320）** 带来两套受 webOS 启发的 Rockbox 主题，绿叶 Leaf 和珊瑚 Coral。可以保留 Rockbox 原生菜单，也可以打开 Pivot 中英双语主屏，从底栏进入音乐、书架、工具和设置。

1.2 把外框与内卡的圆角做成同心轮廓，向内收了状态栏和底部操作提示，重新绘制了播放进度条，也调整了阅读时保存书签的流程。界面使用 Outfit 和思源黑体 SC 点阵字库。

如需保留矩形屏幕和中文交互，请选 [Pivot 1.1](https://github.com/kobonova/webos-theme-for-rockbox/releases/tag/v1.1.0)。从 1.1 的 Full 升级，请备份书签与索引后合并安装 1.2 的 Full。

## 下载

播放器须已能启动 Rockbox。安装包不含固件、引导器、音乐或电子书。**以下三个包只需选一个。**

| v1.2.1 | 适合谁 |
| --- | --- |
| [Full 完整版](https://github.com/kobonova/webos-theme-for-rockbox/releases/download/v1.2.1/Pivot-M3K-1.2.1-Full.zip) | 想使用 Pivot 主屏、曲库、阅读器、时钟和秒表。含两套主题、七款字体和电脑端曲库索引工具，需要 Rockbox 的 Lua 插件 |
| [Theme 主题版](https://github.com/kobonova/webos-theme-for-rockbox/releases/download/v1.2.1/Pivot-M3K-1.2.1-Theme.zip) | 只想换原生菜单和播放页的外观。含两套主题和七款字体，无需 Lua |
| [Fonts 字体包](https://github.com/kobonova/webos-theme-for-rockbox/releases/download/v1.2.1/Pivot-M3K-1.2.1-Fonts.zip) | 只需要七个 Rockbox 点阵字体文件 |

可对照 [SHA-256 校验值](https://github.com/kobonova/webos-theme-for-rockbox/releases/download/v1.2.1/SHA256SUMS.txt) 检查下载。GitHub 的 Source code 压缩包供开发使用。

## 安装与使用

1. 备份存储卡上的 `.rockbox` 文件夹，记下原主题和字体。已有 Pivot 的用户请另存书签和曲库索引。
2. 在电脑上解压，把包内 `.rockbox` 的内容**按目录合并**到卡根目录的同名文件夹，切勿整夹替换。Mac 访达可按 **⌘⇧.** 显示隐藏文件。
3. 安全弹出后，进入 **设置 → 主题设置 → 浏览主题文件**，选择 **Pivot Leaf** 或 **Pivot Coral**。只装字体时请重启并在字体设置里选用。
4. **完整版还需进入「插件 → 应用程序 → Pivot」打开主屏。** 安装文件不会改写开机选项和热键。Pivot 内的主题页仅供预览，切换时请回到 Rockbox 选择主题，再打开 Pivot。

**整套切到英文**　选择 **Pivot Leaf EN** 或 **Pivot Coral EN** 会同时切换主题和 Rockbox 系统语言，原生入口会显示 **Plugins → Applications**。EN 预设调用系统自带的 `/.rockbox/langs/english.lng`。缺少文件时请手动在系统里选英文。无 EN 后缀的两个预设保留当前语言，切回它们不会自动恢复中文。

**语言**　在 Rockbox 中进入「设置 → 常规设置 → 语言」，选择简体中文或 English 后重新打开 Pivot。简体和繁体语言包都使用简体主题文案，其他语言显示英文。歌名和正文保留原文。

在 Pivot 内滑动选择，中央键确认，右上键返回。主屏左上键打开捷径，右上键看时钟。要退出，请进入 **设置 → 系统 → 系统主菜单**。

- **听歌**　把歌曲放进卡根目录的 `MUSIC/`，从「音乐 → 文件浏览」直接播放。按专辑或艺术家浏览需要[在电脑上生成索引](docs/INDEX.md)。
- **读书**　把 UTF-8 编码的 `.txt` 文件放进卡根目录的 `Books/`，滑动翻页，按中央键打开书签。
- **排查与卸载**　看不到主屏、中文缺字或想恢复原主题，请看[安装与卸载说明](docs/INSTALL.zh.md)。

本版已在 M3K 的 Rockbox 模拟器中测试，尚未用实体机验证。屏幕四角用黑色像素模拟圆角效果，LCD 背光仍然开启。系统弹窗、USB 画面和其他插件可能沿用各自的布局。

## 从源码构建

使用 Node.js 22.12 或更高版本、npm 和 Python 3.9 或更高版本。在仓库根目录运行以下命令，把第二行的路径换成下载的同版 Fonts 包路径。

```sh
npm ci --ignore-scripts --no-audit --no-fund
python3 -B fonts/build.py --extract ./Pivot-M3K-1.2.1-Fonts.zip
python3 -B tools/build.py
python3 -B tools/verify.py
```

生成的三个安装包和校验文件在 `dist/`。也可以按[字体构建说明](fonts/README.md)从原始字体生成字库，替代第二步。主题与 Lua 主屏在 [src](src/)，图标和壁纸在 [assets](assets/)，渲染和打包工具在 [tools](tools/)。

## 许可与来源

从 **v1.2.1** 起，Pivot 自有的主题配置、播放与菜单皮肤、布局和独立工具采用 [MIT + NO CLAUDE（MITNC-1.0）](LICENSE)。第 2 条排除了 Anthropic 等特定主体，因此该许可属于源码可用许可，不符合 [OSI 开源定义第 5 条](https://opensource.org/osd)。再分发时请保留许可全文。

Lua 主屏继续采用 [GPL-2.0-or-later](LICENSES/GPL-2.0.txt)，字体采用 [OFL 1.1](fonts/NOTICE.txt)。作者有权授权的原创美术和文档部分采用 [CC BY-SA 4.0](LICENSES/CC-BY-SA-4.0.txt)。v1.1.0 和 v1.2.0 已发布代码的 GPL 授权保持有效。

Pivot 是独立的非官方项目。部分重绘图标和珊瑚壁纸参考了历史 webOS 设计，原作和商标的第三方授权未经独立核实。复用前请阅读[素材来源与许可范围](NOTICE.md)。
