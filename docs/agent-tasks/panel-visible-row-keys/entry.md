# 持久任务入口：panel-visible-row-keys（列表九槽位键位、高亮与二次 Return）

## 看板

- 任务：普通列表改成 Alfred 式九槽位（键位固定在屏幕槽位、整行滚动、↑↓ 贴边跟随）；跳转后向对话框再按一次 Return 完成选择。
- 状态：completed（2026-12-15 按用户复核修订重做；改动在 `feature/panel-quick-keys-paths` 分支，未合并 develop）
- 分支/worktree：`feature/panel-quick-keys-paths` @ `~/work/Folder/right-folder-quick-keys`（沿用上一任务的专用 worktree）
- 实际结果：`swift test` 254/254 全绿。真机（固定证书）已验证：滚轮下 2 行、上 1 行都按整行走且右侧键位标签位置不动；↓×9 到边界时列表只滚 1 行、高亮留在最后一行；Return 落到高亮行并完成保存；滚动后 ⌃S 落到第二槽位；新 sheet 回到顶部；sheet 下键盘直达面板；输入 `~` 后路径结果同样整行滚动、键位不动、↓×10 高亮仍在窗口内。
- 阻塞：无。
- 遗留（非阻塞）：合并 develop / push / 删分支待用户明确授权。
- 下一步：等待合并授权；合并前看回执“安全边界的变化”。

## 交接摘要

### 目标 / 边界

见 `spec.md`（本目录）。用户复核决定：固定九槽位；滚轮/触控板一次整行吸附；↑↓ 贴边只滚一行。OUT：不改搜索/路径结果、不改第一个 Return 的安全检查、不装监听、不改持久化、不加依赖/网络/entitlement。

### 关键决定

1. 槽位在模型里：`listTopRow` + `visibleListRows`（最多 9 行）；视图只画这些槽位，键位标签不随滚动移动，也没有半行。
2. 列表不再用 `ScrollView`：`ClickThroughHostingView.scrollWheel` 把滚轮/触控板位移累积成整行，调用 `scrollList(byRows:)`；搜索结果的 ScrollView 自己消费滚动。
3. ↑/↓ 在 `list.all` 上移动并跳过不能跳转的行；只在越界时把窗口挪一行（高亮始终完整可见）。
4. 手动滚动清空 `listSelection`，第一可见行成为选中行；快捷键不改 `listTopRow`，因此永不滚动列表。
5. 固定槽位与分区标题不兼容（标题会挤动行位置），普通列表改为平铺；收藏仍用 pin 图标区分。
6. 新对话框/关闭/Esc：`listTopRow = 0`、高亮第一行。
7. 搜索结果/路径结果使用同一套槽位模型（`resultTopRow` + `visibleResultEntries`），不再保留“结果自己滚动”的旧行为。

### 验证命令与证据

```bash
DEVELOPER_DIR=/Applications/Xcode-15.2.app/Contents/Developer \
  /Applications/Xcode-15.2.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift test
SIGN_IDENTITY="WorkBuddy Switch Local Development" scripts/build-app.sh
```

- 红绿对照：槽位键位/整行滚动/贴边滚动/灰行占位/缩短列表夹回等新测试在旧实现上失败，新实现全绿。
- 真机滚轮、↓×9、Return/⌃S 落点与清理见 `docs/receipts/2026-12-15-fft-panel-slot-keys.md`；旧的可见行测量回执已被它取代。

### 授权边界

内容批准：本会话 Intake 复述确认 + 两项选择，2026-12-15 复核修订三项确认。Git：按用户长期规则提交到当前 feature 分支；合并、推送、删分支需另行明确授权。
