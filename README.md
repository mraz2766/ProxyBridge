# ProxyBridge

<p align="center">
  <img src="img/logo.png" alt="ProxyBridge Logo" width="300" />
</p>

<p align="center">
  <a href="https://github.com/InterceptSuite/ProxyBridge/actions/workflows/build-windows.yml"><img src="https://github.com/InterceptSuite/ProxyBridge/actions/workflows/build-windows.yml/badge.svg" alt="Build Windows" /></a>
  <a href="https://github.com/InterceptSuite/ProxyBridge/actions/workflows/build-mac.yml"><img src="https://github.com/InterceptSuite/ProxyBridge/actions/workflows/build-mac.yml/badge.svg" alt="Build macOS" /></a>
  <a href="https://github.com/InterceptSuite/ProxyBridge/actions/workflows/build-linux.yml"><img src="https://github.com/InterceptSuite/ProxyBridge/actions/workflows/build-linux.yml/badge.svg" alt="Build Linux" /></a>
  <a href="https://github.com/InterceptSuite/ProxyBridge/actions/workflows/build-ios.yml"><img src="https://github.com/InterceptSuite/ProxyBridge/actions/workflows/build-ios.yml/badge.svg" alt="Build iOS" /></a>
  <a href="https://github.com/InterceptSuite/ProxyBridge/actions/workflows/build-android.yml"><img src="https://github.com/InterceptSuite/ProxyBridge/actions/workflows/build-android.yml/badge.svg" alt="Build Android" /></a>
  <a href="https://github.com/InterceptSuite/ProxyBridge/releases"><img src="https://img.shields.io/github/downloads/InterceptSuite/ProxyBridge/total?style=flat-square&logo=github&color=blue" alt="Total Downloads" /></a>
  
</p>

<p align="center">
  <a href="https://trendshift.io/repositories/19916?utm_source=trendshift-badge&amp;utm_medium=badge&amp;utm_campaign=badge-trendshift-19916" target="_blank" rel="noopener noreferrer"><img src="https://trendshift.io/api/badge/trendshift/repositories/19916/daily?language=C" alt="InterceptSuite%2FProxyBridge | Trendshift" width="250" height="55"/></a>
  &nbsp;
  <a href="https://trendshift.io/repositories/19916?utm_source=trendshift-badge&amp;utm_medium=badge&amp;utm_campaign=badge-trendshift-19916" target="_blank" rel="noopener noreferrer"><img src="https://trendshift.io/api/badge/trendshift/repositories/19916/monthly?language=C" alt="InterceptSuite%2FProxyBridge | Trendshift" width="250" height="55"/></a>
</p>

ProxyBridge 是一款免费、开源的 **Windows** 代理客户端（Proxifier 替代品）。它能强制你指定的应用程序通过 SOCKS5 或 HTTP 代理收发 TCP 和 UDP 流量——即使这些程序本身没有代理设置、或者会忽略系统代理，也无需对程序做任何修改。

