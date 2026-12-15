# 持久任务入口：panel-visible-row-keys（列表可见行键位、高亮与二次 Return）

## 看板

- 任务：普通列表加高亮（↑↓ 移动、Return 跳转）；⌃A–⌃L 对应当前可见行且不滚动列表；跳转后向对话框再按一次 Return 完成选择。
- 状态：completed（速通 + 补齐完成；改动已提交在 `feature/panel-quick-keys-paths` 分支，未合并 develop）
- 分支/worktree：`feature/panel-quick-keys-paths` @ `~/work/Folder/right-folder-quick-keys`（沿用上一任务的专用 worktree，同一未合并 feature 的直接后续）
- 实际结果：`swift test` 248/248 全绿（新增 17 例，三处红绿对照）；真实应用（固定证书签名）里 ↓×2 + Return 把保存对话框带到第三行文件夹并完成保存，⌃S 命中第二可见行。
- 阻塞：无。
- 遗留（非阻塞）：真机滚动后的键位重排未实测（用户当前列表只有 7 行，一屏放得下）；由可见窗口纯逻辑单测、面板上报测试与离屏渲染覆盖。
- 下一步：审阅 → 需要时合并进 develop（未授权前不执行）。

## 交接摘要

### 目标 / 边界

见 `spec.md`（本目录）。用户两项决定：↑/↓ 移动高亮 + Return 跳转；跳转成功后向对话框再按一次 Return 完成选择（已知晓保存对话框里等同“存储”）。OUT：不改第一个 Return 的安全检查、不装监听、不改持久化、不加依赖/网络/entitlement。

### 关键决定

1. 可见窗口由视图测量（行矩形 + 一屏封顶高度），`QuickKeys.onScreen` 纯逻辑挑选；模型只存结果。
2. `listReveal` 只由 ↑/↓ 推动，快捷键不改它，所以快捷键永不滚动列表。
3. 第二下 Return 是追加：第一下成功后，等焦点离开 Go to Folder、对话框仍在最前、焦点仍在对话框内部才按；等不到就不按。

### 验证命令与证据

```bash
DEVELOPER_DIR=/Applications/Xcode-15.2.app/Contents/Developer \
  /Applications/Xcode-15.2.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift test
SIGN_IDENTITY="WorkBuddy Switch Local Development" scripts/build-app.sh
```

- 红绿对照：去掉第二下 Return → JumperTests 5 例失败；快捷路径改回 `list.cycle` → 可见行键位 3 条断言失败；列表高亮关掉 → 离屏渲染测试失败。
- 真机 smoke 与清理见 `docs/receipts/2026-12-15-fft-panel-visible-row-keys.md`。

### 授权边界

内容批准：本会话 Intake 复述确认 + 两项选择。Git：按用户长期规则提交到当前 feature 分支；合并、推送、删分支需另行明确授权。
