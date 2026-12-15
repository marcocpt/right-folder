# 规格（mini-spec）：列表九槽位键位、高亮与二次 Return

- Feature: F-visible-keys
- 工作流: feature-fast-track（fft；先跑通再补齐）
- 批准依据: 用户 Intake 复述确认 + 两项选择（↑/↓ 移动高亮 + Return 跳转；跳转成功后再按一次 Return 完成选择）
- 2026-12-15 复核修订: 用户指出“键位跟着行滚”不对，要求 Alfred 式固定九槽位、整行滚动；三项确认（复述准确、滚轮一次整行吸附、↑↓ 贴边只滚一行）
- 状态: approved（修订后按此实现）

## 1. 目标与问题

面板一屏最多九行，更长的列表要滚动。快捷键应当像启动器一样固定在屏幕槽位上：第一可见行永远配 ⌃A，第二行配 ⌃S……滚动时行换内容、键不动；列表按整行滚动，不出现半行。↑/↓ 把高亮移出可见区时，列表按整行跟随，让高亮始终完整可见。另外，选完文件夹后，对话框里的“选择文件夹”这一步也要自动完成，而不是再点一次“存储/打开”。

## 2. IN / OUT

**IN**

- 一屏最多九个槽位（Finder / 收藏 / 最近合成一个平铺列表，行数 = min(总行数, 9)）。
- 右侧九个快捷键固定在屏幕槽位上：第一可见行 = ⌃A，第二行 = ⌃S，第九行 = ⌃L；滚动时行换内容，键位标签不移动。
- 滚轮/触控板按整行滚动（一次一行，吸附对齐），列表不会停在半行；滚动后顶部第一行就是 ⌃A 那一行。
- 新对话框、对话框关闭、Esc 收起后再回来：列表回到顶部，高亮第一行。
- ↑/↓ 移动高亮，跳过不能跳转的行；高亮要移出可见区时列表按整行跟随（最少一行）：移出底部→列表上移一行，移出顶部→列表下移一行；高亮在可见区内时列表不动。
- 高亮默认是第一可见行；按快捷键先把高亮落到该槽位的行，再立即跳转。
- ⌃A–⌃L 按下只跳转，**不滚动列表**。
- 跳进目标文件夹后，等 “前往文件夹” 收起、键盘回到对话框内部，再向对话框按一次 Return 完成选择：保存对话框里等同“存储”，打开对话框里等同“打开”。判断不了键盘在对话框里就不按。
- 不能跳转的收藏夹仍占自己的槽位，该槽位的键不可用，不顺延给下一行。

**OUT**

- 不改搜索/路径结果的键位与交互（它们本来就在一屏之内，仍是行内标签 + 自己的滚动）。
- 不改 `Jumper` / `GoTo` 的按键路径与第一个 Return 的安全检查（只在成功后追加第二下）。
- 不装键盘监听、不注册常驻全局快捷键。
- 不改持久化格式、不引入依赖、不联网、不加 entitlement。

## 3. 可验证验收条件（AC）

| ID | 条件 | 验证 |
|---|---|---|
| AC-1 | 一屏九个槽位；第一可见行永远 ⌃A；滚动后键位不动、行换内容 | `PathModeTests`（键位/滚动/夹取）、`SearchViewTests`（滚动重绘） |
| AC-2 | 滚轮/触控板整行滚动，不出现半行；到达两端停住 | `PathModeTests`（按行滚动、两端、缩短列表夹回）、真机滚轮 |
| AC-3 | ↑/↓ 移动高亮；越界只滚一行；高亮始终在可见窗口内 | `PathModeTests`（↑↓、贴边滚动、跳过灰行） |
| AC-4 | Return 跳高亮行；快捷键只跳转不滚动列表；新对话框回顶部 | `PathModeTests` |
| AC-5 | 跳转成功后向对话框再按一次 Return，且只在键盘回到对话框内部时按 | `JumperTests`（默认两下、字段未收起一下、对话框消失一下、键盘在对话框外一下、可关闭） |
| AC-6 | 列表高亮可见 | `SearchViewTests.testTheListHighlightsTheChosenRow`（离屏渲染差异） |
| AC-7 | 真机：滚轮上下、固定键位、↓ 越界、Return/⌃S 落点、sheet 键盘 | 真实应用 smoke（TextEdit 保存 sheet） |
| AC-8 | 隐私红线仍可通过 CI：无键盘监听、无新增网络/文件/子进程 | 本地跑 `ci.yml` 三组正则与跨行拼接 |

## 4. 关键设计决定

1. **槽位在模型里**：`listTopRow` 是窗口第一行的下标，`visibleListRows` 按 `QuickKeys.count` 截取；视图只画这些槽位，所以键位标签天然不随滚动移动，也没有半行。
2. **滚动整行、由宿主视图捕获**：面板列表不再用 `ScrollView`；`ClickThroughHostingView.scrollWheel` 把滚轮/触控板的位移累积成整行，调用 `scrollList(byRows:)`。搜索结果的 `ScrollView` 自己消费滚动，不受影响。
3. **↑/↓ 贴边跟随**：高亮在 `list.all` 上移动并跳过不能跳转的行；`revealListRow` 只在越界时把窗口挪一行，所以高亮始终完整可见，列表动得最少。
4. **滚动让出高亮**：手动滚动后 `listSelection` 清空，第一可见行成为选中行，Return 落到看得见的第一行，不会指向屏幕外；快捷键不改 `listTopRow`，因此永不滚动列表。

## 5. 验证命令与预期

```bash
DEVELOPER_DIR=/Applications/Xcode-15.2.app/Contents/Developer \
  /Applications/Xcode-15.2.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift test
# 预期：全绿（250 例）

SIGN_IDENTITY="WorkBuddy Switch Local Development" scripts/build-app.sh
```

真机 smoke：TextEdit 新建文稿 → ⌘S（sheet）→ 面板出现并拿到键盘 → 滚轮下 2 行、上 1 行 → 顶部对齐且键位不动 → ↓×9 → 列表只滚一行、高亮在最后一行 → Return 完成保存，文件落在高亮行；另一轮滚动后按 ⌃S，文件落在第二槽位。

## 6. 影响面

- 修改：`Sources/RightFolder/{FolderModel,JumpPanel}.swift`、`Sources/FolderCore/QuickKeys.swift`（删除 `onScreen`）。
- 测试：`Tests/FolderCoreTests/QuickKeysTests.swift`、`Tests/RightFolderTests/{PathModeTests,SearchViewTests}.swift`。
- 文档：`README.md`、`CHANGELOG.md`、`docs/usage-guide.html`、`docs/index.html`、本任务包与回执。
- 回滚点：本改动在 `feature/panel-quick-keys-paths` 分支上，回退对应提交即可。

## 7. 风险

- **中**：滚轮方向与触控板加速因设备而异。→ 精确滚动按 40pt 累积成行，非精确滚轮每档一行；真机上下各验证一次。
- **中**：固定槽位与分区标题不兼容（标题会挤动行位置），列表因此改为平铺、无分区标题；收藏仍用 pin 图标区分。若以后要保留分组，需要另设计固定高度的组头。
- **高**：第二下 Return 可能落到“存储/打开”。→ 只在第一下成功、焦点离开 Go to Folder、且仍在对话框内部时发送；等不到就不按；真机验证。
