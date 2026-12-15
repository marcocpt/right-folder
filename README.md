<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Right Folder 图标">
</p>

<h1 align="center">Right Folder</h1>

<p align="center">
  <b>让打开与保存对话框，停在你想要的那个文件夹。</b><br>
  一个免费、开源的状态栏小工具：在每个打开／保存对话框旁边，列出 Finder 里正开着的文件夹、最近去过的和收藏的。点一下，或按 ⌃⌥J，对话框就跳过去。可以看作 Default Folder X 核心功能的免费替代。
</p>

<p align="center">
  <a href="https://github.com/stanczykwyatt/right-folder/releases/latest/download/Right-Folder.zip"><b>下载 Mac 版</b></a>
  &nbsp;·&nbsp;
  <a href="https://stanczykwyatt.github.io/right-folder/">官网</a>
  &nbsp;·&nbsp;
  <a href="https://github.com/users/stanczykwyatt/projects/1">路线图</a>
  &nbsp;·&nbsp;
  <a href="https://github.com/stanczykwyatt/right-folder/discussions">讨论区</a>
</p>

<p align="center">
  <a href="https://github.com/stanczykwyatt/right-folder/actions/workflows/ci.yml"><img src="https://github.com/stanczykwyatt/right-folder/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/stanczykwyatt/right-folder/releases/latest"><img src="https://img.shields.io/github/v/release/stanczykwyatt/right-folder" alt="最新版本"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-111" alt="需要 macOS 14 或更高">
  <img src="https://img.shields.io/badge/network%20access-none-2ea44f" alt="不联网">
  <img src="https://img.shields.io/badge/entitlements-0-2ea44f" alt="无 entitlement">
  <img src="https://img.shields.io/badge/dependencies-0-2ea44f" alt="无依赖">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/stanczykwyatt/right-folder" alt="MIT 许可"></a>
</p>

<p align="center">
  <img src="docs/demo.gif" width="720" alt="演示：在写作软件 Inkpad 里按 ⌘S，弹出保存面板，默认在“文稿”。Right Folder 的面板出现在旁边，列出 Finder 里打开的 Drafts 和 Downloads、收藏的 Lab Notes 和 Reading、以及最近的 Figures。按 ⌃⌥J 面板跳到 Drafts，点 Lab Notes 则跳过去，最后把笔记保存在 Lab Notes。">
</p>

---

文件夹明明就开在 Finder 里，保存对话框却还停在“文稿”。于是你要么在侧边栏里翻，要么把文件夹拖进去，要么按 ⇧⌘G 手打路径。

Right Folder 就是来解决这件事的。只要有应用弹出打开或保存对话框，旁边就会出现一个小面板，列出 Finder 里开着的文件夹、你最近用过的、以及你收藏的。点一下，对话框就跳过去；或者按 ⌃⌥J，手不离键盘地一个个跳。

它不联网，不读你的文件、也不读你输入的内容，而且完全开源，你可以自己看它到底做了什么。

