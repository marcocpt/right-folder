# 规格（mini-spec）：列表可见行键位、高亮与二次 Return

- Feature: F-visible-keys
- 工作流: feature-fast-track（fft；先跑通再补齐）
- 批准依据: 用户 Intake 一次复述确认 + 两项选择（↑/↓ 移动高亮 + Return 跳转；跳转成功后再按一次 Return 完成选择）
- 状态: approved（用户明确要求，速通阶段不再重问）

## 1. 目标与问题

面板列表能滚动，但 ⌃A–⌃L 仍按“整个列表从头数”的前九个可跳文件夹分配键位。滚到下面以后，键位指着屏幕外的行，按下去像是乱跳；普通列表没有高亮行，Return 在没搜索时什么都不做。用户还希望选完文件夹后，对话框里的“选择文件夹”这一步也自动完成，而不是再点一次“存储/打开”。

## 2. IN / OUT

**IN**

- 普通列表（Finder / 收藏 / 最近）也有高亮行：默认第一可见行；↑/↓ 移动高亮（移出屏幕时列表滚动跟随）；Return 跳到高亮行。
- ⌃A–⌃L 对应**当前可见**的可跳行：列表滚动后键位跟着可见窗口重新分配；按下快捷键只跳转，**不滚动列表**。
- 按快捷键时先把高亮落到那一行，再立即跳转。
- 跳进目标文件夹后，等 “前往文件夹” 收起、键盘回到对话框内部，再向对话框按一次 Return 完成选择：保存对话框里等同“存储”，打开对话框里等同“打开”。判断不了键盘在对话框里就不按。
- 新的对话框重置高亮；跳转后的行保持高亮（如果它还在列表里）。

**OUT**

- 不改 `Jumper` / `GoTo` 的按键路径与第一个 Return 的安全检查（只在成功后追加第二下）。
- 不装键盘监听、不注册常驻全局快捷键。
- 不改持久化格式、不引入依赖、不联网、不加 entitlement。
- 不改搜索/路径结果的键位与交互（它们本来就在一屏之内）。

## 3. 可验证验收条件（AC）

| ID | 条件 | 验证 |
|---|---|---|
| AC-1 | 普通列表默认高亮第一可见行；↑/↓ 移动；Return 跳高亮行 | `PathModeTests`（选择、Return、重置） |
| AC-2 | ⌃A–⌃L 对应可见行；滚动窗口变化后键位重排；按下不滚动列表 | `QuickKeysTests`（可见窗口纯逻辑）、`PathModeTests`（可见路径键位）、`SearchViewTests`（面板上报可见行） |
| AC-3 | 快捷键跳转时先把高亮落到该行 | `PathModeTests.testAQuickKeyHighlightsTheRowItPicksWithoutScrolling` |
| AC-4 | 跳转成功后向对话框再按一次 Return，且只在键盘回到对话框内部时按 | `JumperTests`（默认两下、字段未收起一下、对话框消失一下、键盘在对话框外一下、可关闭） |
| AC-5 | 列表高亮可见 | `SearchViewTests.testTheListHighlightsTheChosenRow`（离屏渲染差异） |
| AC-6 | 真机：↑↓ 选行 → Return 跳转 → 对话框进入目标文件夹并完成选择 | 真实应用 smoke（TextEdit 保存对话框） |
| AC-7 | 隐私红线仍可通过 CI：无键盘监听、无新增网络/文件/子进程 | 本地跑 `ci.yml` 三组正则 |

## 4. 关键设计决定

1. **可见窗口由视图测量、模型消费**：列表行用 `GeometryReader` 上报滚动坐标系里的矩形，`QuickKeys.onScreen` 用视口高度（一屏九行的封顶值）算出可见路径；模型只存结果并保证等值不重复发布。
2. **键位与滚动解耦**：`listReveal` 只在 ↑/↓ 真正移动高亮时自增，视图据此 `scrollTo`；快捷键不改它，因此永远不会滚动列表。
3. **第二个 Return 是“追加的一步”**：第一个 Return 的识别与安全检查原样保留；第二下只在前者成功、焦点离开 Go to Folder、且焦点仍在对话框内部时发送，超时就少按一下。
4. **纯逻辑在 FolderCore**：`QuickKeys.onScreen` 可完全单测，不碰屏幕。

## 5. 验证命令与预期

```bash
DEVELOPER_DIR=/Applications/Xcode-15.2.app/Contents/Developer \
  /Applications/Xcode-15.2.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift test
# 预期：全绿（248 例，新增 17 例）

SIGN_IDENTITY="WorkBuddy Switch Local Development" scripts/build-app.sh
```

真机 smoke：TextEdit 保存对话框 → 面板出现 → ↓×2 把高亮移到第三行 → Return → 保存文件落在第三行的文件夹；另一轮用 ⌃S 选中第二可见行，文件落在第二行文件夹。

## 6. 影响面

- 修改：`Sources/FolderCore/{Jumper,GoTo,QuickKeys}.swift`、`Sources/RightFolder/{FolderModel,JumpPanel}.swift`。
- 测试：`Tests/FolderCoreTests/{JumperTests,QuickKeysTests}.swift`、`Tests/RightFolderTests/{PathModeTests,SearchViewTests}.swift`。
- 文档：`README.md`、`SECURITY.md`、`CHANGELOG.md`、`docs/usage-guide.html`、`docs/index.html`。
- 回滚点：本改动在 `feature/panel-quick-keys-paths` 分支上，回退对应提交即可。

## 7. 风险

- **高**：第二下 Return 可能落到“存储/打开”。→ 只在第一下成功、焦点离开 Go to Folder、且仍在对话框内部时发送；等不到就不按；真机验证。
- 中：滚动测量依赖 SwiftUI 布局回调。→ 用纯逻辑单测 + 面板上报可见行的离屏测试 + 真机滚动的键位检查（如数据足够）。
- 中：高亮与滚动互相触发循环。→ 只在可见路径集合变化时发布；`listReveal` 与可见集合分离。
