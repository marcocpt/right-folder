# Completion Receipt — bfix-panel-keyboard-focus

- **状态**: completed（workflow gate passed；Git delivery not authorized）
- **完成时间**: 2026-12-13
- **工作流**: bug-fast-track (bfix)
- **症状**:
  1. 文件对话框弹出后本软件面板出现，Macim 进入 HintMode 时面板上没有任何标签（其它窗口/对话框都有）。
  2. 面板出现时本软件搜索框没有获得焦点，按 ESC 也不会关闭面板。
- **根因（已证明）**:
  - 现象 1 不是 AX 缺陷：面板 AX 树完整（`AXWindow(sub=AXSystemDialog) → AXGroup(sub=AXHostingView) → AXTextField(desc=Find a folder) / AXButton(desc=work, ~)`）。Macim 的元素 hint 只扫描**前台 App 的焦点窗口**，窗口编号模式另有 `CGWindowLayer == 0` 过滤；面板属后台进程（`LSUIElement` + nonactivating panel）且 `layer = 9`（`modalPanel + 1`，浮在对话框之上的代价），两条路径都不会看它。
  - 现象 2：`JumpPanelController.show()` 从不调用 `makeKey()` / `makeFirstResponder`，`becomesKeyOnlyIfNeeded` 只在点击输入框时接管键盘，所以面板出现时键盘仍在对话框，ESC 到不了面板。
  - 修复过程中暴露的第二个真问题：`updateNSView` 在编辑期间回写 `field.stringValue`，而模型比输入框晚一拍，回写会重置 field editor 并全选，导致下一次按键替换掉整段输入（插桩日志证实）。
- **修复**（用户裁决：只做键盘化，不动窗口层级 / AX 树 / Jumper 逻辑）:
  - 面板由不可见变可见时 `makeKey()` + 把光标放进搜索框（遍历 NSView 树找到字段）；后续 `dialogChanged` 引起的重复 `show()` 不抢焦点。
  - ESC 双路径（输入框 delegate + `JumpWindow.keyDown` 兜底）→ `FolderModel.dismiss()`；新对话框重置；⌃⌥J 召回（hotkey 改按 `offersPanel` 注册，ESC 不是单向门）。
  - 输入框同步改为以 `Coordinator.reported` 为基准，编辑中经 field editor 写入并把光标放到末尾；`textDidChange` 优先取 field editor 的文本。
- **改动**: `Sources/RightFolder/JumpPanel.swift`、`FolderModel.swift`、`AppDelegate.swift`；新增 `Tests/RightFolderTests/PanelKeyboardTests.swift`（4 例）；`README.md`、`CHANGELOG.md`。未改 Jumper/GoTo/Dialogs/Navigator。
- **验证**:
  - 红绿对照：回退 `takeKeyboard()` 调用、`showsPanel` 的 `!dismissed`、`step()` 的解除 → 3 例失败；恢复 → 4/4 通过。
  - 全量测试 183/183 通过。
  - 真机（TextEdit Open 对话框，最终构建）：面板出现 `focusedUIElement = AXTextField`；输入 `lab` → `value=lab` 且出现 Matches；ESC → 面板窗口数 0 且 TextEdit `focusedUIElement = AXOutline(列表视图)`；Tab 到行按钮后 ESC 仍关闭；Enter 跳转让对话框 `where popup` 从 `Working` 变为 `work`，面板重新出现并重新聚焦。
  - CI：`.github/workflows/ci.yml` 的 `swift test` 已覆盖新用例，本地同命令跑通；新增代码未命中 CI 禁用的 NETWORK/INPUT/FILES 正则。
- **交付**: 修复位于 worktree `right-folder-fuzzy-search`，分支 `feature/fuzzy-folder-search`。速通阶段未执行 Git 动作；后来经用户授权提交为 `fae3e39 fix(panel): the search box has the keyboard when the panel appears`（同提交补齐 `SECURITY.md`、`docs/usage-guide.html`、`SearchViewTests` 注释），并合并进 `develop`（`6637470`）。
- **下一步（需用户决定）**: 已合并；`develop` 比 `myfork/develop` 领先 5 个提交，尚未推送。
