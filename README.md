# cueya for Mac

cueya 是面向 Apple 芯片 Mac 的 AI 研发工作台。你可以在同一个窗口里使用多个真实终端，安排不同的智能体依次开发和验收。

[查看 Beta 版本与下载包](https://github.com/yellowcool/cueya-releases/releases) · [查看安装脚本](./install.sh)

## 安装或更新 Beta

打开「终端」，粘贴下面的命令并按回车。更新前请先保存工作，再按 **⌘Q** 完全退出 cueya。仅关闭窗口可能仍有任务在运行。

```bash
curl -fsSL https://raw.githubusercontent.com/yellowcool/cueya-releases/main/install.sh | /bin/bash
```

- **首次安装**会将应用放在个人目录的「应用程序」文件夹（`~/Applications/cueya.app`）。用 Finder 打开即可，无需使用 sudo。
- **更新**时再次运行同一条命令。若已有一份属于当前用户的 cueya 安装在 `/Applications`，脚本会尝试原位更新。检测到两份应用时会停下，请先确认要保留的版本。
- 脚本仅替换应用，不清空项目、会话记录或智能体配置。下载、完整性校验或替换失败时，已有应用会留在原处。
- 如果还没有发布 Beta 安装包，脚本会提示并退出。等首个安装包发布后再运行同一条命令即可。

### 首次打开

Beta 使用本地签名，未经 Apple 公证。请先核对下载来源。若 macOS 提示无法验证开发者，请参阅 [Apple 的打开说明](https://support.apple.com/zh-cn/102445)。安装脚本不会关闭系统安全检查。

应用启动时会检查 Git 和 Python 3，缺少时请按界面指引准备环境。各智能体的登录和授权由对应 CLI 管理。

### 遇到问题

- **GitHub 暂时不可用或请求受限**：稍后再试，或到 [Releases](https://github.com/yellowcool/cueya-releases/releases) 查看标为 Pre-release 的版本，在 Assets 中选择 `cueya-版本号-arm64.zip`。GitHub 自动生成的 Source code 压缩包不含应用。
- **校验失败或包不完整**：请保留原应用，等待发布包修正。脚本会检查 GitHub 提供的 SHA-256、应用标识、版本、架构、系统要求和代码签名完整性。
- **系统版本不兼容**：以对应安装包标明的最低 macOS 版本为准。目前仅提供 Apple Silicon（M 系列）版本。
