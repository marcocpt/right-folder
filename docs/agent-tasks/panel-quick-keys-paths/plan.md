# 计划：panel-quick-keys-paths（面板快捷选择、路径输入与 zoxide 回写）

- invocation_mode: standalone
- feature_number: F-panel-keys
- change_tier: fast-track（先实现到可用，再补齐规格、测试、CI 与文档）
- split_mode: simple（单总计划文件）

## source_manifest（唯一属主；Task 只按 ref 引用）

```yaml
SPEC:
  stable_id: SPEC
  path: docs/agent-tasks/panel-quick-keys-paths/spec.md
  approval:
    status: approved
    authority: user
    decided_at: 2026-12-14
    evidence_ref: "Intake 复述确认 + 两项选择：装了 zoxide 就双写/没装提示 2 秒；列表一屏 9 项、超出滚动"
```

## Goal / Architecture / Tech Stack

- Goal：面板纯键盘可用（⌃A…⌃L、Tab、⇧Tab、Return），能按路径到达任意目录，跳转同时喂给 zoxide。
- Architecture：纯逻辑（键位、路径解析、补全、zoxide 协议）在 `FolderCore`，值类型、可完全单测；`FolderModel` 持有搜索模式与记账；`JumpView`/`JumpWindow` 负责键盘与九行视口；磁盘与子进程各自只有一个实现文件。
- Tech Stack：Swift 5.9 / SwiftUI + AppKit，macOS 13+，零依赖。

## Tracer 判定

```yaml
decision: required
target_ac: AC-4
reason: "新增 UI→磁盘→跳转 的链路，且复用 Jumper 的安全闸，必须先跑通一条最小真实链路"
path:
  entry_point: JumpView 搜索框 → FolderModel.setSearch("/…") → PathCompletion.suggestions → jump(to:)
  real_dependency: 真实磁盘（LiveListing）+ 真实 zoxide（LiveZoxide），测试用 FakeSystem/FakeZoxide 替代 OS 边界
  core_slice: 路径解析 + 目录列举 + 完整路径跳转
  output: 真实对话框被送到输入路径
```

Tracer = Phase 0，必须 passed 才能进入后续阶段。

## Phase 0 — 纯逻辑与 Tracer

- Goal：键位、路径解析、补全三件纯逻辑先立住，并让“打路径 → 跳过去”跑通。
- IN：SPEC。OUT：`QuickKeys.swift`、`PathInput.swift`（含 `DirectoryListing`）、`PathCompletion`。
- Write scope：`Sources/FolderCore/{QuickKeys,PathInput}.swift`、`Tests/FolderCoreTests/{QuickKeysTests,PathInputTests}.swift`。
- Verification：`swift test --filter "QuickKeys|PathInput|PathCompletion"` 全绿。

## Phase 1 — 模型

- Goal：`FolderModel` 支持两种搜索模式、Tab 补全、快选跳转、任意路径跳转。
- IN：Phase 0。OUT：`SearchMode`/`pathQuery`/`pathResults`/`rowCount`/`quickPaths`/`quickKeys`/`tabComplete`/`quickJump`，以及按路径构造 entry 的 `entry(for:)`。
- Write scope：`Sources/RightFolder/FolderModel.swift`、`Tests/RightFolderTests/PathModeTests.swift`。
- Verification：`swift test --filter PathModeTests` 全绿。

## Phase 2 — UI 与键盘

- Goal：行上显示键位、一屏九行、路径结果区、Tab/⇧Tab/⌃A…⌃L 真正可用。
- IN：Phase 1。OUT：`folderRow(key:)`、九行视口常量、路径模式的标题/空态/页脚、`QuickKeyTextView` 作为 field editor。
- Write scope：`Sources/RightFolder/JumpPanel.swift`、`Sources/RightFolder/AppDelegate.swift`、`Tests/RightFolderTests/SearchViewTests.swift`。
- Verification：`swift test` 全绿 + 真实应用 smoke（截图证据）。

## Phase 3 — 记账与 zoxide

- Goal：跳转成功同时写内部历史与 zoxide；没装 zoxide 提示一次；修掉换代早退导致漏记。
- IN：Phase 2。OUT：`ZoxideRecording`/`LiveZoxide`、`recordZoxide`/`note`、`jump(to:)` 记账顺序调整。
- Write scope：`Sources/FolderCore/Zoxide.swift`、`Sources/RightFolder/Zoxide.swift`、`Sources/RightFolder/FolderModel.swift`。
- Verification：`PathModeTests`（FakeZoxide 三例）+ 真实 `zoxide query -l`。

## Phase 4 — 补齐：CI、文档、回执

- Goal：把速通阶段省掉的产物补齐，并让 CI 的红线在“有意的两处例外”下仍然成立。
- IN：Phase 3。OUT：`ci.yml` 逐文件例外、README/SECURITY/CHANGELOG/CONTRIBUTING/AGENTS 中文化、本任务包、完成回执。
- Write scope：`.github/workflows/ci.yml`、`README.md`、`SECURITY.md`、`CHANGELOG.md`、`CONTRIBUTING.md`、`AGENTS.md`、`docs/**`。
- Verification：本地跑 NETWORK/INPUT/FILES 三组正则与跨行拼接检查，零命中；文档与实际行为逐条对齐。

## AC → Task → Test/Evidence

| AC | Task | Test/Evidence |
|---|---|---|
| AC-1 | Phase 0,2 | `QuickKeysTests`；`PathModeTests.testQuickKeys*`；真实应用行上键位截图 |
| AC-2 | Phase 0,1 | `PathInputTests`、`PathCompletionTests`、`PathModeTests.testThePathListsOnlyFoldersInsideIt` |
| AC-3 | Phase 1 | `PathModeTests.testTab*`、`testShiftTabGoesUpAFolder` |
| AC-4 | Phase 0,1,2 | `PathModeTests.testReturnGoesToAPathTypedInFull`、`testAPathNotInTheListsCanStillBeGoneTo`；真实应用跳转 |
| AC-5 | Phase 2 | `PathModeTests.testThePanelShowsNineRowsAtOnce`、`SearchViewTests.testALongListRendersAndScrolls`；真实应用截图 |
| AC-6 | Phase 3 | `PathModeTests.testAJumpIsWrittenIntoZoxideToo`、`testWithoutZoxide*`、`testNothingIsWrittenWhenRememberingIsOff`；`zoxide query -l` |
| AC-7 | Phase 3 | `PathModeTests.testAJumpIsRecordedEvenIfTheDialogChangesMidway` |
| AC-8 | Phase 4 | 本地 `ci.yml` 三组正则 + 跨行拼接检查零命中 |

## 提交边界与回滚

- 速通阶段不 commit；交付动作在 Closure 按用户明确授权执行（本次授权：提交 + 推送 feature 分支，不合并 develop）。
- 回滚：丢弃 `feature/panel-quick-keys-paths` 分支即恢复。

## delivery_authorization

```yaml
status: authorized
actions: [commit, push]
scope: "feature/panel-quick-keys-paths 分支；不合并 develop"
authority: user
decided_at: 2026-12-14
evidence_ref: "用户原话：git提交用中文，文档也要改为中文，按开发流程补文档、测试，然后push到远端；范围选择：只推 feature 分支"
```
