# Antigravity Clash 独立代理启动套件（免系统代理）

让 **Google Antigravity 桌面端**在**不开启 Windows 系统代理（System Proxy）**、**不开启 TUN 模式**、**不安装第三方代理注入软件**的情况下，单独通过本地 Clash（Mihomo）代理正常连接外网，不影响系统内其他软件的网络。

> 本目录为完全独立的便携配置包，直接拷贝到任意 Windows 电脑即可一键安装使用（也支持给其他电脑上的 AI 助手直接读取并自动执行）。

---

## 一、目录文件说明

| 文件 | 说明 |
| --- | --- |
| `install.bat` | **Windows 双击一键安装入口**（自动绕过 PowerShell 执行策略限制） |
| `install.ps1` | 核心安装脚本：自动识别 Antigravity 路径与 Clash 端口、安装脚本到独立目录并生成桌面/开始菜单快捷方式 |
| `launch-antigravity-clash.vbs` | 无黑框代理启动脚本模板（纯 ASCII 编码，兼容任意语言系统，支持 `--dry-run` 自检） |
| `uninstall.bat` | **Windows 双击一键卸载入口** |
| `uninstall.ps1` | 核心卸载脚本：仅清理本工具创建的脚本和快捷方式，不影响原版 Antigravity |
| `README.md` | 本使用与原理说明文档 |

---

## 二、快速使用（Windows）

### 方式 A：双击一键安装（推荐）

1. 将整个 `antigravity-clash-proxy` 文件夹复制到目标电脑任意位置。
2. 确保该电脑已安装 **Google Antigravity** 和 **Clash**（如 Clash Verge Rev、Clash for Windows、Mihomo Party 等）。
3. 双击运行 **`install.bat`**：
   - 脚本会自动查找本机的 `Antigravity.exe`；
   - 自动扫描本机 Clash 配置文件和正在监听的端口（默认按最近修改的配置文件优先匹配）；
   - 按回车接受自动检测（以后改 Clash 端口也会自动跟随），或输入自定义端口号固定；
   - 自动将启动脚本安装到 `%LOCALAPPDATA%\AntigravityProxy\`（不受 Antigravity 自动更新覆盖），并在桌面与开始菜单生成带原版图标的 **`Antigravity (Clash)`** 快捷方式。

### 方式 B：命令行 / 自动化无交互安装（适合脚本或 AI 助手直接执行）

在当前目录打开 PowerShell 或终端执行：

```powershell
# 全自动检测并安装（无交互提示）
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -NonInteractive

# 如需指定固定 Clash 端口（例如 Clash Verge Rev 默认 7897 或自定义端口）
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -Port 7897 -NonInteractive

# 如需同时指定自定义代理主机或自定义 Antigravity.exe 路径
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -ProxyHost 127.0.0.1 -Port 7890 -AntigravityExe "D:\Apps\Antigravity\Antigravity.exe" -NonInteractive
```

完整可选参数：
- `-Port <端口>`：强制固定代理端口（1–65535），跳过动态探测。
- `-ProxyHost <主机>`：代理地址，默认为 `127.0.0.1`（也可设为局域网内其他运行 Clash 的机器 IP）。
- `-AntigravityExe <路径>`：手动指定 `Antigravity.exe` 路径。
- `-InstallDir <目录>`：脚本安装位置，默认 `%LOCALAPPDATA%\AntigravityProxy`。
- `-FixPort`：将本次自动探测到的端口固定写入脚本，不再每次启动动态读取 Clash 配置。
- `-NoDesktopShortcut` / `-NoStartMenuShortcut`：跳过对应位置的快捷方式创建。
- `-NonInteractive`：静默无交互模式。

### 安装后如何生效与验证

1. **保持 Clash 在后台运行**，关闭 Clash 中的 **系统代理（System Proxy）**。
2. **彻底退出已打开的 Antigravity**（若开启了后台运行，务必在任务栏右下角托盘图标右键退出，确保没有残留的 `Antigravity.exe` 进程）。
3. 双击桌面或开始菜单中的 **`Antigravity (Clash)`** 启动即可。
4. 如需验证启动参数，可在终端运行自检（不会启动新窗口）：
   ```powershell
   cscript.exe //NoLogo "$env:LOCALAPPDATA\AntigravityProxy\launch-antigravity-clash.vbs" --dry-run
   ```

---

## 三、工作原理

Clash 运行时，本地混合代理端口（如 `127.0.0.1:7890` 或 `7897`）始终处于监听状态；“系统代理”只是告诉所有软件去连它。本方案不修改 Windows 系统代理，而是在启动 Antigravity 时通过两层机制**仅对 Antigravity 自身及其子进程**注入代理：

1. **前端界面（`Antigravity.exe`，Electron / Chromium）**
   - 启动时传入 Chromium 原生参数：
     ```text
     --proxy-server="http://127.0.0.1:<端口>"
     --proxy-bypass-list="localhost;127.0.0.1;[::1];<local>"
     ```
2. **后台服务进程（`language_server.exe` 等子进程）**
   - 启动前仅在当前**进程内存空间（Process 级）**写入环境变量：
     ```text
     HTTP_PROXY=http://127.0.0.1:<端口>
     HTTPS_PROXY=http://127.0.0.1:<端口>
     http_proxy=http://127.0.0.1:<端口>
     https_proxy=http://127.0.0.1:<端口>
     NO_PROXY=localhost,127.0.0.1,::1
     no_proxy=localhost,127.0.0.1,::1
     ```
   - 子进程会自动继承父进程的环境变量，系统内其他程序完全不可见、不受影响。
3. **本机回环排除（`NO_PROXY` + `--proxy-bypass-list`）**
   - 保证前端界面与本地 `language_server.exe`、本地开发服务器、MCP 服务之间的 `127.0.0.1` / `localhost` 通信直连，不经 Clash 中转。
4. **无黑框静默启动（`wscript.exe` + `.vbs`）**
   - Windows 快捷方式无法单独设置环境变量，`.bat` 启动会闪黑框；使用系统自带的 `wscript.exe` 执行 `.vbs` 既零黑框，又能自动检测最新 Clash 端口并转发拖拽/命令行参数。

---

## 四、自动支持的 Clash 客户端列表

当脚本中的 `OVERRIDE_PORT` 为空时，每次启动都会自动扫描以下常见 Clash/Mihomo 配置文件，并**优先取最近修改的那一份**中的 `mixed-port`（或 `verge_mixed_port` / `port`）：

- **Clash Verge Rev**：`%APPDATA%\io.github.clash-verge-rev.clash-verge-rev\clash-verge.yaml` / `verge.yaml`
- **Clash Verge（旧版）**：`%APPDATA%\io.github.zzzgydi.clash-verge\clash-verge.yaml` / `verge.yaml`
- **Clash Nyanpasu**：`%APPDATA%\clash-nyanpasu\clash-config.yaml`
- **Mihomo Party / Clash Party**：`%APPDATA%\mihomo-party\mihomo.yaml` / `%APPDATA%\clash-party\mihomo.yaml`
- **Clash for Windows**：`%APPDATA%\clash_win\config.yaml`
- **Clash CLI**：`%USERPROFILE%\.config\clash\config.yaml`

如果使用了其他代理软件（如 v2rayN、sing-box、FlClash 等），在安装时手动输入端口（或使用 `-Port <端口>`），或直接编辑 `%LOCALAPPDATA%\AntigravityProxy\launch-antigravity-clash.vbs` 顶部的 `OVERRIDE_PORT` 即可。

---

## 五、macOS / Linux 参考配置

非 Windows 系统无需使用 `.vbs` 脚本，可在终端或自定义启动器中直接设置相同环境变量和参数启动（将 `7890` 替换为实际 Clash 端口）：

```bash
# macOS 示例
HTTP_PROXY="http://127.0.0.1:7890" \
HTTPS_PROXY="http://127.0.0.1:7890" \
NO_PROXY="localhost,127.0.0.1,::1" \
open -a "Antigravity" --args \
  --proxy-server="http://127.0.0.1:7890" \
  --proxy-bypass-list="localhost;127.0.0.1;[::1];<local>"

