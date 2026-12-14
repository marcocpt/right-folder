# 完成回执 — fft-panel-quick-keys-and-path-input

- **状态**: completed（速通 + 补齐完成；已授权提交并推送 feature 分支，未合并 develop）
- **完成时间**: 2026-12-14
- **工作流**: feature-fast-track (fft)
- **分支**: `feature/panel-quick-keys-paths`（worktree `~/work/Folder/right-folder-quick-keys`）

## 需求

1. 目录列表支持 ⌃A、⌃S、⌃D… 快速选择。
2. 搜索框以 `/` 或 `~` 打头时按路径处理，Tab 自动补全。
3. 列表一屏显示 9 项，超出滚动。
4. 选择后的路径自动加入 zoxide 的历史。

Intake 一次对齐后的两项决定：装了 zoxide 就双写（应用内 frecent + zoxide），没装则提示 2 秒、只写内部；列表一屏 9 项。

## 改了什么

| 文件 | 内容 |
|---|---|
| `Sources/FolderCore/QuickKeys.swift`（新） | 主行键位 `a s d f g h j k l`，`assign(to:)` 给前九条路径发键，`label(_:)` 输出“⌃A”。 |
| `Sources/FolderCore/PathInput.swift`（新） | `PathInput` 把输入拆成“要列的目录 + 名字前缀”（`~` 展开、结尾斜杠表示列该目录）；`PathCompletion.suggestions` 列出匹配子目录（只目录、隐藏项需 `.`、Finder 排序、排除不可跳）；`DirectoryListing` 把磁盘挡在协议后面。 |
| `Sources/FolderCore/FolderList.swift` | Finder/最近上限改为 9（`QuickKeys.count`）；`FolderEntry` 补公开 init；新增 `availability(knownFolder:context:)`，对刚列出的目录不再二次 stat。 |
| `Sources/FolderCore/Zoxide.swift`（新） | `ZoxideRecording` 协议与 `NoZoxide`。 |
| `Sources/RightFolder/Zoxide.swift`（新） | `LiveZoxide`：在常见安装位置找 zoxide，后台线程执行 `zoxide add <路径>`。 |
| `Sources/RightFolder/FolderSystem.swift` | 协议加 `listing`；`LiveListing` 用 `contentsOfDirectory` 读一层目录名——应用里唯一的目录列举，且在唯一允许碰文件系统的文件里。 |
| `Sources/RightFolder/FolderModel.swift` | `SearchMode`（frecent/path）、`pathQuery`、`pathResults`、`rowCount`、`quickPaths`/`quickKeys`、`tabComplete(backwards:)`、`quickJump(_:)`、按路径构造 entry（任意路径可跳）、`recordZoxide` + 2 秒提示、跳转成功先记账再判 `generation`。 |
| `Sources/RightFolder/JumpPanel.swift` | 行上键位、统一行构造、九行视口、路径模式的标题/空态/页脚、Tab/⇧Tab/⌃A…⌃L、`QuickKeyTextView` 作为 field editor（不装监听）、占位文案。 |
| `Sources/RightFolder/AppDelegate.swift` | 接 `LiveZoxide()` 与面板快选回调。 |
| `.github/workflows/ci.yml` | 三处逐文件窄例外：`Process` 仅 `Zoxide.swift`（一次、`"add"`）、`contentsOfDirectory` 仅 `FolderSystem.swift`（一次）、原有的 seed 文件读取仅 `FolderModel.swift`；跨行拼接检查改为逐文件，例外同样生效。 |
| `README.md` / `SECURITY.md` / `CHANGELOG.md` / `CONTRIBUTING.md` / `AGENTS.md` | 全文中文化，并把新能力与两处边界如实写进去。 |

## 证据

- **`swift test`**：231 例，0 失败。新增 `PathInputTests`、`PathCompletionTests`、`QuickKeysTests`、`PathModeTests`（路径模式、Tab/⇧Tab、Return 跳完整路径、快选、zoxide、2 秒提示、换代仍记账）、`LiveListingTests`（真实磁盘）。
- **真实应用**（固定证书 `WorkBuddy Switch Local Development` 签名，从 `build/Right Folder.app` 启动），配 TextEdit 真实保存对话框：
  - 输入 `/Users/dengdeng/` 列出真实目录，9 行 + 滚动条，行上 ⌃A…⌃L；
  - Tab 补全 `/Users/dengdeng/,tmp-fixtures/`；⇧Tab 退回 `/Users/dengdeng/`；
  - ⌃S 把对话框“位置”切到 `ac01`，再 ⌃A 切到 `work`；
  - Return 跳到 `ac01` 后，`zoxide query -l` 里出现 `/Users/dengdeng/ac01`。
- **CI 源码检查**本地跑过（NETWORK / INPUT / FILES 三组正则 + 跨行拼接），零命中。

## 授权与交付

- 已获授权：本分支上提交、`git push myfork feature/panel-quick-keys-paths`。
- 未获授权：合并进 develop、推送 develop、删分支。
- `.workbuddy-ai/` 与 `build/` 不进入提交。

## 两处偏离 CONTRIBUTING 底线的说明（合并前请看）

1. **会读一个文件夹里的名字**——仅当你正在搜索框里打路径时，用来列出与补全，且不保存（原承诺：从不看文件夹里面）。
2. **会启动一个程序**——跳转后执行 `zoxide add`（原承诺：从不启动程序）。没装 zoxide 时什么也不启动，只提示一次。

这两点是需求本身要求的，已在 README / SECURITY 写明，并在 CI 里各自钉死在一个文件。若这两条承诺要保持绝对，对应功能只能去掉：路径补全不可能不读目录，zoxide 不可能不运行。
