# 完成回执 — fft-panel-visible-row-keys

> **已被取代**：2026-12-15 用户复核后改为固定九槽位（键位不随行滚、整行滚动、↑↓ 贴边跟随）。本回执里的可见行测量方案已从代码移除，最新回执见 `docs/receipts/2026-12-15-fft-panel-slot-keys.md`。

- **状态**: superseded（速通 + 补齐完成；已提交当前 feature 分支，未合并 develop）
- **完成时间**: 2026-12-15
- **工作流**: feature-fast-track (fft)
- **分支**: `feature/panel-quick-keys-paths`（worktree `~/work/Folder/right-folder-quick-keys`，上一任务的直接后续）

## 需求

1. 普通列表也有高亮行：回车或按快捷键时直接作用在高亮行上，并自动完成文件夹选择。
2. 列表滚动时，⌃A–⌃L 不对应“整个列表的前九个”，而对应**当前可见的单元格位置**；按下快捷键不滚动列表。

Intake 一次对齐后的两项决定：↑/↓ 移动高亮 + Return 跳转（与搜索结果的交互一致）；跳转进入文件夹后，再向对话框按一次 Return 完成选择（用户已知晓保存对话框里这一下等同“存储”）。

## 改了什么

| 文件 | 内容 |
|---|---|
| `Sources/FolderCore/QuickKeys.swift` | 新增 `QuickKeys.onScreen(_:frames:viewport:)`：按行的滚动坐标挑出可见行，键位只发给它们。 |
| `Sources/FolderCore/GoTo.swift` | 新增 `closeTimeout`（0.6s）：等 Go to Folder 收起的时间上限。 |
| `Sources/FolderCore/Jumper.swift` | 新增 `completesSelection`（默认开）：第一下 Return 成功后，等焦点离开 Go to Folder、对话框仍在最前、焦点仍在对话框内部，再按一次 Return；等不到就不按。 |
| `Sources/RightFolder/FolderModel.swift` | 新增 `listSelection` / `listReveal` / `visibleListPaths`；`quickPaths` 改为可见行；`selectedListPath`（默认第一可见行）；`moveSelection` / `moveListSelection`（↑↓ 走 `list.cycle`）；Return 在普通列表跳高亮行；`jump(to:)` 把高亮落到目标行；新对话框/关闭/ESC 重置。 |
| `Sources/RightFolder/JumpPanel.swift` | 列表行用 `GeometryReader` 上报滚动坐标里的矩形；`ListViewportKey` 方案改为“一屏封顶高度”，避免离屏/真机上取不到高度；行上渲染高亮；`listReveal` 变化时 `ScrollViewReader` 跟随滚动；快捷键不碰 `listReveal`，因此不滚动列表。 |
| `Tests/FolderCoreTests/QuickKeysTests.swift` | 可见行挑选的纯逻辑 3 例（滚动换键、行外无键、未见过的行不算）。 |
| `Tests/FolderCoreTests/JumperTests.swift` | FakeDialog 模拟“Go to Folder 收起、焦点回到列表”；新增 5 例（默认两下 Return、字段未收起一下、对话框消失一下、键盘在对话框外一下、可关闭）。 |
| `Tests/RightFolderTests/PathModeTests.swift` | 可见行键位、↑↓ 高亮、Return 跳高亮/第一可见行、快捷键先高亮且不滚动、新对话框重置，共 7 例。 |
| `Tests/RightFolderTests/SearchViewTests.swift` | 面板上报可见行（离屏布局链路的冒烟）与列表高亮渲染差异，共 2 例。 |
| `README.md` / `SECURITY.md` / `CHANGELOG.md` / `docs/usage-guide.html` / `docs/index.html` | 如实更新：键位跟可见行走、↑↓ + Return、第二个 Return 的语义与边界。 |

## 证据

- **`swift test`**：248 例，0 失败（基线 231，新增 17）。
- **红绿对照（三处都做了）**：
  - 关掉第二下 Return → `JumperTests` 5 例失败；恢复 → 全绿。
  - 把 `quickPaths` 改回 `list.cycle` → 可见行键位 3 条断言失败；恢复 → 全绿。
  - 行高亮传 `selected: false` → `testTheListHighlightsTheChosenRow` 失败；恢复 → 全绿。
- **真实应用**（`WorkBuddy Switch Local Development` 签名，`build/Right Folder.app`，杀掉旧实例后启动）：
  - TextEdit 保存对话框 → 面板出现，AX 树列出 7 行与 ⌃A…⌃J 键位；
  - **↓ ×2 + Return**：高亮从第一行（work）移到第三行（Folder，`~/work/Folder`），对话框跳过去，文件 `未命名2.rtf` 落在 `~/work/Folder`，对话框关闭——证明“Return 跳高亮行”+“第二下 Return 完成选择”；
  - **⌃S**：第二可见行是 `Folder`（`~/work/Folder`），文件 `未命名3.rtf` 落在该文件夹——证明快捷键对应当前可见行而不是旧的前九个顺序；
  - 测试产生的文件已删除，TextEdit 测试窗口已关闭。
- **限制**：这台机器开着向日葵隐私屏，`screencapture` 只能拿到黑屏，高亮“长什么样”没有截图证据；改用 AX 树 + 文件落点做功能证据，高亮渲染由离屏渲染测试覆盖。真机滚动后的键位重排未实测（用户当前列表 7 行，一屏放得下），由可见窗口纯逻辑单测 + 面板上报测试覆盖。另外，真机第二轮把保存对话框换成 sheet 时系统的合成按键链路失效（AX 与 Apple Events 仍可用），sheet 下“面板是否抢到键盘”这一条没有复核；该逻辑本次未改动，由既有 `PanelKeyboardTests` 与文本字段焦点路径覆盖。

