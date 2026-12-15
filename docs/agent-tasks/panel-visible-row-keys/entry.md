# 持久任务入口：panel-visible-row-keys（列表可见行键位、高亮与二次 Return）

## 看板

- 任务：普通列表加高亮（↑↓ 移动、Return 跳转）；⌃A–⌃L 对应当前可见行且不滚动列表；跳转后向对话框再按一次 Return 完成选择。
- 状态：completed（速通 + 补齐完成 + 真机补测与一处修复；改动已提交在 `feature/panel-quick-keys-paths` 分支，未合并 develop）
- 分支/worktree：`feature/panel-quick-keys-paths` @ `~/work/Folder/right-folder-quick-keys`（沿用上一任务的专用 worktree，同一未合并 feature 的直接后续）
- 实际结果：`swift test` 250/250 全绿（新增 19 例，四处红绿对照）。真机（固定证书签名）已验证：普通保存对话框 ↓×2 + Return 落第三行并完成保存；⌃S 命中第二可见行；**sheet 形态保存对话框**下面板拿到键盘，↓ 滚动后键位跟随可见行重排，⌃G 落点即该行文件夹并自动存储；新对话框保持滚动位置时，Return 落首个可见行（修复前会落到列表顶部）。
- 阻塞：无。
- 遗留（非阻塞）：无真机遗留。合并 develop / push / 删分支待用户明确授权。
- 下一步：等待合并授权；合并前看一眼回执的“安全边界的变化”。

## 交接摘要

### 目标 / 边界

见 `spec.md`（本目录）。用户两项决定：↑/↓ 移动高亮 + Return 跳转；跳转成功后向对话框再按一次 Return 完成选择（已知晓保存对话框里等同“存储”）。OUT：不改第一个 Return 的安全检查、不装监听、不改持久化、不加依赖/网络/entitlement。

### 关键决定

1. 可见窗口由视图测量（行矩形 + 一屏封顶高度），`QuickKeys.onScreen` 纯逻辑挑选；模型只存结果。
2. `listReveal` 只由 ↑/↓ 推动，快捷键不改它，所以快捷键永不滚动列表。
3. 第二下 Return 是追加：第一下成功后，等焦点离开 Go to Folder、对话框仍在最前、焦点仍在对话框内部才按；等不到就不按。
4. 新对话框只重置高亮（`listSelection` / `listReveal`），**保留面板上报的可见行**：面板的滚动位置不随对话框重置，清空会让键位回到列表顶部而屏幕还停在滚动位置（真机复现过，已修，见回执“复核与补测”）。

### 验证命令与证据

```bash
DEVELOPER_DIR=/Applications/Xcode-15.2.app/Contents/Developer \
  /Applications/Xcode-15.2.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift test
SIGN_IDENTITY="WorkBuddy Switch Local Development" scripts/build-app.sh
```

- 红绿对照：去掉第二下 Return → `JumperTests` 5 例失败；快捷路径改回 `list.cycle` → 可见行键位 3 条断言失败；列表高亮关掉 → 离屏渲染测试失败；新对话框清空可见行 → 新增 2 例失败。
- 真机 smoke、缺陷复现与修复证据见 `docs/receipts/2026-12-15-fft-panel-visible-row-keys.md`（含 sheet 焦点、滚动重排、修复前后落点）。

### 授权边界

内容批准：本会话 Intake 复述确认 + 两项选择。Git：按用户长期规则提交到当前 feature 分支；合并、推送、删分支需另行明确授权。
