# 计划：fuzzy-folder-search（面板内 z 式模糊搜索）

- invocation_mode: helper
- feature_number: F-zsearch
- change_tier: full（文档按最小任务包）
- split_mode: simple（正常 Phase ≤ 2 → 单总计划文件；Tracer 为 Implementation 的 Phase 0）

## source_manifest（唯一属主；Task 只按 ref 引用）

```yaml
SPEC:
  stable_id: SPEC
  path: docs/agent-tasks/fuzzy-folder-search/spec.md
  digest: sha256:127d79a585bbc5d18eacd639b4da5b7232dbfa0e1adcd041f4ec793aa2fd0d26
  approval:
    status: approved
    authority: user
    decided_at: 2026-11-18
    evidence_ref: "workflow state decisions: 面板搜索框 / 全部收藏+最近 / 模糊子序列+最近常用加权"
```

## Goal / Architecture / Tech Stack

- Goal：输入字母 → 在"全部收藏+最近"里按"匹配质量 + 最近常用权重"排序 → 列出最匹配的几个 → 选中走既有跳转。
- Architecture：纯算法在 `FolderCore`（值类型、可完全单测）；`FolderModel` 持有搜索状态并复用 `jump(to:)`；`JumpView` 呈现搜索框与结果；焦点交接集中在 `FolderModel.yieldKeyboard`（由 AppDelegate 注入，测试为 no-op）。
- Tech Stack：Swift 5.9 / SwiftUI / AppKit，macOS 13+，零依赖。

## Tracer 判定

```yaml
decision: required
target_ac: AC-7
reason: "UI→Core 新链路 + 焦点交接（触碰上次 bugfix 的高风险键盘区）"
path:
  entry_point: JumpView 搜索框 → FolderModel.setSearch → FolderSearch.rank → 结果行 → jump(to:)
  real_dependency: FolderCore 真实类型（FakeSystem/RecordedJumps 仅替代 OS 边界，沿用项目既有测试惯例）
  core_slice: 子序列打分 + frecency 权重 + TopN + 模型驱动 + 选中调用同一 jump
  output: 有序结果列表 + 记录到的 jump 路径
```

Tracer = Phase 0，`result` 必须 passed 才能进 Phase 1；证据 `implementation_digest` 绑定。

## Phase 0 — Tracer（最小贯穿闭环）

- Goal：一条最小可运行链路证明"字母 → 排序结果 → 选中 → 同一 jump"成立，产物保留为后续地基。
- IN：SPEC。OUT：`FolderSearch.swift` 初版 + `SearchTests.swift` 首测 + 模型搜索最小接线。
- Write scope：`Sources/FolderCore/FolderSearch.swift`、`Tests/FolderCoreTests/SearchTests.swift`、`Sources/RightFolder/FolderModel.swift`、`Tests/RightFolderTests/SearchTests.swift`。
- Steps：① 红：写 `testSubsequenceAndRanking` 断言失败；② 绿：实现 `FolderSearch.rank`；③ 模型 `setSearch`/`searchResults`/`selectSearchResult` 红绿；④ 视图含搜索框渲染红绿。
- Verification：`swift test --filter Search` 全绿。Stop：接口与规格不符 → BLOCKED 回 Planning。

## Phase 1 — FolderCore 搜索算法（完整）

- Goal：完整、表驱动的子序列匹配 + frecency 权重 + 确定性 TopN + 全量候选构建。
- IN：Phase 0 地基。OUT：`FolderSearch`（完整）+ `FolderList.searchCandidates` + 覆盖 AC-1/2/3/4 的测试。
- Write scope：`Sources/FolderCore/FolderSearch.swift`、`Sources/FolderCore/FolderList.swift`、`Tests/FolderCoreTests/SearchTests.swift`。
- Tasks：
  - T1.1 子序列匹配（大小写/变音折叠、连续/词首/前缀/子串加权、gap 惩罚、字段优先级 name>location>path）。AC-1,AC-2
  - T1.2 frecency 权重（recency 靠前加分、收藏加分）与确定性排序、TopN=6。AC-2,AC-4
  - T1.3 `FolderList.searchCandidates(favorites:recents:context:checker:)` 全量（不套 8/8 上限），去重、可用性标注。AC-3
