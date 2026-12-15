# 完成回执 — fft-panel-slot-keys（九槽位固定键位）

- **状态**: completed（按用户复核修订重做；已提交当前 feature 分支，未合并 develop）
- **完成时间**: 2026-12-15
- **工作流**: feature-fast-track (fft)
- **分支**: `feature/panel-quick-keys-paths`（worktree `~/work/Folder/right-folder-quick-keys`）
- **取代**: `docs/receipts/2026-12-15-fft-panel-visible-row-keys.md`（可见行测量方案已移除）

## 需求（用户复核后）

> “像 alfred 一样，最多9行，右边快捷键固定不动，列表按单元格滚动，列表滚动快捷键不动始终保持可见的第一行固定快捷键以此类推。还有上下键移出可见行时行自动上移，也就是始终显示可见行。”

三项确认：复述准确；滚轮/触控板一次整行、吸附对齐；↑/↓ 贴边只滚一行。

## 旧实现哪里不对

- 快捷键标签画在行内，滚动时跟着行走。
- 列表是自由像素滚动，第一可见行可能是半行，键位在滚动中会跳。
- ↑/↓ 用 `scrollTo(anchor: .center)` 把高亮滚到中部，不保证整行对齐。

## 改了什么

| 文件 | 内容 |
|---|---|
| `Sources/RightFolder/FolderModel.swift` | 删除 `listReveal` / `visibleListPaths` / `setVisibleListPaths`；新增 `listTopRow`、`listRows`、`visibleListRows`、`scrollList(byRows:)`；`quickPaths` 改为九个槽位的行（灰行也占位）；↑/↓ 改为在 `list.all` 上移动并跳过不能跳转的行，`revealListRow` 只在越界时挪一行；滚动清空高亮；新对话框/关闭/Esc 回顶部；`refresh()` 末尾把 `listTopRow` 夹回合法范围。 |
| `Sources/RightFolder/JumpPanel.swift` | 普通列表不再用 `ScrollView` / `ScrollViewReader` / `GeometryReader` 测量；改为九个槽位的 `VStack`，键位按槽位绘制；`ClickThroughHostingView` 捕获 `scrollWheel`，精确滚动按 40pt 累积成行、非精确滚轮每档一行；删除行矩形上报与 `ListRowFramesKey` / `ListRevealChange`。 |
| `Sources/FolderCore/QuickKeys.swift` | 删除只服务于旧方案的 `onScreen(_:frames:viewport:)`。 |
| `Tests/FolderCoreTests/QuickKeysTests.swift` | 删除 3 例 `onScreen` 测试。 |
| `Tests/RightFolderTests/PathModeTests.swift` | 重写列表交互测试：槽位键位、整行滚动的两端、缩短列表夹回、滚动让出高亮、↑↓ 贴边一行、灰行占键位且被箭头跳过、Return 第一可见行、快捷键不滚动列表、新对话框/Esc 回顶部。 |
| `Tests/RightFolderTests/SearchViewTests.swift` | 可见行上报测试改为“滚动后列表窗口重绘”的离屏渲染测试。 |
| `README.md` / `CHANGELOG.md` / `docs/usage-guide.html` / `docs/index.html` | 如实更新为固定九槽位、整行滚动、贴边跟随。 |

普通列表因此改为平铺，不再有 “Favorites / Recent” 分区标题：标题会挤动行位置，与“键位固定”不相容。收藏仍用 pin 图标区分。

## 证据

- **`swift test`**：250 例，0 失败。
- **真机**（`WorkBuddy Switch Local Development` 签名，`build/Right Folder.app`，TextEdit 保存 sheet，AX 树 + 文件落点）：
  - 列表 14 行时一屏只画 9 个槽位，行距 40pt，⌃A…⌃L 的 AX 位置固定（y = 313/353/…）。
  - 滚轮向下 2 行：第一槽从 work 变成 Desktop，`Press ⌃A` 的 y 不变；再向上 1 行：第一槽变成 Downloads。行整格移动，没有半行。
  - 从顶部 ↓×9：列表只滚 1 行（第一槽 Documents），高亮落在最后一行 YL；Return 保存的文件落在 `~/work/YL`。
  - 滚动后按 ⌃S：文件落在第二槽位 Desktop（`~/Desktop`），证明键位固定在槽位、不随行内容移动。
  - 新保存 sheet：列表回到顶部（第一槽 work）。
  - sheet 形态保存对话框下面板拿到键盘（RightFolder 的 `AXFocusedUIElement` 是面板搜索框），↓、⌃ 键、Return 都作用在面板上。
- **清理**：测试文件已删除（回收站）；收藏/最近/usage 已从备份恢复；TextEdit 已退出。
- **swiftlint**：改动文件无新增 error；既有 error 不涉及本次改动。
- **CI 红线**：本地复刻 `ci.yml` 的 NETWORK / INPUT / FILES 与跨行拼接检查，全部通过。

## 限制

- 本机 Finder 平时未运行（用户用 Path Finder），Finder 窗口的 `AXDocument` 为 nil，面板没有 Finder 行；为撑过 9 行临时加了真实文件夹收藏，测完已恢复。
- 向日葵隐私屏使 `screencapture` 全黑，证据用 AX 树位置 + 文件落点。
- 搜索/路径结果保持原交互（行内标签、自己的滚动），未改成固定槽位。

## 补充：搜索结果 / 路径结果也改成九槽位

用户现场复核时输入 `~`，发现路径结果仍是旧行为（标签跟着滚、↓ 把高亮移出屏幕）。这项之前被划在范围外，现按同一条要求补上：

| 文件 | 内容 |
|---|---|
| `Sources/RightFolder/FolderModel.swift` | 新增 `resultTopRow`、`resultEntries`、`visibleResultEntries`；结果列表同样按槽位发键、滚动清空并选中第一可见行；`moveSearchSelection` 越界时 `revealResultRow` 只挪一行；`rerunSearch`/`clearSearch` 回顶部；`scrollList(byRows:)` 按当前模式分派到列表或结果。 |
| `Sources/RightFolder/JumpPanel.swift` | 结果列表去掉 `ScrollView` 与 "Matches/Folders" 标题，改用与普通列表相同的九槽位 `VStack`；滚动由宿主视图统一转成整行。 |
| `Tests/RightFolderTests/SearchModelTests.swift` | 新增 3 例：结果键位固定在槽位、↑↓ 贴边滚一行、滚动后选中第一可见行。 |
| `Tests/RightFolderTests/SearchViewTests.swift` | 新增 1 例：路径结果滚动后窗口重绘。 |

真机（TextEdit 保存 sheet，输入 `~`，家目录 20+ 个文件夹）：

- 结果一屏只画 9 个槽位，`⌃A…⌃L` 的 AX 坐标固定（y=284…604）。
- 滚轮向下 2 行：第一槽从 `,tmp-fixtures` 变为 `actions-runner-cnote`，键位坐标不动。
- 再 ↓×10：第一槽移到 `android-sdk`（正好是第 5 个结果），高亮落在最后可见槽位 `cpdf-ci-artifacts`，没有跑到屏幕外。

测试增至 254 例，全绿；`swiftlint` 无新增 error（`FolderModel` 类体一度超过 350 行，已把窗口属性移到文件末尾的 extension 压回）。

## 授权

- 仅在本地 `feature/panel-quick-keys-paths` 分支提交；**未 push、未合并 develop、未删分支**，这些动作待用户明确指示。
