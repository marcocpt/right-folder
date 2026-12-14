# 参与贡献

谢谢帮忙！bug 报告、想法和 pull request 都欢迎。

## 报告一个它没认出来的对话框

如果某个应用的打开／保存对话框没有出现面板，或者点文件夹对话框不动，请[开一个 bug 报告](https://github.com/stanczykwyatt/right-folder/issues/new?template=bug.yml)，写上应用名和版本、你的 macOS 版本、以及那个对话框是 sheet 还是独立窗口。请不要贴出你的文件夹路径：描述一下就行，比如“网络共享上的一个文件夹”或“iCloud 云盘里名字带重音的文件夹”。

对没认出来的对话框，最有用的信息是辅助功能对它的描述。对话框打开时，用辅助功能检查器（Accessibility Inspector，随 Xcode 提供，在 Xcode → Open Developer Tool 里）可以看到窗口的 **Role**、**Subrole** 和 **Identifier**。Right Folder 只看这三样。

## 开始

需要 macOS 14 或更高，以及 Swift 6（Xcode 16 或命令行工具）。

```bash
swift test                # 跑测试
scripts/build-app.sh      # 构建 "Right Folder.app" 到 ./build
open "build/Right Folder.app"
```

把对话框和其他窗口区分开、清洗并命名文件夹路径、最近与收藏、面板列什么和按什么顺序列、面板摆在对话框哪一侧、一次跳转的各个步骤，以及所有文案，都在 `Sources/FolderCore`，测试在 `Tests/FolderCoreTests`。这些测试用的是按辅助功能报告的形状构造的窗口数据（包括从真实但从未显示的打开／保存面板里读到的 role、subrole 和 identifier）、虚构的文件夹和卷，以及一个把跳转各种失败方式都演一遍的虚构对话框。改动“怎么认出对话框”的逻辑属于 `Dialogs.swift`，要配一个描述窗口的测试。

状态栏应用、面板、菜单和窗口在 `Sources/RightFolder`，用虚构的文件夹和对话框、以及从不显示的窗口在 `Tests/RightFolderTests` 里测试。`Navigator.swift` 是唯一会发送按键或改动别的应用的文件。任何测试都不发按键、不打开对话框、不读你的 Finder 窗口、也不把任何东西放到屏幕上。

重新生成图：`swift scripts/make-icon.swift`、`swift scripts/make-art.swift`，截图用 `SCREENSHOT_DIR=docs swift test --filter Window`。

## 底线

- **永不联网。** 加网络、埋点或更新检查的 pull request 不会合并。
- **只要文件夹路径。** 绝不列文件夹内容、不打开文件、不读窗口里超出 role/subrole/identifier 之外的东西——那三样只是用来判断“这是对话框”。
- **绝不看你输入的内容。** 不用事件监听、键盘监控，也不注册在没有对话框时仍然生效的全局快捷键。
- **按键只送到对话框所属的应用，** Return 只送给“前往文件夹”输入框。
- **最小权限。** 不加 entitlement，除非有非常好的理由，否则不申请新权限。
- **不加新依赖**，除非有非常好的理由。目前一个依赖都没有，这让它容易审计。
- **只用虚构的文件夹**出现在截图、图、测试和 bug 报告里。
- 开 pull request 之前跑 `swift test`；改 `FolderCore` 要补测试。
- 提交要小，信息一句话说清改了什么、为什么。

## 安全问题

请不要为漏洞开公开 issue，见 [SECURITY.md](SECURITY.md)。
