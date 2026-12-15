# 规格（mini-spec）：⌘ 只跳不选

- Feature: F-jump-only
- 工作流: feature-fast-track（fft）
- 批准依据: 用户要求「cmd+回车、cmd+control+字母时不执行最后一步回车」，并确认「只跳不选之后面板不显示」；范围只加 ⌘↩ 与 ⌘⌃A…⌃L 两个入口
- 状态: approved

## 1. 目标与问题

现在任何跳转都会在到达目标文件夹、键盘回到对话框内部后，再按一次 Return 完成选择——在保存对话框里等同于点「存储」。有时只想把对话框带到那个文件夹看看，不想被替你确认。另外，跳完后面板会重新出现并把键盘拿回搜索框，这时想手动按回车完成选择会先落到面板上，绕一圈。

## 2. IN / OUT

**IN**

- `⌘↩`（在面板搜索框/列表里提交）：跳到目标文件夹，**不**补最后那一下回车。
- `⌘⌃A…⌃L`：快选到槽位对应的文件夹，同样**不**补最后那一下回车。
- 只跳不选成功之后：面板收起，键盘留在对话框；之后直接按 `↩` 就是对话框自己的默认按钮（存储／打开）。
- 只跳不选收起后按 `⌃⌥J` 只把面板叫回来，不跳转、不完成选择；面板回来后再次 `⌃⌥J` 才逐步跳。Esc 收起后的 `⌃⌥J` 行为不变（带回面板并跳到下一个）。
- 面板收起状态按对话框身份记住：Go to Folder 打开/关闭期间 watcher 短暂丢失再找回同一个对话框时，不把面板带回来；下一个新对话框、或 `⌃⌥J`，照常把面板带回来。
- 不带 ⌘ 的 `↩`、`⌃A…⌃L`、点击行、`⌃⌥J` 行为不变（跳 + 完成选择）。
- 只跳不选同样写入应用内 frecent 历史与 zoxide。

**OUT**

- 不改 `Jumper` 的按键顺序与安全检查（只复用既有的 `completesSelection` 参数）。
- 不装键盘监听、不加全局快捷键。
- 不做 `⌘+点击行`、`⌃⌥⌘J`（用户确认只做两个入口）。
- 不改对话框识别逻辑，只让「同一个对话框被短暂丢失又找回」不重新计数。

## 3. 可验证验收条件（AC）

| ID | 条件 | 验证 |
|---|---|---|
| AC-1 | ⌘↩ 提交只跳不选（jumper 收到 completes=false），面板收起 | `JumpOnlyTests.testCommandReturnOnlyGoesToTheFolder` |
| AC-2 | ⌘⌃A…⌃L 只跳不选，面板收起 | `JumpOnlyTests.testACommandQuickKeyOnlyGoesToTheFolder` |
| AC-3 | 键位解析：⌃+字母=快选且完成；再加 ⌘=只跳不选；带 ⌥ 不算 | `JumpOnlyTests.testControlAndALetterIsAQuickKeyThatAlsoChooses` 等 5 例 |
| AC-4 | 不带 ⌘ 的 ↩、⌃A…⌃L 仍完成选择，面板保留 | `JumpOnlyTests.testPlainReturnStillChooses`、`testAPlainQuickKeyStillChooses` |
| AC-5 | 只跳不选后面板保持收起：同一对话框找回不带回来；新对话框/`⌃⌥J` 带回来 | `JumpOnlyTests`、`PanelKeyboardTests.testTheSameDialogFoundAgainKeepsThePanelAway` |
| AC-6 | 只跳不选失败时面板不收起，显示错误 | `JumpOnlyTests.testAFailedJumpOnlyLeavesThePanelUpWithItsMessage` |
| AC-7 | 快选/⌘只跳不选/搜索回车都写入 zoxide | `JumpOnlyTests` 三例 |
| AC-8 | 真机：⌘⌃S 后对话框「位置」到目标文件夹、面板消失、无文件保存；再按 ↩ 完成保存 | 真机 smoke |

## 4. 关键设计决定

1. **键位解析放 FolderCore**：`QuickKeys.press(typed:control:command:option:)` 纯函数，返回 `QuickPress(letter, completes)`；AppKit 只负责把 `NSEvent` 翻译成这四个参数。
2. **面板收起记在模型里**：`dismissedForDialog` 记住是给哪个对话框 id 收起的；`dialogOpened` 用它决定是否保持收起。`AppDelegate.dialogChanged` 用 `lastDialog ?? lastKnownDialog` 判断是否新对话框，Go to Folder 造成的短暂丢失不会换 id。
3. **只跳不选也记账**：在 `jump(to:completes:)` 的 `.done` 分支里照常 `recordUsage` + `recordZoxide`，与是否完成选择无关。
4. **⌘↩ 在 field editor 里截获**：与 ⌃A…⌃L 同一处（`QuickKeyTextView.keyDown`），不依赖 AppKit 把 ⌘Return 映射成哪个 selector。

## 5. 验证命令与预期

```bash
DEVELOPER_DIR=/Applications/Xcode-15.2.app/Contents/Developer \
  /Applications/Xcode-15.2.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift test
# 预期：271 例全绿
```

## 6. 影响面

- `Sources/FolderCore/QuickKeys.swift`（`QuickPress` + `press`）
- `Sources/RightFolder/FolderModel.swift`（`jumper` 双参、`jump/quickJump/chooseSearchResult` 加 `completes`、`dismissedForDialog`）
- `Sources/RightFolder/JumpPanel.swift`（`Key` 带 `completes`、`QuickKeyTextView` 截获 ⌘↩、`JumpWindow`/`JumpView`/控制器接线）
- `Sources/RightFolder/AppDelegate.swift`（jumper 闭包、`submit`/`quick` 闭包、`lastKnownDialog`）
- 测试：`Tests/RightFolderTests/JumpOnlyTests.swift`（新）、`Support.swift`、`SearchModelTests.swift`、`PanelKeyboardTests.swift`
- 文档：README、SECURITY、CHANGELOG、usage-guide.html

## 7. 风险

- **高**：面板收起状态被 watcher 的短暂丢失事件覆盖 → 用对话框 id 绑定 + AppDelegate 保留 `lastKnownDialog`，并有测试覆盖。
- 中：⌘↩ 被 AppKit 当作别的东西吞掉 → 在 field editor 的 `keyDown` 截获，真机验证。
