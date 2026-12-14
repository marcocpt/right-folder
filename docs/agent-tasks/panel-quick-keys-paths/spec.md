# 规格（mini-spec）：面板快捷选择、路径输入与 zoxide 回写

- Feature: F-panel-keys
- 工作流: feature-fast-track（fft；先跑通再补齐）
- 批准依据: 用户 Intake 一次复述确认 + 两项选择（装了 zoxide 就双写、没装则提示 2 秒只写内部；列表一屏 9 项、超出滚动）
- 状态: approved（用户明确要求，速通阶段不再重问）

## 1. 目标与问题

面板只能鼠标点、搜索框只能搜“收藏 + 最近 + 学过的目录”，想去的文件夹如果不在这些集合里就到不了；列表一屏放不下九个以上的项，也没有键位可用。本特性让面板可以纯键盘操作，并把“跳过的文件夹”同步给 shell 里的 `z`。

## 2. IN / OUT

**IN**

- 目录列表（Finder / 收藏 / 最近）与搜索结果，都支持 `⌃A S D F G H J K L` 对应第 1–9 行，按下即跳转；行右侧显示键位。
- 只有可跳转的行占号（灰掉的行不占号），因此键位总是对应当前能去的文件夹。
- 搜索框以 `/` 或 `~` 打头时进入路径模式：把输入当路径前缀，实时列出该目录下的子目录（只列目录；隐藏项需输入 `.`；按 Finder 习惯排序；排除废纸篓/包内部等不可跳路径）。
- `Tab` 补全高亮项并追加 `/`（保持用户输入的 `~` 形式）；`⇧Tab` 回到上一层；非路径模式下 Tab 不动作。
- `Return` 优先跳到输入中已经完整存在的路径，否则跳高亮项；路径不必在收藏或最近里。
- 面板列表一屏 9 行，超出滚动；Finder 窗口与最近各放宽到 9 项。
- 跳转成功后把路径写入 zoxide（`zoxide add <路径>`）；未安装 zoxide 时面板提示 2 秒、只写应用内部历史，且只提示一次。
- 关闭“记住最近”时，zoxide 与内部历史都不写。

**OUT**

- 不改 `Jumper` / `GoTo` 的按键与安全检查逻辑（只复用）。
- 不装键盘监听、不注册常驻全局快捷键（CONTRIBUTING 红线）。
- 不引入依赖、联网、entitlement。
- 不改持久化格式（收藏/最近/用量沿用现有 Codable store）。
- 不做文件索引或递归遍历：只读“你正在打的这一层目录”的名字。
- 不改 UI 语言（应用文案仍是英文）。

## 3. 可验证验收条件（AC）

| ID | 条件 | 验证 |
|---|---|---|
| AC-1 | ⌃A…⌃L 按面板显示顺序对应前九行；不可跳行不占号；行上显示键位；搜索结果同样生效 | `QuickKeysTests`、`PathModeTests`（键位映射/跳过灰项/搜索结果快选） |
| AC-2 | `/` 或 `~` 打头进入路径模式并实时列出子目录：只列目录、隐藏项需 `.`、Finder 排序、排除不可跳项 | `PathInputTests`、`PathCompletionTests`、`PathModeTests` |
| AC-3 | Tab 补全高亮项并加 `/`、保持 `~`；⇧Tab 上一层；非路径模式 Tab 无动作 | `PathModeTests`、`PathInputTests` |
| AC-4 | Return 优先跳完整输入路径，否则跳高亮项；不在收藏/最近的路径也能跳；不存在的路径不跳 | `PathModeTests`、`PathCompletionTests` |
| AC-5 | 一屏 9 行、超出滚动；finder/recent 上限 9 | `JumpView.visibleRows` 断言 + 真实应用截图 |
| AC-6 | 跳转成功写 zoxide；未装则 2 秒提示一次且只写内部；关闭记住最近时都不写 | `PathModeTests`（FakeZoxide）+ 真实应用 `zoxide query -l` |
| AC-7 | 跳转成功即使 watcher 认为换了对话框也要记账（修复原有 `generation` 早退） | `PathModeTests.testAJumpIsRecordedEvenIfTheDialogChangesMidway` |
| AC-8 | 隐私红线仍可被 CI 校验：无键盘监听、目录列举与子进程各限一处 | 本地跑 `ci.yml` 三组正则 + 跨行拼接检查 |

