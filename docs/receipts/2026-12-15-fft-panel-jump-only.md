# 完成回执 — fft-panel-jump-only

- **状态**: completed（速通 + 补齐完成；未授权 Git 动作，改动留在工作树）
- **完成时间**: 2026-12-15
- **工作流**: feature-fast-track (fft)
- **分支**: `feature/panel-quick-keys-paths`（worktree `~/work/Folder/right-folder-quick-keys`）

## 需求

1. `⌘↩`、`⌘⌃A…⌃L` 选中时不执行最后一步回车（只跳不选）。
2. 用户确认：只跳不选之后面板不显示——把键盘完整交给对话框，看完直接按 `↩` 就是对话框自己的默认按钮。
3. 顺带核对：快捷键选中的路径有没有写进 zoxide。

## 改了什么

| 文件 | 内容 |
|---|---|
| `Sources/FolderCore/QuickKeys.swift` | 新增 `QuickPress(letter, completes)` 与纯函数 `press(typed:control:command:option:)`：⌃+字母=快选且完成，再加 ⌘=只跳不选，带 ⌥ 不算。 |
| `Sources/RightFolder/FolderModel.swift` | `jumper` 改为 `(String, Bool)`；`jump(to:completes:)`、`quickJump(_:completes:)`、`chooseSearchResult(path:completes:)`；新增 `dismissedForDialog`，只跳不选成功后收起面板并绑定到当前对话框 id；`dialogOpened` 只在「不是同一个对话框」时把面板带回来；`step`（⌃⌥J）仍会把面板叫回来。 |
| `Sources/RightFolder/JumpPanel.swift` | `Key` 带 `completes`；`QuickKeyTextView` 截获 `⌘↩`；`Field`/`Coordinator`/`JumpWindow`/`JumpView`/控制器全部接线到 `(completes:)` 闭包。 |
| `Sources/RightFolder/AppDelegate.swift` | jumper 闭包传入 `completesSelection: completes`；新增 `submit` 闭包；`dialogChanged` 用 `lastDialog ?? lastKnownDialog` 判断新旧对话框，避免 Go to Folder 的短暂丢失换 id。 |
| `Tests/RightFolderTests/JumpOnlyTests.swift`（新） | 键位解析 5 例、模型 12 例（只跳不选、普通仍完成、失败不收起、同一对话框找回不回来、新对话框/⌃⌥J 回来、zoxide 三例）。 |
| `Tests/RightFolderTests/PanelKeyboardTests.swift` | 原 `testClosingTheDialogForgetsTheEscape` 改为新 id 代表新对话框；新增 `testTheSameDialogFoundAgainKeepsThePanelAway`。 |
| `README.md` / `SECURITY.md` / `CHANGELOG.md` / `docs/usage-guide.html` | 用法表、安全说明、变更记录、键盘速查各补 ⌘ 只跳不选。 |

## 证据

- **`swift test`**：271 例，0 失败。
- **真机**（固定证书 `WorkBuddy Switch Local Development` 构建，TextEdit 真实保存对话框）：
  - `⌘⌃S` → 保存对话框「位置」变为 `ac01`、RightFolder 窗口数为 0（面板已收起）、`~/ac01` 未产生文件、zoxide 里 `ac01` 分数 12.0→16.0；随后直接按 `↩` → `未命名2.rtf` 存进 `ac01`，sheet 关闭。
  - `⌘↩` → 「位置」变为 `work`、面板 0 窗口、无文件；随后按 `↩` → 存进 `work`。
  - 普通 `⌃S`（回归）→ 跳转并自动完成选择，直接保存进 `ac01`。
  - 测试产生的 `未命名2.rtf` 已删除，TextEdit 已退出。
- **本地 CI 检查**：NETWORK / INPUT / FILES 三组正则与跨行拼接检查零命中。

## 关于 zoxide 的核对

快捷键选择确实写入 zoxide：`quickJump` 与 `chooseSearchResult` 都走同一条 `jump(to:)`，成功后在 `.done` 分支执行 `recordUsage` + `recordZoxide`。本次补了 3 个显式单测（⌃字母、⌘⌃字母、搜索回车）防止以后回归。

## 补充：只跳不选后怎么把面板叫回来

用户问「怎么让面板再出现」，选定：**⌃⌥J 召回不跳**。

- `FolderModel` 加 `dismissedByJumpOnly`：只跳不选收起面板时置位，`step(backwards:)` 看到它就把面板显示回来并直接返回（不跳转、不完成选择），再按一次 ⌃⌥J 才逐步跳。Esc 收起（`dismiss()`）清掉该标志，⌃⌥J 仍是「带回面板 + 跳到下一个」的原行为。
- 新对话框照旧把面板带回来（id 不同）。
- 测试：`testTheShortcutBringsThePanelBackAfterAJumpOnly`（补断言不跳）、`testTheShortcutStepsAgainOnceThePanelIsBack`、`testEscapeThenTheShortcutStillSteps`。
- 真机：⌘⌃S → 位置 ac01、面板 0 窗口；按 ⌃⌥J → 面板 1 窗口、位置仍是 ac01、无文件保存；再按 ⌃⌥J → 跳到 work 并保存（普通步进仍完成选择）。测试文件已删。

## 授权

未获 Git 授权：本轮未 commit、未 push。改动在工作树 `feature/panel-quick-keys-paths`，待用户指示。