# Linux 示例
HTTP_PROXY="http://127.0.0.1:7890" \
HTTPS_PROXY="http://127.0.0.1:7890" \
NO_PROXY="localhost,127.0.0.1,::1" \
antigravity \
  --proxy-server="http://127.0.0.1:7890" \
  --proxy-bypass-list="localhost;127.0.0.1;[::1];<local>" &
```

若使用命令行工具 `agy`，可在 `~/.zshrc` 或 `~/.bashrc` 中添加专属别名（不影响全局其他命令）：

```bash
alias agy-proxy='HTTP_PROXY=http://127.0.0.1:7890 HTTPS_PROXY=http://127.0.0.1:7890 NO_PROXY=localhost,127.0.0.1,::1 agy'
```

---

## 六、卸载方式

- 双击运行 **`uninstall.bat`**；或
- 在 PowerShell 中运行：
  ```powershell
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\uninstall.ps1
  ```

卸载仅删除 `%LOCALAPPDATA%\AntigravityProxy\` 与名为 `Antigravity (Clash).lnk` 的快捷方式，不会影响原版 Antigravity 及其原有数据与快捷方式。

---

## 七、常见问题排查

1. **双击新快捷方式后还是连不上网？**
   - 最常见原因：旧的 Antigravity 仍在后台托盘运行。Electron 为单实例模式，新启动进程只会唤起旧窗口而不会继承新代理配置。请**右键托盘彻底退出**（或在任务管理器结束所有 `Antigravity.exe` 和 `language_server.exe`）后再重新启动。
   - 检查 Clash 是否真的在运行，并且端口与 `--dry-run` 输出的端口一致。
   - 确认 Clash 处于 **规则（Rule）** 或 **全局（Global）** 模式（不是直连 Direct 模式），且所用节点支持访问 Google / Gemini 服务。
2. **桌面上没看到快捷方式？**
   - 本脚本通过 `[Environment]::GetFolderPath("Desktop")` 自动兼容 OneDrive 桌面重定向；如仍未显示，请按 `F5` 刷新桌面，或直接按 `Win` 键搜索 `Antigravity (Clash)`。
3. **遇到极少数底层模块（如特定 WebRTC / 更新器）仍不走环境变量代理？**
   - 可改用 **Clash TUN 模式 + 规则模式（Rule）**（无需开系统代理，国内直连、国外走代理）；
   - 或使用进程级代理工具（如 **ProxyBridge** / **Proxifier**），将以下进程定向转发到 `127.0.0.1:<端口>`（并放行 `127.0.0.1` 直连）：
     - `Antigravity.exe`
     - `language_server.exe`
     - `agy-desktop-helper.exe`
     - `agy-desktop-rtc.exe`
     - `agy.exe`（若使用 CLI）
