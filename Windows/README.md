# ProxyBridge for Windows

**简体中文** | [English](README.en.md)

适用于 Windows 的通用代理客户端：无需修改程序，就能让任意应用通过 SOCKS5 / HTTP 代理联网。

> **ProxyBridge 是代理客户端，负责转发流量；[InterceptSuite](https://interceptsuite.com/?utm_source=proxybridge) 是 MITM SOCKS5 代理服务器，负责查看流量。**
> 把 ProxyBridge 指向 InterceptSuite，即可拦截任意应用的 TCP、UDP、StartTLS、DTLS 和 TLS 流量。[**试用 InterceptSuite →**](https://interceptsuite.com/?utm_source=proxybridge)

## 目录

- [安装](#安装)
  - [运行要求](#运行要求)
  - [安装步骤](#安装步骤)
  - [一键构建安装（从源码）](#一键构建安装从源码)
  - [首次启动](#首次启动)
- [快速上手](#快速上手)
- [使用说明](#使用说明)
  - [主窗口](#主窗口)
  - [代理服务器](#代理服务器)
  - [规则](#规则)
  - [查看流量](#查看流量)
  - [暂停 ProxyBridge](#暂停-proxybridge)
  - [配置文件](#配置文件)
  - [设置](#设置)
  - [常见问题](#常见问题)
- [命令行（CLI）](#命令行cli)
- [使用场景](#使用场景)
- [注意事项](#注意事项)
- [工作原理](#工作原理)
- [从源码构建](#从源码构建)
- [InterceptSuite](#interceptsuite)
- [许可证](#许可证)

## 安装

### 运行要求

- Windows 10 或 Windows 11（64 位）。在 Windows 11 上窗口为圆角，并使用 Fluent 字体
- 安装时需要**一次**管理员权限
- 一个用来转发流量的 SOCKS5 或 HTTP 代理（例如 InterceptSuite、Burp Suite、SSH `-D` 隧道或 Tor 的 SOCKS 端口）

### 安装步骤

1. 从[下载页](https://proxybridge.interceptsuite.com/download/)或 [Releases](https://github.com/InterceptSuite/ProxyBridge/releases) 页面下载最新的 `ProxyBridge-Setup-X.X.X.exe`。请勿使用其他网站提供的安装包。
2. 运行安装程序，并在 UAC 提示中点击"是"。
3. 安装程序会：
   - 把 ProxyBridge 安装到 `C:\Program Files\ProxyBridge`，并把该目录加入系统 `PATH`
   - 安装 **ProxyBridge Service**（`ProxyBridgeSvc`）服务。它负责加载 WinDivert 驱动，随 Windows 自动启动
   - 创建本地用户组 **ProxyBridge Users**，并把当前在控制台登录的账户加入该组
   - 创建开始菜单快捷方式

### 一键构建安装（从源码）

想使用最新源码、或者方便以后更新，可以用本目录下的一键脚本：

- 双击 **`install.cmd`**，在菜单中选择 **[1] 安装 / 更新**（拉取最新代码 → 构建 → 静默安装）、**[2] 只构建**、**[3] 便携运行** 或 **[4] 卸载**。
- 以后更新只需双击 **`update.cmd`**（等同于直接选择"安装 / 更新"）。
- 脚本会请求管理员权限，并在缺少时自动准备 Visual Studio 2022 Build Tools（C++，通过 winget）、WinDivert 2.2.2-A（`C:\WinDivert-2.2.2-A`）和 NSIS + EnVar 插件。下载的文件都会校验 SHA256。
- 每次运行的日志保存在 `logs\`。高级用法：`.\install.ps1 -Mode Install -Yes`（不提问）、`-NoPull`（不拉取代码）、`-RunTests`（构建前运行测试），详见脚本开头的说明。

### 首次启动

从开始菜单打开 **ProxyBridge**。应用通过后台服务工作，所以**不需要管理员权限**，也不会弹出 UAC 提示。

- **活动日志**标签页的第一行应为 `ProxyBridge 服务已启动。`
- 如果提示当前账户无权使用该服务，请注销后重新登录一次（新加入的用户组要重新登录后才生效），或请管理员把你加入 **ProxyBridge Users** 组。
- 同一时间只能运行一个 ProxyBridge（图形界面或命令行）。
- **便携版**（直接解压、未安装、没有服务）：`ProxyBridge.exe` 会以管理员身份重新启动自身，并从所在目录加载 `ProxyBridgeCore.dll`，因此请把该 DLL 和 `WinDivert64.sys` 放在同一目录。

## 快速上手

界面默认显示简体中文，可在 **设置 → 语言** 中切换为 English。

1. **添加代理**：点击窗口顶部的 **代理服务器**，再点 **添加...**。填写地址和端口（例如 `127.0.0.1` 和 `1080`），选择 **SOCKS5** 或 **HTTP**，点击 **确定**。
2. **测试代理**：选中刚添加的代理，点击 **代理测试**。检查器会先连接代理，再通过代理连接目标（默认 `www.google.com:80`），并报告延迟；如果是 SOCKS5，还会检测是否支持 UDP。
3. **添加规则**：点击顶部的 **规则**，再点 **添加...**。在 **应用程序** 中填写程序名，例如 `chrome.exe`（也可以点 **运行中...** 从正在运行的程序里选）；目标主机和端口保持 `*`；在 **操作** 中选择刚才的代理；点击 **确定**。
4. **查看效果**：使用该程序上网，然后打开 **网络连接** 标签页。每条新连接都会显示程序、目标地址以及去向（`Direct` 直连、`Block` 阻止，或代理名称）。
5. **随时暂停**：点击窗口右上角的开关。状态变为灰色，新连接将直接联网，直到再次打开开关。

## 使用说明

### 主窗口

| 区域 | 作用 |
|---|---|
| **顶部状态栏** | 状态圆点和 **代理运行中 / 代理已暂停**，当前配置文件、代理数量和已启用的规则数量 |
| **代理服务器 / 规则 按钮** | 打开代理服务器窗口和代理规则窗口（也可通过 **代理** 菜单打开） |
| **开关**（右上角） | 总开关，与菜单 **代理 → 启用 ProxyBridge** 相同 |
| **网络连接** | 每条新连接一行：时间、程序（PID）、目标地址和处理方式 |
| **活动日志** | ProxyBridge 与引擎的运行消息（启动、错误、代理失败等） |
| **实时连接** | 当前正在通过代理转发的连接，以及已发送 / 已接收的字节数 |
| **搜索框** | 输入即过滤当前日志（匹配所有字段，不区分大小写） |

### 代理服务器

打开 **代理服务器**。最多可配置 32 个代理，SOCKS5 与 HTTP 可以混用，每条规则可以分别选择使用哪个代理。

- **添加... / 编辑... / 移除** 用来管理列表；双击某个代理即可编辑。
- 编辑窗口中：**名称** 可选；**地址** 填 IP 或主机名（`127.0.0.1`、`proxy.example.com`）；**端口** 填代理端口；**协议** 选 SOCKS5 或 HTTP。
- **由代理解析 DNS（发送主机名）**：开启时，代理收到程序查询的主机名（相当于 socks5h / `CONNECT host:port`）；关闭时，代理收到 IP 地址。如果代理无法解析本机能解析的域名，请关闭此项。
- **身份验证**：代理需要账号密码时，勾选 **启用** 并填写用户名和密码。
- **代理测试** 会打开代理检查器。修改目标主机和端口后点击 **重新测试**，可以测试其他目标。

### 规则

打开 **规则**。规则**从上到下**依次匹配，第一条匹配且已启用的规则决定如何处理；没有匹配任何规则的流量直接联网。

| 字段 | 可填写的内容 |
|---|---|
| **名称** | 可选，显示在列表中 |
| **应用程序** | `*` 表示所有程序；`chrome.exe`；多个用 `;` 分隔（`firefox.exe; chrome.exe`）；通配符（`fire*.exe`）；带引号的完整路径（`"C:\Tools\app.exe"`）。**运行中...** 列出正在运行的程序，**浏览...** 选择 `.exe` 文件 |
| **目标主机** | `*` 或留空表示全部；IP `192.168.1.1`；通配符 `192.168.*.*`；范围 `10.10.1.1-10.10.255.255`；CIDR `10.0.0.0/8`；IPv6 `::1`、`2001:db8::/32`；域名 `github.com`、`*.github.com`。IP 和域名可以写在同一个列表里，每行一个也可以 |
| **目标端口** | `*` 或留空表示全部；`80; 443`；范围 `8000-9000` |
| **协议** | TCP、UDP 或 BOTH（两者） |
| **操作** | **Direct**（直连）、**Block**（阻止），或你添加的某个代理 |
| **同时代理本地主机流量** | 默认关闭：此规则匹配到的 `127.0.0.1` / `::1` 连接保持直连。详见[注意事项](#注意事项) |

规则列表的操作：

- 规则前面的复选框用来启用或禁用该规则。
- **克隆** 复制选中的规则，**▲ / ▼** 上移或下移以调整优先级。
- 右上角的搜索框（**Ctrl+F**）只显示名称、应用程序、主机、端口、协议、操作或代理中**同时包含**所有关键词的规则，例如 `chrome github`。按 **Enter** 或 **↓** 进入结果，按 **Esc** 清除搜索。搜索时不能调整顺序。
- 域名是从程序自己的 DNS 查询中获得的，因此只在未加密的 DNS 下有效，请在浏览器中关闭"安全 DNS"（DNS over HTTPS）。
- UDP 只能通过支持 UDP ASSOCIATE 的 SOCKS5 代理转发；使用 HTTP 代理时，UDP 会自动改为直连。

### 查看流量

- **网络连接**：默认情况下，同一程序 + 目标 IP + 端口 + 处理方式只记录一次，所以一个程序向同一服务器打开 50 个连接也只占一行。开启 **设置 → 记录每个连接** 后，会记录每个新的 TCP 连接和 UDP 流。
- **实时连接**：每个通过代理转发的 TCP 连接或 UDP 流一行，显示程序、目标、时间、规则和代理，以及已发送 / 已接收字节数。已结束的连接变为灰色，点击 **清除已关闭** 后移除。点击列标题可排序。直连和被阻止的流量不在此列出。
- **代理 → 日志过滤器...**：**Include** 规则只显示匹配的连接，**Exclude** 规则隐藏匹配的连接（排除优先）。可按进程（支持 `chrome*` 等通配符）、IP、端口、协议和处理方式过滤。
- **清除所有日志** 清空当前日志；**设置 → 自动清除日志** 会在日志过长时自动清理以节省内存。
- **设置 → 启用流量日志** 可完全关闭网络连接日志，规则照常生效。

### 暂停 ProxyBridge

点击右上角的开关、取消勾选 **代理 → 启用 ProxyBridge**，或在托盘图标右键菜单中取消勾选同一项。暂停期间：

- 新连接直接联网，代理规则**和阻止规则**都不生效
- 顶部状态显示 **代理已暂停**，窗口标题和托盘提示显示 **（已暂停）**
- 已经通过代理建立的连接继续工作，直到自然结束

ProxyBridge 每次启动时都处于开启状态，开关状态不会被保存。

### 配置文件

一个配置文件包含一组代理、规则、日志过滤器以及 **设置** 菜单中的选项，以 `.pbprofile` 文件保存在 `%APPDATA%\ProxyBridge`。可以为不同用途准备不同的配置文件（工作代理、测试环境、Tor 等）。

- **配置文件** 菜单：**新建配置**、**重命名配置**、**删除当前配置**、**切换配置**。名为 `Default` 的配置文件不能重命名或删除。
- **导出配置 / 导入配置** 把整个配置文件保存为 `.pbprofile`，或从文件载入。导入的配置文件会以其自身名称添加，并立即切换过去。
- 该格式与 macOS、Linux 版通用，[命令行](#命令行cli)也可以直接运行导出的配置文件。

**配置文件 JSON 格式**（节选）：

```json
{
  "Version": "1.0",
  "IsTrafficLoggingEnabled": true,
  "Language": "zh",
  "Theme": "system",
  "ProxyConfigs": [
    { "Id": 1, "Type": "socks5", "Host": "127.0.0.1", "Port": "1080", "Username": "", "Password": "" },
    { "Id": 2, "Type": "http",   "Host": "127.0.0.1", "Port": "8080", "Username": "", "Password": "" }
  ],
  "ProxyRules": [
    {
      "ProcessName": "chrome.exe",
      "TargetHosts": "*",
      "TargetPorts": "*",
      "Protocol": "TCP",
      "Action": "PROXY",
      "IsEnabled": true,
      "LocalhostViaProxy": false,
      "ProxyConfigId": 1
    },
    {
      "ProcessName": "firefox.exe",
      "TargetHosts": "192.168.*.*",
      "TargetDomains": "example.org",
      "TargetPorts": "80;443",
      "Protocol": "BOTH",
      "Action": "PROXY",
      "IsEnabled": true,
      "LocalhostViaProxy": false,
      "ProxyConfigId": 2
    }
  ]
}
```

在配置文件中，IP 条目保存在 `TargetHosts`，域名保存在 `TargetDomains`。

### 设置

以下选项都在 **设置** 菜单中。除 **开机时运行** 外，其余都保存在当前配置文件里：

| 选项 | 作用 |
|---|---|
| **外观** | **跟随系统**（默认）、**浅色** 或 **深色**。选择"跟随系统"时，Windows 切换浅色 / 深色应用模式后窗口会立即跟随 |
| **语言** | 中文（默认）或 English，立即生效 |
| **关闭到系统托盘** | 关闭窗口后 ProxyBridge 继续在托盘中运行；在托盘菜单中选择 **退出** 才会真正退出 |
| **开机时运行** | 登录 Windows 时自动启动，并隐藏在托盘中 |
| **启用流量日志 / 记录每个连接 / 自动清除日志** | 见[查看流量](#查看流量) |
| **放大文字 / 缩小文字 / 重置文字大小** | 调整文字大小；也可以用 **Ctrl + 鼠标滚轮**、**Ctrl + +**、**Ctrl + -**、**Ctrl + 0** |

**帮助** 菜单中有使用文档、**检查更新** 和 **关于**。ProxyBridge 每次启动时会检查一次更新，在更新提示中选择 **不再提示** 可关闭。

### 常见问题

| 问题 | 检查方法 |
|---|---|
| 活动日志提示服务启动失败 | 用安装程序重新安装；便携版请把 `ProxyBridgeCore.dll` 和 `WinDivert64.sys` 放在 `ProxyBridge.exe` 同一目录，并允许 UAC 提示 |
| 提示"此账户无权使用 ProxyBridge 服务" | 安装后注销并重新登录，或请管理员把你加入 **ProxyBridge Users** 组 |
| 提示"ProxyBridge 已在运行" | 关闭另一个图形界面窗口或命令行（注意检查托盘） |
| 某个程序没有走代理 | 在 **网络连接** 中确认程序名；确认规则已启用、上方没有其他规则先匹配，并确认总开关已打开 |
| 域名规则不生效 | 在浏览器中关闭 DNS over HTTPS（"安全 DNS"）；IP 规则始终有效 |
| UDP / HTTP3 没有走代理 | UDP 需要支持 UDP ASSOCIATE 的 SOCKS5 代理；运行 **代理测试**，第 4 项会报告是否支持 UDP |
| 添加 `*` 规则后某个本地程序异常 | 保持该规则的 **同时代理本地主机流量** 为关闭状态 |

## 命令行（CLI）

<p align="center">
  <img src="../img/Windows/Proxy-CLI.png" alt="ProxyBridge CLI" width="700"/>
  <br/>
  <em>用命令行运行一个配置文件</em>
</p>

`ProxyBridge_CLI.exe` 是一个轻量的原生命令行程序，加载从图形界面导出的 `.pbprofile` 文件，在没有图形界面的情况下运行 ProxyBridge。

### 配置文件格式

命令行读取从图形界面导出的 `.pbprofile` 文件（**配置文件 → 导出配置**）。文件为 JSON 格式，包含代理服务器和规则，格式见上文[配置文件](#配置文件)一节。

**命令行读取的主要字段：**

| 字段 | 说明 |
|---|---|
| `ProxyConfigs[]` | 代理服务器数组（SOCKS5 或 HTTP，最多 32 个） |
| `ProxyRules[]` | 规则数组（最多 256 条） |
| `ProxyRules[].LocalhostViaProxy` | 按规则设置：是否同时代理匹配此规则的 `127.x.x.x` / `::1` 流量（默认 `false`） |
| `IsTrafficLoggingEnabled` | 是否记录连接日志 |
| `ProxyConfigId` | 每条规则使用的代理（对应 `ProxyConfigs[].Id`） |

### 基本用法

```powershell
# 运行一个配置文件（需要管理员权限）
ProxyBridge_CLI.exe --profile C:\Users\user\myconfig.pbprofile

# 运行并输出连接日志
ProxyBridge_CLI.exe --profile myconfig.pbprofile --verbose 2

# 运行并输出全部日志和连接
ProxyBridge_CLI.exe --profile myconfig.pbprofile --verbose 3

# 检查更新（不需要管理员权限）
ProxyBridge_CLI.exe --update

# 显示版本
ProxyBridge_CLI.exe --version

# 显示帮助
ProxyBridge_CLI.exe --help
```

### 命令行选项

命令行程序的帮助输出为英文：

```
  ____                        ____       _     _
 |  _ \ _ __ _____  ___   _  | __ ) _ __(_) __| | __ _  ___
 | |_) | '__/ _ \ \/ / | | | |  _ \| '__| |/ _` |/ _` |/ _ \
 |  __/| | | (_) >  <| |_| | | |_) | |  | | (_| | (_| |  __/
 |_|   |_|  \___/_/\_\__, | |____/|_|  |_|\__,_|\__, |\___|
                     |___/                       |___/  V4.0.0

  Universal proxy client for Windows applications

Options:
  --profile <path>     Path to .pbprofile file exported from the GUI
                       Export from GUI: Profile > Export Profile

  --verbose <0-3>      Logging verbosity
                         0 - Silent (default)
                         1 - Log messages only
                         2 - Connection events only
                         3 - Both logs and connections

  --version            Show version information
  -?, -h, --help       Show help

Commands:
  --update             Check for updates and download latest installer from GitHub
                       (does not require Administrator)
```

**说明：**
- `--profile` 需要管理员权限（WinDivert 内核驱动）
- `--update` 和 `--version` 不需要管理员权限
- 按 `Ctrl+C` 可正常停止 ProxyBridge
- 命令行程序必须与 `ProxyBridgeCore.dll` 放在同一目录

## 使用场景

- 把不支持代理的程序（游戏、桌面应用）转发到 InterceptSuite / Burp Suite 做安全测试
- 让指定程序通过 Tor、SOCKS5 或 HTTP 代理联网
- 拦截并分析不支持代理设置的程序的流量
- 让不同程序同时使用不同的代理服务器
- 测试程序在不同网络条件下的表现
- 分析 IPv4 与 IPv6 协议和通信方式

## 注意事项

- **本地主机流量**：本地主机流量（`127.0.0.0/8` 和 IPv6 `::1`）**按规则**处理，由规则编辑器中的 **同时代理本地主机流量** 复选框控制（默认关闭）：

  **默认行为（复选框关闭）：**
  - 匹配此规则的本地主机连接直接发送，不经过代理
  - 同一程序的其他流量仍按规则处理
  - 大多数规则建议保持此设置

  **为什么本地主机流量应保持本地：**
  - **安全**：大多数代理服务器会拒绝本地主机流量，以防止 SSRF（服务端请求伪造）攻击
  - **兼容性**：许多程序依赖本机上的服务：
    - NVIDIA GeForce Experience（本地 API 服务）
    - Chrome / Edge DevTools（`127.0.0.1:9222` 调试协议）
    - 开发服务器（本地 Web / 数据库服务）
    - 通过 `127.0.0.1` 上的 TCP / UDP 进行的进程间通信（IPC）
  - **路由问题**：本地主机流量被发往远程代理后，代理服务器无法访问运行在你电脑上的服务

  **什么时候应勾选"同时代理本地主机流量"：**
  - ✅ 代理服务器运行在本机（`127.0.0.1:1080`）
  - ✅ 安全测试：需要在 Burp Suite / InterceptSuite 中拦截该程序的本地流量
  - ✅ 你的代理已配置为能正确处理本地主机请求
  - ❌ 代理位于其他机器 / IP 上时不要勾选

  由于这是规则级别的设置，你可以只为某个程序（例如浏览器）代理本地流量，而另一个程序（例如 `curl.exe`）的本地连接保持直连。

  **命令行 / 配置文件**：由 `.pbprofile` 中每条规则的 `LocalhostViaProxy` 字段控制。仍可读取只有一个全局 `LocalhostViaProxy` 的旧版配置文件，该值会作为没有单独设置的规则的默认值。

- **自动直连的地址**：以下地址和端口始终绕过代理规则直连，以保证网络稳定：

  **IPv4：**
  - **广播**（`255.255.255.255` 和 `x.x.x.255`）
  - **组播**（`224.0.0.0–239.255.255.255`）
  - **APIPA / 链路本地**（`169.254.0.0/16`）
  - **DHCP 端口**（UDP 67、68）

  **IPv6：**
  - **组播**（`FF00::/8`）：完全取代 IPv4 广播，包括 DHCPv6 组播（`FF02::1:2`）、所有节点（`FF02::1`）、路由器请求等
  - **链路本地**（`FE80::/10`）：不能路由到链路之外，相当于 IPv4 的 APIPA
  - **站点本地（已弃用）**（`FEC0::/10`）：旧设备上仍可能出现
  - **未指定地址**（`::`）：相当于 IPv4 的 `0.0.0.0`
  - **DHCPv6 端口**（UDP 546、547）

  你仍然可以针对这些地址 / 端口创建 **Direct** 或 **Block** 规则来记录或阻止相应流量，但代理规则对它们始终改为直连。

- **IPv6 支持**：ProxyBridge 完整支持 IPv6 的 TCP 和 UDP 流量拦截与转发。IPv6 规则写法与 IPv4 相同，另外支持：
  - 精确地址：`::1`、`2001:db8::1`
  - CIDR：`2001:db8::/32`、`fe80::/10`
  - 范围：`2001:db8::1-2001:db8::ff`
  - 通配符 `*` 匹配所有 IPv4 和 IPv6 地址

- **UDP 代理要求**：UDP 流量只能通过 SOCKS5 代理转发。HTTP 代理无法转发 UDP，只配置了 HTTP 代理时，UDP 会自动直连。

  **UDP 注意事项：**
  - 大多数 SOCKS5 代理不支持 UDP ASSOCIATE（包括 SSH 的 SOCKS5 隧道）
  - SOCKS5 代理必须支持 UDP ASSOCIATE 命令
  - 许多 UDP 应用使用 HTTP/3 和 DTLS 协议，请确认你的代理能处理这些协议
  - **测试**：可以用 [Nexus Proxy](https://github.com/InterceptSuite/nexus-proxy) 测试 ProxyBridge 的 UDP / HTTP3 / DTLS 支持

- **多个代理配置**：最多可同时启用 32 个代理服务器配置，每条规则可以指定一个代理。找不到规则指定的代理时，ProxyBridge 会使用第一个可用的代理。这样无需改动应用就能让不同程序走不同代理。

## 工作原理

ProxyBridge 使用 WinDivert 检查所有 TCP / UDP 数据包，并按照用户规则处理它们。

情况 1：数据包没有匹配任何规则

<p align="center">
  <img src="../img/flow1.png" alt="flow" width="600"/>
</p>

情况 2：数据包匹配了代理规则

<p align="center">
  <img src="../img/flow.png" alt="flow" width="600"/>
</p>

**流量走向：**
1. **应用产生流量**：用户态程序（Chrome、Discord、游戏、服务等）发出 TCP / UDP 数据包
2. **内核拦截**：WinDivert.sys 驱动在内核层拦截所有出站数据包
3. **交给用户态**：WinDivert.dll 接收被拦截的数据包并交给 ProxyBridge
4. **规则判断**：ProxyBridge 检查每个数据包并应用规则：
   - **BLOCK**：丢弃数据包（不能联网）
   - **DIRECT**：原样重新注入（直连）
   - **没有匹配**：原样重新注入（直连）
   - **PROXY**：把目标改为本地 TCP / UDP 中继服务器（34010 / 34011）
5. **代理处理**：对于匹配代理规则的数据包：
   - 中继服务器记录原始目标 IP 和端口
   - 把原始 TCP / UDP 转换为 SOCKS5 / HTTP 代理协议
   - 完成代理认证并转发到代理服务器
6. **代理转发**：代理服务器（Burp Suite / InterceptSuite）把流量转发到原始目标
7. **处理回包**：返回的流量经过中继服务器，恢复原始源 IP / 端口后重新注入

**要点：**
- 所有数据包处理都是透明的，应用完全感知不到
- WinDivert 在内核层工作，数据包到达网络之前就能可靠拦截
- ProxyBridge 的规则引擎可以精细控制哪些流量走代理
- TCP / UDP 中继服务器负责在原始套接字与代理协议之间转换

## 从源码构建

### 构建要求

- Windows 7 或更高版本（64 位）
- 管理员权限（WinDivert 驱动需要）
- Visual Studio 2019 或更高版本（MSVC，推荐）**或** MinGW-w64（GCC）
- WinDivert 2.2.2-A 或更高版本

### 使用 PowerShell 构建脚本（推荐）

```powershell
cd Windows
.\compile.ps1
```

脚本会自动：
- 通过 `vswhere` 找到 Visual Studio
- 编译 `ProxyBridgeCore.dll`（C、MSVC、WinDivert）
- 编译 `ProxyBridge_CLI.exe`（C、MSVC、原生）
- 构建 `ProxyBridge.exe`（C 图形界面、MSVC、单文件）
- 把所有输出复制到 `Windows\output\`

### 手动构建 DLL（MSVC）

```powershell
# 在 Visual Studio 开发者命令提示符中运行
cl /O2 /GL /W4 /D_WIN32_WINNT=0x0601 /DNDEBUG /GS /guard:cf ^
   /I"path\to\windivert\include" ^
   ProxyBridge.c /LD ^
   /link /LTCG /OPT:REF /RELEASE /DYNAMICBASE /NXCOMPAT ^
   WinDivert.lib ws2_32.lib iphlpapi.lib ^
   /OUT:ProxyBridgeCore.dll
```

### 手动构建 DLL（GCC / MinGW-w64）

```powershell
gcc -O2 -Wall -D_WIN32_WINNT=0x0601 -shared ^
    -I"C:\WinDivert-2.2.2-A\include" ^
    ProxyBridge.c ^
    -L"C:\WinDivert-2.2.2-A\x64" -lWinDivert -lws2_32 -liphlpapi ^
    -o ProxyBridgeCore.dll
```

### 手动构建命令行（MSVC）

```powershell
cl /O2 /W4 /D_WIN32_WINNT=0x0601 /DNDEBUG /GS /guard:cf ^
   cli\main.c ^
   /link /RELEASE /DYNAMICBASE /NXCOMPAT /SUBSYSTEM:CONSOLE ^
   winhttp.lib shell32.lib advapi32.lib ^
   /OUT:ProxyBridge_CLI.exe
```

## InterceptSuite

ProxyBridge 把你的流量转发到 SOCKS5 或 HTTP 代理。**[InterceptSuite](https://interceptsuite.com/?utm_source=proxybridge)** 是与之搭配的 MITM SOCKS5 代理服务器，无需修改应用即可拦截和分析其 TCP、UDP、StartTLS、DTLS、TLS 流量。

[**试用 InterceptSuite →**](https://interceptsuite.com/?utm_source=proxybridge)

## 许可证

MIT 许可证，详见 LICENSE 文件。
