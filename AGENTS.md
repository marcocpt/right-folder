# AGENTS.md

给在本仓库工作的编程 agent 看的。面向人的文档优先：[README.md](README.md)、
[CONTRIBUTING.md](CONTRIBUTING.md) 和 [SECURITY.md](SECURITY.md)。`CONTRIBUTING.md` 里的底线对 agent
同样有效——不联网、只要文件夹路径、绝不看你输入的内容、按键只送到对话框所属的应用。

## 构建、测试、运行

```bash
swift test                 # 全量关卡；说“做完了”之前先跑它
scripts/build-app.sh       # 构建 "Right Folder.app" 到 ./build
open "build/Right Folder.app"
```

用**固定**证书签名，不要用 ad-hoc：

```bash
SIGN_IDENTITY="Your Local Development" scripts/build-app.sh
```

macOS 把辅助功能授权绑在代码签名上。ad-hoc 签名每次构建都换身份，于是每次都要重新授权；
固定证书能保住这份授权。

## 工作记录写在哪

- **`docs/agent-tasks/<任务>/`** —— 任务包。`spec.md` 是商定的需求和判定标准（编号的验收条件）；
  `plan.md` 是阶段划分和 AC → 任务 → 测试的对应；`entry.md` 是常驻入口：状态、分支、决定、
  交接说明、下一步。恢复任务时先读 `entry.md`，状态变化时更新它。
- **`docs/receipts/<日期>-<工作流>-<名称>.md`** —— 每个完成的修复一份回执：症状、根因、改了什么、
  能用的证据、以及授权到哪一步（写“未提交”的回执就不是提交）。
- 这些随对应改动一起提交；需求后来被修订时，一并改正它们。

## CI 会拒掉什么

`.github/workflows/ci.yml` 会用正则扫源码里的联网、事件监听、键盘监控、屏幕录制、
Apple Events 和文件访问，命中即构建失败。它也会因为 entitlement、没有 hardened runtime、
或链接了网络／脚本框架而失败。加任何“擦边”的 API 之前，先读那个文件里的三组正则。

## 测试

`swift test` 必须保持全绿。测试从不发按键、不打开对话框、不读你的 Finder 窗口、不把窗口放到屏幕上：
它们用虚构的文件夹、录制的窗口数据和离屏渲染的视图。改动影响用户可见行为时，补一个“没有这个修复就会失败”的测试，
并在回执里写明你两种情形都验过。

## Git

- 提交、合并、推送、删分支**只在被要求时**做，并说明动过哪个分支。
- 提交要小；信息说清改了什么、为什么（见 `CONTRIBUTING.md`）。
- 绝不改写已推送的历史，绝不提交 `build/` 里的任何东西。