如果它帮你少点了几下，[给仓库点个星](https://github.com/stanczykwyatt/right-folder/stargazers) 能让更多人找到它。

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-dark.png">
  <img src="docs/screenshot-light.png" width="880" alt="写作软件的保存对话框，旁边是 Right Folder 的面板：Finder 里打开的 Drafts 和 Downloads、四个收藏（其中一个在外置硬盘、一个在 iCloud 云盘、一个在网络共享上）、以及两个最近的文件夹，每行都有 pin 按钮。">
</picture>

## 功能

- **Finder 里开着的文件夹**，最前面的窗口排在最前，出现在每个打开／保存对话框旁边。
- **收藏**：从面板、菜单或文件夹选择器里 pin。文件夹被改名或移动后，收藏会跟着走。
- **最近**：你跳转过的文件夹，以及对话框弹出时 Finder 里开着的那些。关掉这个功能，列表会一并清空。
- **frecency 搜索**：搜索框找的是你真正用过的文件夹，按“多常用 + 多近”排序，和 shell 里的 `z` 一样。它从 zoxide 已知的文件夹起步（首次从 `~/.right-folder-folders.txt` 一次性导入，这个文件可以用 `zoxide query --list | sed 's/^ *[0-9.]* //' > ~/.right-folder-folders.txt` 重新生成），之后自己继续学。不用手动 pin。
- **点一下**就把对话框送过去，效果和你手按 ⇧⌘G 一样。
- **⌃⌥J 逐个跳**，⌃⌥⇧J 往回跳。这个快捷键只在对话框打开时存在，平时不占键。
- **打几个字母就能找到文件夹**。面板一出现光标就在搜索框里，可以直接打。搜索范围是收藏、最近和用过的文件夹（`z` 式 frecency 排序），跳转前会把键盘还给对话框。Esc 收起面板并归还键盘，⌃⌥J 再叫回来。
- **打路径**：以 `/` 或 `~` 开头，搜索框就变成路径。边打边列出里面的文件夹，Tab 补全高亮项并进入下一层，⇧Tab 回上一层，Return 直接把对话框送过去——哪怕这个文件夹你从没 pin 过、也没去过。
- **⌃A…⌃L 固定在九个屏幕槽位上。** 面板一屏九行，像启动器：第一行永远配 ⌃A，第二行 ⌃S……滚动时行换内容、键不动；列表、搜索结果和路径结果都一样。滚轮和触控板按整行滚动，不会停在半行；↑/↓ 把高亮移出屏幕时列表只滚一行，高亮始终完整可见，Return 跳到高亮那行。按快捷键只跳转，不会滚动列表。
- **和 zoxide 同步**。每次跳转的文件夹也会写进 zoxide 的历史，终端里的 `z` 同样找得到你打开文件的地方。没装 zoxide 时面板提示一次，文件夹只记在它自己的历史里。
- **任何用标准打开／保存对话框的应用都能用**，无论是 sheet 还是独立窗口。
- **iCloud 云盘、外置硬盘、网络共享**，都按 Finder 的叫法显示。没插的硬盘、没连的服务器显示为“未连接”，而不是让对话框干等。
- **可以只在某个应用里关掉**（面板 ··· 菜单），也可以全局暂停（状态栏菜单）。
- **私密、离线**。免费，没有账号、订阅、埋点，也没有依赖。

## 安装

> **早期版本：** Right Folder 的对话框处理有 231 个离屏测试覆盖，但还没在真实环境里被大量使用。如果面板不出现、或者跳转没落地，请[开个 issue](https://github.com/stanczykwyatt/right-folder/issues)，写上应用名和你的 macOS 版本。

1. [下载 **Right-Folder.zip**](https://github.com/stanczykwyatt/right-folder/releases/latest/download/Right-Folder.zip) 并解压。
2. 把 **Right Folder** 拖进“应用程序”文件夹并打开。之后它会随登录启动，可以在菜单里关掉。
3. 点 **Allow Accessibility…**，在**系统设置 → 隐私与安全性 → 辅助功能**里打开 Right Folder。
4. 在任意应用里打开或保存点东西，面板就会出现在对话框旁边。

<img src="docs/screenshot-access.png" width="640" alt="Right Folder 的窗口在请求辅助功能权限，说明用途，并给出 Allow Accessibility 按钮。">

> **为什么要辅助功能？** 它靠这个权限察觉打开／保存对话框出现、读取每个 Finder 窗口显示的是哪个文件夹、以及在你选文件夹时向对话框按 ⇧⌘G。这三件事就是它用这个权限做的全部。它不读你输入的内容、不读窗口标题或正文、也不看文件夹里有什么。[SECURITY.md](SECURITY.md) 有完整说明。

> **关于安全警告：** 第一次打开时，macOS 可能提示“无法验证是否包含恶意软件”。这是因为应用还没做公证（Apple 对公证每年收 99 美元，本项目没有付）。代码完全开源，你可以逐行读，也可以自己编译。要打开它，去**系统设置 → 隐私与安全性**点**仍要打开**。

> **更新之后：** 新版本需要重新授权辅助功能。在**系统设置 → 隐私与安全性 → 辅助功能**里选中 Right Folder，点 **–**，然后打开 Right Folder 再点一次 **Allow Accessibility…**。macOS 把权限绑在每一个具体的构建上，这样别的程序没法冒用。

> **看不到图标？** 带刘海的 MacBook 会把放不下的状态栏图标藏起来。按住 ⌘ 把图标往右拖，或者退掉一个用不上的状态栏应用。

### 从源码构建

需要 macOS 14 或更高，以及 Swift 6（随 Xcode 16 或命令行工具提供）。

```bash
git clone https://github.com/stanczykwyatt/right-folder.git
cd right-folder
scripts/build-app.sh
open "build/Right Folder.app"
```

## 用法

| 想做的事 | 怎么做 |
|---|---|
| 把对话框送到某个文件夹 | 在面板里点它 |
| 逐个跳文件夹 | ⌃⌥J，⌃⌥⇧J 往回。面板被 Esc 或“只跳不选”收起后，按 ⌃⌥J 会把它叫回来：Esc 收起时顺带跳到下一个；“只跳不选”收起时只叫回面板、不跳转，再按才逐步跳 |
| 按名字找文件夹 | 打几个字母（比如 `lab`）——面板一出现光标就在搜索框里。↑/↓ 选，Return 跳，Esc 收起面板。 |
| 选屏幕上的文件夹之一 | ⌃A 到 ⌃L，固定在右侧九个槽位：第一行永远 ⌃A，第二行 ⌃S……滚动时行换、键不动；按下去只跳转，不会滚动列表 |
| 只跳过去、不完成选择 | ⌘↩ 或 ⌘⌃A…⌃L：对话框跳进目标文件夹就停住，不再补最后那一下回车；面板同时收起，键盘留给对话框。看好了直接按 ↩ 就是对话框自己的“存储／打开”；想再挑文件夹，按 ⌃⌥J 把面板叫回来（不会跳转） |
| 上下挑一行再跳 | ↑/↓ 移动高亮，走到屏幕边缘时列表按整行跟随，高亮始终完整可见；Return 跳到高亮那行 |
| 去某个路径 | 以 `/` 或 `~` 开头打（比如 `/Volumes` 或 `~/Doc`）。Tab 补全高亮项并进去，⇧Tab 回上一层，Return 跳过去。 |
| 收藏一个文件夹 | 点面板里它右边的 pin，或菜单 → Pin a Folder… |
| 收藏 Finder 里正开着的文件夹 | 菜单 → Pin “…” from Finder |
| 调整或删除收藏 | 菜单 → Open Right Folder… |
| 在某个应用里关掉 | 面板 → ··· → Turn Off in that app |
| 全局暂停 | 菜单 → Show Folders Beside Dialogs |
| 不再记最近 | 菜单 → Remember Recent Folders，会一并清空列表 |
| 取消开机启动 | 菜单 → 关掉 Open at Login |

面板最多列九个 Finder 里开着的文件夹、你的收藏、以及九个最近的文件夹，每个文件夹只出现一次；收藏即使正开在 Finder 里也仍然排在你的收藏里，旁边有个小窗口标记。一屏九行，更长的列表按整行滚动，右侧键位不跟着走。

## 隐私与安全

Right Folder 的设计目标是让它**没法**滥用看到的东西，而不只是承诺不做。

- **只要文件夹路径。** 它知道文件夹的名字：每个 Finder 窗口显示的、你收藏的、你最近用的、以及它学到的。它检查文件夹是否存在，但不看里面有什么——唯一例外是你在搜索框里打路径时，它会读你正在打的那个文件夹里的名字，用来列出和补全，并且一个都不保存。它唯一会读的文件是 `~/.right-folder-folders.txt`，一个你自己创建的可选列表，用来从 zoxide 播种搜索；首次运行时读一次，之后不再打开任何其他文件。
- **一次性导入 zoxide，由你决定。** 如果 `~/.right-folder-folders.txt` 存在，Right Folder 在首次启动时读一次，学到你已经在用的文件夹，然后标记为已导入。首次启动前删掉这个文件就能跳过，或者关掉“Remember Recent Folders”，就什么都不学、也不保留。文件里只有路径，一行一个，没有分数、没有时间、没有别的东西。
- **把文件夹交还给 zoxide（如果你用它）。** 跳转之后它会执行 `zoxide add <文件夹>`，这样 shell 里的 `z` 也知道你打开文件的地方。这是它唯一会启动的程序，而且只在你选完文件夹之后才跑。没装 zoxide 时它提示一次、只停留片刻，文件夹只留在自己的历史里。关掉“Remember Recent Folders”也会停掉这件事。
- **从不监听你的键盘。** 它没有键盘监听，也没有全局按键钩子，看不到其他应用的按键。⌃⌥J 只在对话框打开期间向 macOS 注册，macOS 也只告诉它“这个快捷键被按了”。唯一接收你按键的文本框是 Right Folder 自己的搜索框，且只在面板显示、光标在里面时；⌃A…⌃L 也是在这个窗口里读的。Esc 或任何一次跳转，都会把键盘还给对话框。
- **不读你的窗口内容。** 对于显示对话框的应用，它只读取前台是哪个窗口、以及那个窗口是不是打开／保存对话框（看 role 和 identifier），从不读标题或正文。它唯一读取的字段，是它自己刚填进去的 Go to Folder 输入框。
- **按键只送到该去的地方。** 选好文件夹后，它只把 ⇧⌘G、路径和 Return 发给显示对话框的那个应用，且先确认对话框还在最前面。第一个 Return 只发给它在该对话框里打开的那个 Go to Folder 输入框；等那个框收起、键盘回到对话框内部后，再按一次 Return 完成这次选择——在保存对话框里，这一下等同于点“存储”，在打开对话框里等同于点“打开”。如果它不能确认键盘已经回到对话框里，就不再按，宁可少按一下。
- **不联网。** 它从不连接任何东西。每次构建的源码和产物都会被 CI 检查这一点，以及上面所有条目。
- **没有 entitlement，也没有依赖。** 跑起来的每一行都在这个仓库里。

你可以自己检查它的权限：`codesign -d --entitlements - "/Applications/Right Folder.app"`，输出为空。完整说明见 [SECURITY.md](SECURITY.md)。

## 常见问题

**这是 Default Folder X 的免费替代吗？**
核心功能上是的：Finder 里开着的文件夹、最近、收藏，在每个打开／保存对话框里一键可达。Default Folder X 做得更多，比如预览、标签、文件信息。Right Folder 只做“跳过去”这件事，免费、开源。

**怎么让保存对话框直接打开我在 Finder 里开着的那个文件夹？**
Right Folder 在运行时，那个文件夹排在面板第一位。点它，或按 ⌃⌥J。

**打开／保存对话框能用键盘到文件夹吗？**
macOS 自带 ⇧⌘G，但要你自己打路径。Right Folder 替你做了：⌃⌥J 跳到列表第一个，再按就跳到下一个。

**所有应用都能用吗？**
只要是用 macOS 标准打开／保存对话框的应用都能用，sheet 或独立窗口都行，几乎所有应用都是这样。自带文件浏览器的应用（比如某些 Java 应用）认不出来。如果你常用的应用里对话框没有面板，[告诉我们](https://github.com/stanczykwyatt/right-folder/issues/new?template=bug.yml)。

**为什么需要辅助功能？**
为了知道打开／保存对话框出现了、读取每个 Finder 窗口显示哪个文件夹、以及替你按对话框里的 ⇧⌘G。它不用自动化、完全磁盘访问、输入监控或屏幕录制。

**会拖慢系统吗？**
不会。它只在前台应用有窗口打开或焦点变化时才看一眼，只有那种时候才细看。对话框打开期间，它每秒检查一次对话框有没有移动。忙着的应用会被放几秒再去问。

**Intel Mac 能用吗？**
能。下载版同时支持 Apple 芯片和 Intel，需要 macOS 14 Sonoma 或更高。

## 更多免费工具

**Mac 应用**

- **[Show Desktop](https://github.com/stanczykwyatt/show-desktop)：** 一键或 ⌃⇧D 隐藏所有窗口，再原样恢复。
- **[Copy 2FA](https://github.com/stanczykwyatt/copy-2fa)：** 一个快捷键从邮件、信息或内置验证器里复制两步验证码。
- **[Who Stole My Focus](https://github.com/stanczykwyatt/who-stole-my-focus)：** 找出总跳到你工作前面的那个应用。
- **[AI Footprint](https://github.com/stanczykwyatt/ai-footprint)：** 看看 AI 编程工具在你 Mac 上留了什么，每次更新改了什么。
- **[Memo Export](https://github.com/stanczykwyatt/memo-export)：** 把语音备忘录的转录导出成 Markdown，连同音频。
- **[Podcast Export](https://github.com/stanczykwyatt/podcast-export)：** 把 Apple 播客的节目导出成 OPML，连同收听历史。
- **[Reading List Export](https://github.com/stanczykwyatt/reading-list-export)：** 把 Safari 阅读列表导出成 Markdown、书签和 CSV。
- **[Unblock Eject](https://github.com/stanczykwyatt/unblock-eject)：** 看是谁拦着你的磁盘不让推出，并礼貌地请它让开。
- **[Next Departures](https://github.com/stanczykwyatt/next-departures)：** 你那一站的下一班公交和地铁，实时显示在状态栏。
- **[Tonecap](https://github.com/stanczykwyatt/tonecap)：** 不用录音就设计出你的键盘声，边打边听。
- **[SciLook](https://github.com/stanczykwyatt/scilook)：** Mac 上给 NWB、HDF5、MATLAB 和 NumPy 文件的快速预览。

**Windows**

- **[Who Stole My Focus for Windows](https://github.com/stanczykwyatt/who-stole-my-focus-windows)：** 焦点窃贼查找器的 Windows 托盘版（预览）。

**给编程 agent 用**

- **[mulligan](https://github.com/stanczykwyatt/mulligan)：** 给编程 agent 的撤销：每次提问和工具调用都打快照，支持 macOS 和 Linux。
- **[symbolhop](https://github.com/stanczykwyatt/symbolhop)：** 用你的语言服务器，给编程 agent 提供跳转定义和查找引用。

**神经科学数据**

- **[brainhound](https://github.com/stanczykwyatt/brainhound)：** 在编程 agent 或终端里搜索、读取公开的神经科学数据。
- **[dropslice](https://stanczykwyatt.github.io/dropslice/)：** 在浏览器里打开 NWB、HDF5、MATLAB、NumPy 和 Zarr 文件。

**网页**

- **[Openfume](https://stanczykwyatt.github.io/openfume/)：** 一个可以按香调和和弦搜索的开源香水数据库。

Next Departures 只拉取你选的交通数据，brainhound 只读公开的神经科学档案，dropslice 和 Openfume 是不会上传你文件的网页。其余都没有网络访问。

## 参与

欢迎贡献，尤其是“某个应用的对话框它没认出来／跳不过去”的报告。见 [CONTRIBUTING.md](CONTRIBUTING.md)，计划中的事情看[路线图](https://github.com/users/stanczykwyatt/projects/1)。想法可以发到[讨论区](https://github.com/stanczykwyatt/right-folder/discussions)。

## 许可

Right Folder 以 [MIT 许可](LICENSE) 发布，按“现状”提供，不附带任何担保。

Right Folder 是独立项目，与 Apple Inc. 或 St. Clair Software 没有隶属、背书或赞助关系。Default Folder X 是 St. Clair Software 的商标，此处提及仅为说明 Right Folder 是它的替代方案；两者不共享任何代码或设计。Apple、Mac、macOS、Finder 和 iCloud 是 Apple Inc. 在美国及其他国家注册的商标。其他产品名称归各自所有者。截图和演示中的应用、文件夹与文件都是虚构的。
