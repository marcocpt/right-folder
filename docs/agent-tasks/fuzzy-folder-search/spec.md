# 规格（mini-spec）：面板内 z 式模糊文件夹搜索

- Feature: F-zsearch
- 工作流: feature-development（change_tier=full，文档按最小任务包）
- 批准依据: 用户在 Intake 的三项选择（面板内搜索框 / 搜索所有收藏+最近 / 模糊子序列+最近常用加权），记于 workflow state `decisions`
- 状态: approved（用户已明确需求决定，机械整理不重问）

## 1. 目标与问题

`Right Folder` 在 Open/Save 对话框旁列出 Finder 打开目录、收藏、最近，点击即跳。当收藏+最近累积到几十个、面板受 8/8 展示上限只显示一部分时，用户想直接按字母找到目标文件夹并跳过去，像 shell 的 `z` 那样。本特性在面板内加一个搜索框：输入几个字母 → 按匹配度+使用权重排序 → 列出最匹配的几个 → 选中即让对话框跳过去。

## 2. IN / OUT

**IN**
- 面板顶部（header 下方）常驻一个搜索输入框，仅在对话框面板显示时出现。
- 输入字母即时过滤；搜索范围是**全部收藏 + 全部最近**，不受面板 8/8 展示上限限制（收藏上限 30、最近上限 12，沿用现有 store）。
- 匹配：大小写/变音不敏感的**子序列**匹配，匹配名字、位置描述、或路径（含 `~` 缩写）。
- 排序：匹配质量（连续、词首、名字命中优先）为主；叠加使用权重（最近列表越靠前越高、收藏加权），即 z 的 "frecency" 近似。
- 只列出最匹配的若干条（默认 6，可常量化），复用现有行样式（图标/名字/位置/可用性/pin）。
- 点击或用键盘（↑↓ + Return）选中结果 → 走现有 `FolderModel.jump(to:)` 同一条跳转路径；Esc 收起面板并把键盘还给对话框（2026-12-13 由用户裁决修订：原为"清空搜索回到普通列表"，改为关闭面板，⌃⌥J 可召回）。
- 不可跳转（missing/disconnected/offLimits）的结果可显示但禁用，跳转被现有 guard 拒绝。

**OUT**
- 不改 Finder 目录作为搜索源（范围只含收藏+最近，按用户选择）。
- 不新增常驻键盘监听、不注册对话框关闭后仍生效的全局快捷键（CONTRIBUTING 红线）。
- 不引入依赖、联网、entitlement。
- 不改持久化格式（收藏/最近沿用现有 Codable store）。
- 不新增文件索引遍历、不读取文件夹内容。
- 不改 `Jumper`/`GoTo` 的按键与安全检查逻辑（仅复用）。

## 3. 可验证验收条件（AC）

| ID | 条件 | 验证 |
|---|---|---|
| AC-1 | 输入子序列字母能命中收藏/最近；非子序列不命中；大小写与变音不敏感 | `FolderSearchTests` 单元测试 |
| AC-2 | 排序：名字命中 > 位置/路径命中；连续/词首命中 > 分散命中；同等匹配下最近更靠前、收藏加权 | `FolderSearchTests` 单元测试 |
| AC-3 | 搜索覆盖全部收藏+最近，不受面板 8/8 上限限制 | `FolderSearchTests` + `ModelTests` |
| AC-4 | 结果上限 6 条且顺序确定（同分按稳定次序） | `FolderSearchTests` |
| AC-5 | 面板出现即有光标在搜索框；输入即时过滤；清空恢复普通分组列表；无对话框时不显示 | `JumpPanel`/`JumpView` 视图测试 + `PanelKeyboardTests` + 截图 |
| AC-6 | 点击结果或 Return 选中项调用现有 jump；Esc 收起面板并归还键盘（⌃⌥J 召回）；不可跳转项禁用 | `ModelTests`（记录 jump）+ `PanelKeyboardTests` |
| AC-7 | 搜索取焦点不破坏跳转安全：跳转前把键盘交还对话框，沿用 `dialogIsFront()` 检查；无常驻监听 | 真机 AX 冒烟 smoke + 源码审查 |
| AC-8 | 换对话框时搜索状态重置；对话关闭清空 | `ModelTests` |

## 4. 关键设计决定

1. **纯逻辑放 FolderCore**：新增 `FolderSearch`（子序列打分 + frecency 权重 + 取 TopN）与 `FolderList` 的全量候选构建，全部纯函数/值类型，可在 `FolderCoreTests` 用假数据完整测试，不碰屏幕与键盘。
2. **模型驱动**：`FolderModel` 增加 `searchText`、`searchResults`、`searching` 状态与方法；UI 只读模型状态。选中结果调用现有 `jump(to:)`，避免第二条跳转路径。
3. **焦点交接是安全关键**：面板始终 `canBecomeKey = true`，靠 `becomesKeyOnlyIfNeeded` 保证只有面板出现时和点击输入框时才接管键盘（2026-12-13 修订：原设计是"平时不可成 key、搜索时才可"，改为出现即接管）。Escape 或选中结果后、真正 jump 前，先把键盘交还对话框 app，再走 `Jumper`（其开头 `dialogIsFront()` 是既有安全闸）。不新增后台键盘监控。
4. **范围不含 Finder 目录**：按用户选择，只搜收藏+最近（它们正是"常用"集合，符合 z 的语义）。

## 5. 验证命令与预期

```bash
# 使用 Xcode 15.2 工具链（默认 swift 5.7.1 不满足 5.9）
DEVELOPER_DIR=/Applications/Xcode-15.2.app/Contents/Developer \
  /Applications/Xcode-15.2.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift test
# 预期：全绿，新增 FolderSearchTests / 搜索相关 ModelTests / 视图测试通过
```

真机 smoke（AX 已授权）：打开 TextEdit Open 对话框 → 面板搜索框输入 `lab` → 结果出现 `Lab Notes` → Return → 对话框跳到该目录。截图存 `docs/screenshot-search.png`（如可行）。

## 6. 影响面

- 新增：`Sources/FolderCore/FolderSearch.swift`、`Tests/FolderCoreTests/SearchTests.swift`、`Tests/RightFolderTests/SearchTests.swift`（视图/焦点）。
- 修改：`Sources/FolderCore/FolderList.swift`（全量候选）、`Sources/RightFolder/FolderModel.swift`、`Sources/RightFolder/JumpPanel.swift`、`Sources/RightFolder/AppDelegate.swift`（焦点交接接线）。
- 用户文档：`README.md`（新快捷键/搜索用法）、`SECURITY.md`（说明搜索框是用户主动聚焦的输入，不是键盘监控）。
- 回滚点：本特性全在独立分支，回滚即丢弃该分支提交。

## 7. 风险

- **高**：面板取焦点与交还的时序，稍有差错会让 `dialogIsFront()` 失败或 `Return` 落到错误字段（上次 bugfix 同类风险）。→ 用真机 AX smoke 验证；复用既有安全检查；不绕过 `Jumper`。
- 中：子序列打分调参影响排序观感 → 用表驱动单测固定预期。
