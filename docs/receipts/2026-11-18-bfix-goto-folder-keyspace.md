# Completion Receipt — bfix-goto-folder-keyspace

- **状态**: completed (workflow gate passed; Git delivery not authorized)
- **完成时间**: 2026-11-18
- **工作流**: bug-fast-track (bfix)
- **症状**: 在真实 Open/Save 对话框旁点击收藏夹(如 YL → ~/Working)无反应,面板弹出 "This dialog didn't open Go to Folder…"(GoTo.Failure.noField)。
- **根因(已证明)**: `Navigator.LiveDialog.press()`/`type()` 用 `CGEvent.postToPid(dialog.pid)` 投递键盘事件。现代 macOS 的 Open/Save 面板键盘焦点位于独立的 "Open and Save Panel Service" 进程,发给宿主 app 的 pid 到不了面板焦点,⇧⌘G 被吞掉,Go to Folder 从不打开,Jumper 超时返回 noField。真实 A/B/C 实验(可重复 2 次)证明:旧方式(含精确配置)失败,系统事件 tap 成功。
- **修复**: 新增 `KeyDelivery` 层,所有跳转键(⇧⌘G、路径文本、Return)统一通过系统事件 tap (`post(tap: .cghidEventTap)`) 投递;保留 `dialogIsFront()` 与 "Return 仅发给已确认的 Go to Folder 字段" 的安全检查。
- **改动**: 仅 `Sources/RightFolder/Navigator.swift`(+31/-2);新增 `Tests/RightFolderTests/KeyDeliveryTests.swift`(2 个测试)。未改 Jumper/GoTo/Dialogs/README。
- **验证**:
  - 红绿对照:回退 postToPid → 2 测试失败(录制 0 事件);修复 → 通过。
  - 全量测试 140/140 通过(原 138 + 新 2)。
  - 端到端真实 AX 冒烟(修复投递方式):⇧⌘G 打开 GoTo、路径写入、Return 使对话框跳到 /usr/local —— PASS ×2。
  - Release 构建通过,无新增告警。
- **交付**: 修复位于隔离 worktree `right-folder-fix-goto`,分支 `fix/goto-folder-keyspace`。速通阶段未执行 Git 动作；后来经用户授权提交为 `f9ea3b5 fix(jump): post keys through system tap so ⇧⌘G reaches the panel`,并合并进 `develop`(`1f61546`)。
- **下一步(需用户决定)**: 审阅 diff;如认可,再决定提交/合并到 develop。