- Verification：`swift test --filter Search` + `swift test --filter List` 全绿。Stop：排序不确定或越界 → BLOCKED。

## Phase 2 — 模型 + UI + 焦点交接

- Goal：面板搜索框即时过滤、结果行选中、焦点在跳转前交还对话框、状态随对话框重置。
- IN：Phase 1 算法。OUT：覆盖 AC-5/6/7/8 的模型与 UI。
- Write scope：`Sources/RightFolder/FolderModel.swift`、`Sources/RightFolder/JumpPanel.swift`、`Sources/RightFolder/AppDelegate.swift`、`Tests/RightFolderTests/SearchTests.swift`、`README.md`、`SECURITY.md`。
- Tasks：
  - T2.1 模型：`searchPool` 在 `refresh()` 重建；`setSearch`/`searchSelection`/`moveSearchSelection`/`selectSearchResult`（复用 jump）；`yieldKeyboard` 注入点；`dialogOpened/Closed` 清空搜索。AC-3,AC-6,AC-8
  - T2.2 UI：header 下搜索栏（放大镜 + TextField + 清除按钮）；搜索时显示结果行（图标/名字/位置/可用性/禁用）；`.onSubmit` 选中当前结果；空查询恢复分组列表；无对话框不显示。AC-5,AC-6
  - T2.3 焦点：面板可成为 key（仅限用户聚焦搜索框）；`jump` 前若面板为 key 则 `NSApp.hide(nil)` 交还键盘；AppDelegate 注入 yieldKeyboard；跳转后 `updatePanel` 重显面板。AC-7
  - T2.4 文档：README 用法、SECURITY 说明"搜索框仅在用户主动聚焦时接收输入，跳转前交还键盘，无常驻监听"。
- Verification：`swift test` 全绿；`scripts/build-app.sh` 成功；真机 AX smoke（TextEdit Open → 输入 lab → Lab Notes → Return → 跳转）为手动证据。Stop：焦点无法交还 → BLOCKED 回规格。

## AC → Task → Test/Evidence

| AC | Task | Test/Evidence |
|---|---|---|
| AC-1 | T1.1 | `SearchTests.testSubsequence*`（大小写、变音、非子序列排除） |
| AC-2 | T1.1,T1.2 | `SearchTests.testRanking*`（名字/词首/连续/收藏/最近） |
| AC-3 | T1.3 | `SearchTests.testCoversAllFavoritesAndRecents` + `ModelTests` |
| AC-4 | T1.2 | `SearchTests.testLimitAndDeterministicTies` |
| AC-5 | T2.2 | `RightFolderTests/SearchTests`（视图含搜索栏/空态）+ 截图 |
| AC-6 | T2.1,T2.2 | `RightFolderTests/SearchTests`（选中→recorded jump；禁用项）+ `.onSubmit` |
| AC-7 | T2.3 | `RightFolderTests/SearchTests`（yieldKeyboard 在 jumper 前调用）+ 真机 AX smoke |
| AC-8 | T2.1 | `RightFolderTests/SearchTests`（换对话框/关闭清空） |

## TDD 纪律

每个 Task：先写失败测试（红）→ 最小实现（绿）→ 重构。红绿都必须实际运行并记录到证据。测试不得上屏、发真实按键、读真实 Finder（沿用项目惯例）。

## 提交边界与回滚

- 不自动 commit；交付动作在 Delivery 按用户明确授权执行。
- 回滚：丢弃 `feature/fuzzy-folder-search` 分支即恢复 develop。

## delivery_authorization

```yaml
status: not-authorized
actions: []
scope: ""
authority: ""
decided_at: null
evidence_ref: "内容批准不等于 Git 授权；commit/merge/push 待用户决定"
```