- **CI 源码检查**：本地复刻 `ci.yml` 的 NETWORK / INPUT / FILES 三组正则、跨行拼接检查、依赖检查、二进制 entitlement 与 hardened runtime，全部通过。
- **swiftlint**：改动文件跑过 `swiftlint lint`；新增代码无 error。余下 4 条 error 是改动前已有的（`Jumper` 的 `a`/`b` 元组命名、`FolderModel` 的超长 init 行、`JumpPanel` 的 201 字符网络行）。

## 安全边界的变化（合并前请看）

`SECURITY.md` 原先承诺“Return 只发给 Go to Folder，绝不会替你点到保存”。本需求明确要求到达文件夹后完成选择，因此现在会**追加**第二下 Return：只在第一下成功、Go to Folder 已收起、对话框仍在最前、拿到键盘的元素仍在对话框内部时才按；在保存对话框里这一下等同点“存储/打开”。README、SECURITY、usage-guide 都已按实际行为更新。若希望保持旧承诺，可把 `Jumper.jump(..., completesSelection:)` 传 `false`。

## 授权与交付

- 已提交：`d9b76dc feat(panel): 高亮跟随列表可见行，跳转后完成选择`（`feature/panel-quick-keys-paths` 分支；用户长期规则：改动完成后提交，提交信息中文）。
- 交付后重新打包并重启了运行实例（`build/Right Folder.app`，固定证书签名），与提交代码一致。
- 未执行：合并 develop、推送、删除分支（需要用户明确指示）。

## 复核与补测（同日续）

按要求审阅 `develop...HEAD` 三个提交，并补做两项真机验证；其中第二项暴露了一个真实缺陷，已修。

### 代码审阅结论

- `Jumper.choose(with:after:)`：只在第一下 Return 成功后进入；每 50ms 确认对话框仍在最前、焦点已离开 Go to Folder、且焦点仍在对话框内部才按第二下；0.6s 等不到就少按一下。真机在 sheet 保存对话框里确认它会完成“存储”，且 sheet 关闭、文件落在目标文件夹。
- `JumpPanel` 的可见行测量：行矩形在列表自己的滚动坐标系里上报，视口用“一屏封顶高度”，与 `listReveal` 的 `scrollTo` 分离；↓ 推动 `listReveal` 会滚动列表，快捷键不会。真机 ↓×10 后键位跟随可见行重排（见下）。
- 审阅发现：新对话框会清空 `visibleListPaths`，但面板的滚动位置与行矩形不随对话框变化，`onPreferenceChange` 不会再触发，键位与 Return 会退回列表顶部。真机复现后修复。

### 真机补测（固定证书 `WorkBuddy Switch Local Development`）

环境说明：本机 Finder 平时未运行（用户用 Path Finder），用 AppleScript 打开 4 个 Finder 窗口后面板仍无 Finder 行——这些窗口的 `AXDocument` 为 nil，属于本机既有现象，与本次改动无关。为把列表撑过 9 行，临时把 7 个真实用户文件夹加进收藏（测完已恢复）。

1. **sheet 形态保存对话框抢键盘**：TextEdit 新建未命名文稿 → ⌘S，AX 树里出现 `AXSheet id=save-panel`；面板同时出现，RightFolder 的 `AXFocusedUIElement` 就是面板搜索框——sheet 下键盘直达面板。随后 ↓、⌃ 键、Return 都作用在面板上。
2. **滚动后的键位重排**：面板列表 15 行，滚动前 work=⌃A、Downloads=⌃S…Folder=⌃L。↓×10 后列表滚动（前 4 行移到视口上方），键位变为 Pictures=⌃A、Movies=⌃S…魔方=⌃L，屏幕外行无键；按 ⌃G（当时可见第 5 行 Folder），文件落在 `~/work/Folder` 并在 sheet 内自动存储——键位确实对着可见行。
3. **修复前后的新对话框**：
   - 修复前：保存关闭后新建文稿再 ⌘S，面板仍停在滚动位置（前 4 行在视口上方），但键位回到 work=⌃A；按 Return 文件落在 `~/work`（滚动外首行），而不是可见首行 Pictures。
   - 修复后：同样的新 sheet，键位是 Pictures=⌃A…；按 Return 文件落在 `~/Pictures`（首个可见行）。另测 ↓×10 后 Return 落到高亮行 `~/work/yl/annt`。

### 修复

| 文件 | 内容 |
|---|---|
| `Sources/RightFolder/FolderModel.swift` | `clearListSelection()` 不再清空 `visibleListPaths`：新对话框只重置高亮，面板的滚动位置与可见行报告保持；列表本身变了时行矩形会变，面板照常重新上报。 |
| `Tests/RightFolderTests/PathModeTests.swift` | 新增 2 例：新对话框后键位仍对可见行、Esc 收起再回来也仍对可见行。 |

### 证据

- `swift test`：250 例，0 失败（248 + 2）。
- 红绿对照：把 `visibleListPaths = []` 放回 `clearListSelection()`，新增 2 例失败（键位退回 ⌃A/⌃D、高亮退回列表首行）；去掉后全绿。
- 重新打包：固定证书、hardened runtime；真机复测如上。
- `swiftlint`：改动文件无新增 error，也无新增 warning；既有 4 条 error 与若干 warning 不变。
- CI 红线：本地复刻 `ci.yml` 的 NETWORK / INPUT / FILES 三组正则与跨行拼接检查，全部通过。
- 清理：4 个测试文件已删除（回收站）；TextEdit 与 Finder 已关闭；收藏/最近/usage 已从备份恢复原样。跳转会把真实文件夹写进 zoxide（应用正常行为），未清理。

### 授权

仍**未** push、未合并 develop、未删分支；这些动作待用户明确指示。

