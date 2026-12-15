# 持久任务入口：panel-quick-keys-paths（面板快捷选择、路径输入与 zoxide 回写）

## 看板

- 任务：目录列表加 ⌃A–⌃L 快速选择；搜索框以 `/` `~` 打头输入路径、Tab 补全；列表一屏 9 行、超出滚动；跳转路径回写 zoxide。
- 状态：completed（速通 + 补齐完成；已授权 commit 与推送 feature 分支，不合并 develop）
- 分支/worktree：`feature/panel-quick-keys-paths` @ `~/work/Folder/right-folder-quick-keys`（base=develop 6637470，已并入 develop 的文档提交）
- 实际结果：四项需求全部落地。`swift test` 231/231 全绿（新增 48 例），真实应用（固定证书签名）里 Tab / ⇧Tab / ⌃S / Return 全部跑通，`zoxide query -l` 出现跳转路径。
- 阻塞：无。
- 遗留（非阻塞）：无。`docs/index.html` 首页已中文化（`usage-guide.html` 本就是中文），仓库文档全部为中文。
- 下一步：审阅分支 → 需要时合并进 develop（未授权前不执行）。另一台机器上的安装测试清单见回执末尾。

## 交接摘要

### 目标 / 边界

见 `spec.md`（本目录）。四项需求 + 两项用户选择（zoxide 双写、一屏 9 项）。OUT：不改 Jumper/GoTo 安全逻辑、不装键盘监听、不引入依赖/联网/entitlement、不改持久化格式、不做递归索引。

### 关键决定

1. 纯逻辑（键位、路径解析、补全）全在 `FolderCore`，可完全单测。
2. 磁盘列举只在 `FolderSystem.swift`（`LiveListing`），子进程只在 `Zoxide.swift`（`LiveZoxide`）；CI 各给一处逐文件例外。
3. 快捷键走自定义 field editor（`QuickKeyTextView`），不装任何事件监听——这是为了不撞 CONTRIBUTING 的红线。
4. 跳转成功先记账再判 `generation`，修掉“换代即丢结果”的老问题。

### 有效批准范围

- 内容批准：`spec.md`（Intake 复述确认 + 两项选择）。
- Git 授权：已授予 commit + push feature 分支；**不包含合并 develop、不包含推送 develop**。
- 签名要求：所有构建用固定证书 `WorkBuddy Switch Local Development`，禁止 ad-hoc。

### 验证命令与证据

```bash
DEVELOPER_DIR=/Applications/Xcode-15.2.app/Contents/Developer \
  /Applications/Xcode-15.2.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift test
SIGN_IDENTITY="WorkBuddy Switch Local Development" scripts/build-app.sh
```

真实应用证据：输入 `/Users/dengdeng/` 列出真实目录（9 行 + 滚动条）；Tab 补到 `,tmp-fixtures/`；⇧Tab 回上一层；⌃S 把保存对话框“位置”切到 `ac01`；Return 跳到 `ac01` 后 `zoxide query -l` 含该路径。回执见 `docs/receipts/2026-12-14-fft-panel-quick-keys-and-path-input.md`。

### 授权边界

内容批准 ≠ Git 授权。本次 Git 动作仅限：本分支上的 commit，以及 `git push myfork feature/panel-quick-keys-paths`。

## 后续：可见行键位、列表高亮与二次 Return（2026-12-15，fft 速通）

- 入口：用户要求“回车/快捷键直接选中高亮行并自动完成文件夹选择”“列表滚动时快捷键对应可见单元格位置、不滚动列表”。
- 用户两项决定：普通列表 ↑/↓ 移动高亮 + Return 跳转；跳转进入文件夹后再向对话框按一次 Return 完成选择（已知晓保存对话框风险）。
- 改动：`QuickKeys.onScreen`（可见行纯逻辑）、`Jumper.completesSelection` + `GoTo.closeTimeout`、`FolderModel` 的高亮/可见路径/↑↓/Return、`JumpPanel` 的滚动测量与高亮渲染。
- 验证：`swift test` 248/248（新增 17 例，三处红绿对照）；真机 TextEdit 保存对话框：↓×2 + Return 落到第三行文件夹并保存，⌃S 落到第二可见行文件夹。
- 详情：`docs/agent-tasks/panel-visible-row-keys/` 与 `docs/receipts/2026-12-15-fft-panel-visible-row-keys.md`。