## 4. 关键设计决定

1. **纯逻辑放 FolderCore**：`QuickKeys`（键位）、`PathInput`/`PathCompletion`（路径拆分与补全）、`Zoxide` 协议，全部可单测，不碰屏幕与磁盘。
2. **磁盘边界只在一处**：`LiveListing` 放在 `FolderSystem.swift`，是应用里唯一列目录的地方；`LiveZoxide` 放在 `Zoxide.swift`，是唯一启动子进程的地方。两者在 CI 里各有逐文件例外。
3. **快捷键用自定义 field editor，不用监听**：`JumpWindow.fieldEditor(_:for:)` 返回 `QuickKeyTextView`，在面板自己的输入框里截获 ⌃A…⌃L；面板不是 key 时由 `JumpWindow.keyDown` 兜底。不装任何 local/global monitor。
4. **可跳项才占号**：`quickPaths` 取“当前可见且可跳”的路径，`QuickKeys.assign` 只给前九个，避免灰行占掉一个键。
5. **跳转记账与对话框换代解耦**：`jump(to:)` 成功后先记账（内部历史 + zoxide），失败信息才受 `generation` 约束——跳进新文件夹本身会让 watcher 认为换了对话框。
6. **路径结果不做二次 stat**：`FolderList.availability(knownFolder:context:)` 只判废纸篓/包/网络卷，不再对刚列出的目录检查存在性，避免每敲一个键都做几百次 lstat。

## 5. 验证命令与预期

```bash
DEVELOPER_DIR=/Applications/Xcode-15.2.app/Contents/Developer \
  /Applications/Xcode-15.2.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift test
# 预期：全绿（231 例，其中新增 48 例）

SIGN_IDENTITY="WorkBuddy Switch Local Development" scripts/build-app.sh
# 预期：build/Right Folder.app 构建并签名成功
```

真实应用 smoke（辅助功能已授权）：TextEdit 保存对话框 → 面板输入 `/Users/<你>/` → 列出真实目录、9 行 + 滚动 → Tab 补全 → ⇧Tab 回上一层 → ⌃S 跳转 → `zoxide query -l` 出现该路径。

## 6. 影响面

- 新增：`Sources/FolderCore/{QuickKeys,PathInput,Zoxide}.swift`、`Sources/RightFolder/Zoxide.swift`、对应测试三个文件。
- 修改：`FolderList.swift`（上限 9、`FolderEntry` 公开 init、`availability(knownFolder:)`）、`FolderSystem.swift`（`listing` + `LiveListing`）、`FolderModel.swift`（搜索模式、Tab、快选、记账）、`JumpPanel.swift`（键位、九行视口、路径结果、field editor）、`AppDelegate.swift`（接线 zoxide 与快选）、`ci.yml`（三处逐文件例外）。
- 用户文档：`README.md`、`SECURITY.md`、`CHANGELOG.md`、`CONTRIBUTING.md`、`AGENTS.md`（本仓库文档统一改为中文）。
- 回滚点：本特性全在 `feature/panel-quick-keys-paths` 分支，丢弃该分支即恢复。

## 7. 风险

- **高**：快捷键截获方式触碰“不看键盘”的红线。→ 用自定义 field editor，不加监听；CI 正则校验。
- **高**：启动子进程与读目录改变隐私承诺。→ 各限一处、只做一件事、README/SECURITY 明确写出、CI 逐文件例外。
- 中：路径模式下每键同步列目录可能卡顿 → 去掉逐项存在性检查，实测输入流畅。
- 中：SwiftUI 行高不稳定会让“一屏九行”失真 → 行高固定 38，视口按常量算。