> [!TIP]
> **ProxyBridge 负责转发流量，[InterceptSuite](https://interceptsuite.com/?utm_source=proxybridge) 让你看清流量。**
> 同一团队出品的 MITM 代理，支持 SSL/TLS 解密、实时修改请求、脚本，以及 TCP、UDP、StartTLS、DTLS、QUIC 等协议。[**试用 InterceptSuite →**](https://interceptsuite.com/?utm_source=proxybridge)

English documentation for Windows: [Windows/README.en.md](Windows/README.en.md)

## 目录

- [下载与安装](#下载与安装)
  - [方式一：官方安装包](#方式一官方安装包)
  - [方式二：一键构建安装（从源码，方便更新）](#方式二一键构建安装从源码方便更新)
- [快速上手](#快速上手)
- [功能特性](#功能特性)
- [更新与卸载](#更新与卸载)
- [命令行（CLI）](#命令行cli)
- [其他平台](#其他平台)
- [配合 InterceptSuite 查看流量](#配合-interceptsuite-查看流量)
- [许可证](#许可证)
- [作者](#作者)
- [致谢](#致谢)

<p align="center">
  <strong>💖 支持 ProxyBridge 的开发</strong><br/>
  <em>如果 ProxyBridge 对你有帮助，欢迎赞助以支持后续开发和新功能！</em><br/><br/>
  <a href="https://github.com/sponsors/InterceptSuite">
    <img src="https://img.shields.io/static/v1?label=Sponsor&message=%E2%9D%A4&logo=GitHub&color=%23fe8e86" alt="Sponsor InterceptSuite" width="230" height="50">
  </a>
</p>

## 下载与安装

运行要求：Windows 10 或 Windows 11（64 位）。

> [!CAUTION]
> **当心假冒的 ProxyBridge 下载。** 有非官方网站以 ProxyBridge 的名义分发恶意软件。请只从本仓库或 [官方下载页](https://proxybridge.interceptsuite.com/download/) 下载，或从源码构建。ProxyBridge 除更新源（`download.interceptsuite.com/proxybridge.json`，在启动时或手动检查更新时访问）外，不会连接任何服务器。

### 方式一：官方安装包

1. 从 [官方下载页](https://proxybridge.interceptsuite.com/download/) 或 [Releases](https://github.com/InterceptSuite/ProxyBridge/releases) 下载 `ProxyBridge-Setup-X.X.X.exe`。
2. 双击运行，在 UAC 提示中点击"是"。
3. 安装完成后**注销并重新登录一次** Windows（让账户加入 ProxyBridge Users 组）。
4. 从开始菜单打开 **ProxyBridge**。之后使用不再需要管理员权限。

### 方式二：一键构建安装（从源码，方便更新）

`Windows` 目录下的一键脚本会自动准备构建环境、编译并安装，以后更新也只需双击一次。

1. 获取源码：

   ```powershell
   git clone https://github.com/InterceptSuite/ProxyBridge.git
   ```

   也可以在 GitHub 页面点 **Code → Download ZIP** 下载并解压（这种方式无法自动拉取更新）。

2. 打开 `ProxyBridge\Windows` 文件夹，双击 **`install.cmd`**，在菜单中选择：

   | 选项 | 作用 |
   |---|---|
   | **[1] 安装 / 更新**（推荐） | 拉取最新代码 → 构建 → 静默安装或覆盖更新 |
   | **[2] 只构建** | 在 `Windows\output` 生成程序和安装包，不安装 |
   | **[3] 便携运行** | 构建后直接运行，不安装 |
   | **[4] 卸载** | 卸载已安装的 ProxyBridge（保留配置文件） |

3. 按提示允许管理员权限（UAC）。脚本会在缺少时自动准备：
   - **Visual Studio 2022 Build Tools**（C++ 工具，通过 winget 安装，约需 3–6 GB，首次较慢）
   - **WinDivert 2.2.2-A**（解压到 `C:\WinDivert-2.2.2-A`，校验 SHA256）
   - **NSIS** 及 EnVar 插件（用于生成安装包，校验 SHA256）

4. 首次安装后**注销并重新登录一次** Windows，然后从开始菜单打开 ProxyBridge。

每次运行的日志保存在 `Windows\logs`。也可以在 PowerShell 中直接调用脚本：

```powershell
.\install.ps1 -Mode Install -Yes      # 不提问，直接更新代码、构建并安装
.\install.ps1 -Mode Build -NoPull     # 只构建当前代码
.\install.ps1 -Mode Install -RunTests # 构建前先运行测试
```

> 脚本需要 `winget`（Windows 10 1809+ / Windows 11 自带的“应用安装程序”）来安装构建工具；如果系统没有 winget，请先从 Microsoft Store 安装“应用安装程序”，或手动安装上述工具后再运行。

## 快速上手

界面默认显示简体中文（可在 **设置 → 语言** 中切换为 English），支持浅色、深色和跟随系统三种外观。

1. **添加代理**：点击窗口顶部的 **代理服务器** → **添加...**，填写地址和端口（例如 `127.0.0.1:1080`），选择 SOCKS5 或 HTTP。
2. **测试代理**：选中代理，点击 **代理测试**，确认代理可用（SOCKS5 还会检测是否支持 UDP）。
3. **添加规则**：点击顶部的 **规则** → **添加...**，在 **应用程序** 中填写程序名（如 `chrome.exe`，或点 **运行中...** 选择），在 **操作** 中选择刚才的代理。
4. **查看效果**：使用该程序上网，在 **网络连接** 标签页查看每条连接的去向。
5. **随时暂停**：点击右上角的开关，所有规则暂停，新连接直接联网。

完整的使用说明（规则写法、流量查看、配置文件、设置、常见问题）见 **[Windows 使用文档](Windows/README.md)**。

## 功能特性

- **按程序分流**：指定的程序走 SOCKS5 / HTTP 代理，其他程序直连，也可以阻止某些程序联网
- **兼容不支持代理的程序**：在系统层拦截流量，程序本身无需任何设置
- **TCP 和 UDP**：HTTP/HTTPS、HTTP/3、SSH、RDP、数据库、游戏、DTLS、DNS 等
- **灵活的规则**：按进程、IP / CIDR / 范围、端口、协议和域名匹配，支持通配符和 IPv4/IPv6
- **多个代理同时使用**：最多 32 个代理，每条规则可以选择不同的代理
- **实时连接监控**：查看每个连接的程序、目标、去向和流量
- **配置文件**：多套配置随时切换，可导入导出，与 macOS / Linux 版通用
- **图形界面与命令行**：原生 Win32 界面，轻量、启动快；命令行可无界面运行配置文件
- **无需常驻管理员权限**：安装后由后台服务负责驱动，应用以普通权限运行

## 更新与卸载

- **使用一键脚本安装的**：双击 `Windows\update.cmd` 即可拉取最新代码、重新构建并覆盖安装；卸载请运行 `install.cmd` 选择 **[4] 卸载**。
- **使用官方安装包安装的**：在 **帮助 → 检查更新** 中检查新版本，或下载新的安装包直接覆盖安装；卸载请在 Windows **设置 → 应用** 中找到 ProxyBridge 卸载。

卸载不会删除配置文件，它们保存在 `%APPDATA%\ProxyBridge`。

## 命令行（CLI）

`ProxyBridge_CLI.exe` 可以加载从图形界面导出的 `.pbprofile` 配置文件，在没有界面的情况下运行（需要管理员权限）：

```powershell
ProxyBridge_CLI.exe --profile C:\Users\user\myconfig.pbprofile --verbose 2
```

参数说明见 [Windows 使用文档 · 命令行](Windows/README.md#命令行cli)。

## 其他平台

ProxyBridge 也提供其他平台版本，说明文档为英文：

- [macOS](MacOS/README.md)
- [Linux](Linux/README.md)
- [iOS](iOS/README.md)（测试中，需自行构建）
- [Android](Android/README.md)（Google Play 封闭测试中，可加入 [测试者群组](https://groups.google.com/g/proxybridge-testers) 获取）

## 配合 InterceptSuite 查看流量

**[InterceptSuite](https://interceptsuite.com/?utm_source=proxybridge)** 是一款跨平台 MITM 代理，用于查看、拦截和修改网络流量。用 ProxyBridge 把程序或系统流量转发到 InterceptSuite 的 SOCKS5 代理，即可实时分析其支持的协议。

借助 InterceptSuite，你可以：

- **拦截 TLS/SSL**：通过 MITM 解密并查看加密连接
- **分析多种协议**：TCP、UDP、STARTTLS、DTLS、QUIC 以及自定义协议
- **实时修改流量**：在转发前编辑请求和响应
- **分析与重放**：查看流量并在测试中重放
- **自动化**：用脚本自定义流量处理和分析

**ProxyBridge 把流量送到代理，InterceptSuite 提供查看和处理流量的工具。**

[**免费试用，无需信用卡 →**](https://interceptsuite.com/?utm_source=proxybridge)

## 许可证

MIT 许可证，详见 LICENSE 文件。

## 作者

Sourav Kalal（[X](https://x.com/Ano_F_)、[LinkedIn](https://www.linkedin.com/in/sourav-kalal/)）/ InterceptSuite（[X](https://x.com/InterceptSuite)、[LinkedIn](https://www.linkedin.com/company/interceptsuite/)）

## 致谢

**Windows 版**基于 basil00 的 [WinDivert](https://reqrypt.org/windivert.html)。WinDivert 是一个强大的 Windows 数据包捕获与处理库，让内核级数据包拦截成为可能，特此感谢。Windows 版参考了 WinDivert 的 [StreamDump 示例](https://reqrypt.org/samples/streamdump.html)，图形界面和命令行使用原生 C 与 Win32 API 编写，体积小、启动快。

**macOS 版**基于 Apple 的 Network Extension 框架实现透明代理。

**Linux 版**基于 eBPF，图形界面使用 GTK3，见 [Linux/README.md](Linux/README.md)。

**iOS 与 Android 版**的数据包处理基于 heiher 的 [hev-socks5-tunnel](https://github.com/heiher/hev-socks5-tunnel)（MIT 许可证，包含 lwIP 等开源库），特此感谢。见 [iOS/README.md](iOS/README.md) 与 [Android/README.md](Android/README.md)。
