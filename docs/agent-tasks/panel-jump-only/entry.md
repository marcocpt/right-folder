# 持久任务入口：panel-jump-only（⌘ 只跳不选）

## 看板

- 任务：⌘↩ 与 ⌘⌃A…⌃L 只跳到目标文件夹、不补最后那一下回车；面板收起、键盘留给对话框。
- 状态：completed（速通 + 补齐完成；未授权 Git 动作，改动留在工作树）
- 分支/worktree：`feature/panel-quick-keys-paths` @ `~/work/Folder/right-folder-quick-keys`（HEAD 0faf86d + 本次未提交改动）
- 实际结果：`swift test` 271/271 全绿（新增 `JumpOnlyTests` 17 例、改 `PanelKeyboardTests` 1 例）；真机三轮验证通过。
- 阻塞：无。
- 下一步：用户确认后提交并推送（沿用上一轮授权边界：只推 feature 分支，不合并 develop）。

## 交接摘要

### 关键决定

1. `QuickKeys.press(typed:control:command:option:)` 纯函数解析 ⌘ 修饰；`QuickPress(letter, completes)`。
2. `dismissedForDialog` 把「面板收起」绑定到对话框 id；`AppDelegate.dialogChanged` 用 `lastDialog ?? lastKnownDialog` 判断新旧对话框，Go to Folder 的短暂丢失不换 id。
3. 只跳不选仍走 `recordUsage` + `recordZoxide`。
4. ⌘↩ 在 `QuickKeyTextView.keyDown` 截获，不依赖 selector 映射。

### 验证证据

- 真机（固定证书构建）：TextEdit 保存对话框按 `⌘⌃S` → 对话框「位置」= ac01、RightFolder 窗口数 0、未产生文件、zoxide 分数 12.0→16.0；随后按 `↩` → 文件存进 ac01。`⌘↩` → 位置 work、面板 0 窗口、无文件；再按 `↩` 存进 work。普通 `⌃S` → 直接保存（完成选择）。
- 本地 CI 三组正则 + 跨行拼接检查零命中。

### 授权边界

未获 Git 授权：本轮不 commit、不 push。
