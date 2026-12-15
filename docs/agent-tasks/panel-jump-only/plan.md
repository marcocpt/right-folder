# 计划：panel-jump-only（⌘ 只跳不选）

- invocation_mode: standalone
- change_tier: fast-track
- split_mode: simple（单总计划文件）

## source_manifest

```yaml
SPEC:
  stable_id: SPEC
  path: docs/agent-tasks/panel-jump-only/spec.md
  approval:
    status: approved
    authority: user
    decided_at: 2026-12-15
    evidence_ref: "用户要求 cmd+回车、cmd+control+字母时不执行最后一步回车；确认只跳不选后面板不显示、范围只两个入口"
```

## Goal / Architecture

- Goal：⌘↩ 与 ⌘⌃A…⌃L 只把对话框带到目标文件夹，不补第二次回车；面板收起、键盘留给对话框，之后按 ↩ 由用户自己完成选择。
- Architecture：键位解析在 `FolderCore/QuickKeys`（纯函数）；`FolderModel` 持有 `completes` 与 `dismissedForDialog`；`JumpPanel` 负责把 NSEvent 翻译成带 `completes` 的按键；`AppDelegate` 把 `completes` 传给既有的 `Jumper.jump(completesSelection:)`。

## Phase 0 — 键位与模型

- Goal：⌘ 修饰能被解析并一路传到 jumper；只跳不选后面板收起。
- Write scope：`Sources/FolderCore/QuickKeys.swift`、`Sources/RightFolder/FolderModel.swift`、`Sources/RightFolder/AppDelegate.swift`。
- Verification：`swift test --filter JumpOnlyTests` 全绿。

## Phase 1 — 面板键盘与接线

- Goal：`⌘↩` 在搜索框编辑态与面板 key 态都能触发；`⌘⌃字母` 带 completes=false；闭包签名更新。
- Write scope：`Sources/RightFolder/JumpPanel.swift`、`Sources/RightFolder/AppDelegate.swift`。
- Verification：`swift build`、`swift test` 全绿。

## Phase 2 — 收起状态不被短暂丢失覆盖

- Goal：Go to Folder 造成 watcher 短暂丢失再找回同一对话框时，面板保持收起；新对话框或 `⌃⌥J` 正常带回。
- Write scope：`FolderModel.dialogOpened/step`、`AppDelegate.dialogChanged`（`lastKnownDialog`）。
- Verification：`PanelKeyboardTests`、`JumpOnlyTests` 相关用例。

## Phase 3 — 冒烟与补齐

- Goal：真实应用验证 ⌘⌃S / ⌘↩ / 普通 ⌃S；补 zoxide 显式测试；更新 README/SECURITY/CHANGELOG/usage-guide；写回执。
- Verification：真机 smoke + `swift test` 271 全绿 + 本地 CI 三组正则检查零命中。

## AC → Task → Test/Evidence

| AC | Task | Test/Evidence |
|---|---|---|
| AC-1 | Phase 0,1 | `JumpOnlyTests.testCommandReturnOnlyGoesToTheFolder` |
| AC-2 | Phase 0,1 | `JumpOnlyTests.testACommandQuickKeyOnlyGoesToTheFolder` |
| AC-3 | Phase 0 | `JumpOnlyTests` 键位解析 5 例 |
| AC-4 | Phase 0 | `testPlainReturnStillChooses`、`testAPlainQuickKeyStillChooses` |
| AC-5 | Phase 2 | `testTheSameDialogFoundAgainKeepsThePanelAway`、`testANewDialogBringsThePanelBack`、`testTheShortcutBringsThePanelBackAfterAJumpOnly` |
| AC-6 | Phase 0 | `testAFailedJumpOnlyLeavesThePanelUpWithItsMessage` |
| AC-7 | Phase 3 | `testAQuickKeyJumpIsWrittenIntoZoxide`、`testAJumpOnlyIsWrittenIntoZoxideToo`、`testAReturnOnASearchResultIsWrittenIntoZoxide` |
| AC-8 | Phase 3 | 真机 TextEdit 保存对话框：⌘⌃S / ⌘↩ / ⌃S 三轮 |

## 提交边界

- 未获 Git 授权：本轮不 commit、不 push；改动留在 `feature/panel-quick-keys-paths` 工作树。
