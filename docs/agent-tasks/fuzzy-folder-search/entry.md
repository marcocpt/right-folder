# 持久任务入口：fuzzy-folder-search（面板内 z 式模糊搜索）

## 看板

- 任务：在对话框旁面板加搜索框，输入字母检索"全部收藏+最近"，按匹配+使用权重排序列出最匹配的几个并选中跳转。
- 状态：completed（Candidate Gate PASS，workflow completed；Git 交付未授权，改动留在 feature 分支未提交）
- 分支/worktree：`feature/fuzzy-folder-search` @ `/Users/dengdeng/Working/Folder/right-folder-fuzzy-search`（base=develop）
- Feature state：`.git/worktrees/right-folder-fuzzy-search/feature-development-state.json`
- 实际结果：全流程完成。实现 z 式搜索（子序列打分 + frecency 权重 + Top6），面板内搜索框与结果列表，跳转前交还键盘。`swift test` 162/162、release 构建通过；截图 `docs/screenshot-search.png`。独立审查无 blocker，2 项焦点 must-fix 已修。tracking 尝试 `not-synced/no-issue-capable-remote`（用户 fork 关闭 Issues，校验器 PASS）。
- 阻塞：无。
- 未完成（非阻塞）：真机对话框键盘交还 smoke 待用户重授权 Accessibility 后手动验证；安全网为 Jumper 的 AX 复查 + 模型顺序测试。
- 下一步：审阅分支改动；认可后再决定 commit / merge 到 develop（未授权前不执行）。

## 交接摘要

### 目标 / 边界
见 `spec.md`（本目录）。三决定：面板内搜索框 / 搜索全部收藏+最近 / 模糊子序列 + 最近常用加权。OUT：无常驻键盘监听、无联网、无新依赖、不改持久化格式、不搜 Finder 目录、不改 Jumper/GoTo 安全逻辑。

### 关键决定
1. 匹配与打分纯逻辑放 `FolderCore`，可完全单测，不碰屏幕/键盘。
2. `FolderModel` 驱动状态，选中走现有 `jump(to:)`，不建第二条跳转路径。
3. 焦点交接是安全关键：面板平时 `canBecomeKey=false`；搜索时临时可取焦点；选中后、jump 前交还键盘给对话框，沿用 `Jumper.dialogIsFront()` 闸。

### 有效批准范围
- 内容批准：`spec.md`（用户已明确的三决定，type=内容批准）。**不构成 Git 授权**。
- Git 动作授权：尚未授予。commit/merge/push 需在 Delivery 阶段按用户明确决定执行。
- 签名要求（用户明确，2026-11-19）：所有构建必须用固定证书 `WorkBuddy Switch Local Development` 签名，禁止 ad-hoc（否则每次编译都要重新授权辅助功能）。见项目 MEMORY.md。

### 代码 / 工作树
- 主仓库：`/Users/dengdeng/Working/Folder/right-folder`（develop）
- 工作分支：`feature/fuzzy-folder-search`
- Swift 工具链：`DEVELOPER_DIR=/Applications/Xcode-15.2.app/Contents/Developer ...swift test`

### 验证命令与证据
- 规格批准：本文件 + workflow state `decisions`。
- 测试：见 `spec.md` §5（尚未执行，Implementation 阶段产出红绿证据）。

### 下一安全动作
Specification Gate → 进入 Planning：拆 Phase1（FolderCore 搜索算法）/ Phase2（模型+UI+焦点交接），建 AC→Task→Test 映射，判定 tracer。

### 授权边界
内容批准 ≠ Git/外部动作授权。tracking fork 无 Issue 能力已记 `not-synced`，不重试创建、不向第三方上游开 Issue。

## 后续：面板键盘 bug 修复（2026-12-13，bfix 速通）

- 入口：用户报告「Macim HintMode 看不到面板（以为 AX 树没暴露）」+「面板出现时搜索框没有焦点、ESC 关不掉面板」。
- 用户裁决：只做键盘化（选项 A），不动窗口层级 / AX 树 / Jumper 逻辑。
- 事实澄清：面板 AX 树是完整暴露的；Macim 元素 hint 只扫前台 App 的焦点窗口，窗口编号模式只认 layer==0，而面板是后台进程 + layer=9，两条路径都不会看它 —— 不是 AX 缺陷。
- 改动：`JumpPanelController.show()` 在面板由不可见变可见时 `makeKey()` + 把光标放进搜索框；ESC（输入框内或窗口级兜底）关闭面板并把键盘还给对话框；`FolderModel` 新增 `dismissed`/`offersPanel`，新对话框重置，⌃⌥J 可召回；修掉 `updateNSView` 编辑期回写导致的全选替换（改以 `Coordinator.reported` 为基准）。
- 验证：`swift test` 183/183（新增 `PanelKeyboardTests` 4 例，红绿对照已做）；真机 TextEdit Open 对话框：出现即聚焦 / 输入 lab 出 Matches / ESC 关闭并归还键盘 / Enter 跳转仍生效。
- 状态文件：`.git/worktrees/right-folder-fuzzy-search/bug-fast-track-state.json`，证据图在同目录 `evidence/`。
- Git：仍未授权，改动留在 `feature/fuzzy-folder-search` 工作树未提交。

