# ProxyBridge for Windows

[简体中文](README.md) | **English**

Universal proxy client for Windows applications - route any application through SOCKS5/HTTP proxies without modifying the application.

> **ProxyBridge is a proxy client - it routes your traffic. [InterceptSuite](https://interceptsuite.com/?utm_source=proxybridge) is the MITM SOCKS5 proxy server that lets you inspect it.**
> Point ProxyBridge at InterceptSuite to intercept TCP, UDP, StartTLS, DTLS and TLS traffic from any application. [**Try InterceptSuite →**](https://interceptsuite.com/?utm_source=proxybridge)

## Table of Contents

- [Installation](#installation)
  - [Requirements](#requirements)
  - [Install](#install)
  - [One-step build and install (from source)](#one-step-build-and-install-from-source)
  - [First launch](#first-launch)
- [Quick Start](#quick-start)
- [Using the App](#using-the-app)
  - [The main window](#the-main-window)
  - [Proxy servers](#proxy-servers)
  - [Rules](#rules)
  - [Monitoring traffic](#monitoring-traffic)
  - [Pausing ProxyBridge](#pausing-proxybridge)
  - [Profiles](#profiles)
  - [Settings](#settings)
  - [Troubleshooting](#troubleshooting)
- [Command Line Interface (CLI)](#command-line-interface-cli)
- [Use Cases](#use-cases)
- [Things to Note](#things-to-note)
- [How It Works](#how-it-works)
- [Build from Source](#build-from-source)
- [InterceptSuite](#interceptsuite)
- [License](#license)

## Installation

### Requirements

- Windows 10 or Windows 11, 64-bit (Windows 11 gets rounded corners and the Fluent fonts)
- Administrator rights **once**, to run the installer
- A SOCKS5 or HTTP proxy to send traffic to (for example InterceptSuite, Burp Suite, a SSH `-D` tunnel or a Tor SOCKS port)

### Install

1. Download the latest `ProxyBridge-Setup-X.X.X.exe` from the [download page](https://proxybridge.interceptsuite.com/download/) or the [Releases](https://github.com/InterceptSuite/ProxyBridge/releases) page. Do not use copies from other sites.
2. Run the installer and accept the UAC prompt.
3. The installer:
   - installs ProxyBridge to `C:\Program Files\ProxyBridge` and adds that folder to the system `PATH`
   - installs the **ProxyBridge Service** (`ProxyBridgeSvc`), which owns the WinDivert driver and starts with Windows
   - creates the local group **ProxyBridge Users** and adds the account signed in at the console
   - creates a Start Menu shortcut

### One-step build and install (from source)

To run the latest source, or to make updating easy, use the scripts in this folder:

- Double-click **`install.cmd`** and choose **[1] Install / update** (pull the latest code, build, install silently), **[2] Build only**, **[3] Run portable** or **[4] Uninstall**.
- To update later, double-click **`update.cmd`** (the same as choosing "Install / update").
- The script asks for administrator rights and, when missing, sets up Visual Studio 2022 Build Tools (C++, through winget), WinDivert 2.2.2-A (`C:\WinDivert-2.2.2-A`) and NSIS with the EnVar plugin. Every download is checked against its SHA256.
- Each run writes a log to `logs\`. From PowerShell: `.\install.ps1 -Mode Install -Yes` (no questions), `-NoPull` (keep the current code), `-RunTests` (run the tests before building); see the header of the script.

### First launch

Open **ProxyBridge** from the Start Menu. The app talks to the service, so it runs **without administrator rights** and shows no UAC prompt.

- The first line of the **Activity Log** (活动日志) tab should read `ProxyBridge service started.`
- If Windows says your account is not allowed to use the service, sign out and back in once (new group membership only applies after a new sign-in), or ask an administrator to add you to **ProxyBridge Users**.
- Only one ProxyBridge (GUI or CLI) can run at a time.
- **Portable copy** (unzipped, no installer, no service): `ProxyBridge.exe` restarts itself as administrator and loads `ProxyBridgeCore.dll` from its own folder, so keep the DLL and `WinDivert64.sys` next to it.

## Quick Start

The interface is in Simplified Chinese by default; the English names are in brackets. Switch the language under **设置 (Settings) → 语言 (Language)**.

1. **Add a proxy** - click **代理服务器 (Proxy Servers)** at the top of the window, then **添加... (Add...)**. Enter the address and port (for example `127.0.0.1` and `1080`), choose **SOCKS5** or **HTTP**, click **确定 (OK)**.
2. **Test it** - select the proxy and click **代理测试 (Proxy Test)**. The checker connects to the proxy, then through it to `www.google.com:80` by default, and reports latency (and UDP support for SOCKS5).
3. **Add a rule** - click **规则 (Rules)** at the top, then **添加... (Add...)**. In **应用程序 (Applications)** type a program name such as `chrome.exe` (or click **运行中... (Running...)** to pick one), leave hosts and ports at `*`, choose your proxy under **操作 (Action)**, click **确定 (OK)**.
4. **Check the traffic** - use the program, then open the **网络连接 (Connections)** tab. Each new connection shows the program, the destination and where it went (`Direct`, `Block` or the proxy).
5. **Pause any time** - flip the switch in the top-right corner. The status line turns grey and new connections go out directly until you switch it back on.

## Using the App

### The main window

| Area | What it does |
|---|---|
| **Header** | Status dot and **代理运行中 / 代理已暂停 (Proxy is running / paused)**, the active profile, the number of proxies and of enabled rules |
| **代理服务器 / 规则 buttons** | Open the Proxy Servers and Proxy Rules windows (also in the **代理 (Proxy)** menu) |
| **Switch** (top right) | The main on/off switch - the same as **代理 → 启用 ProxyBridge (Proxy → Enable ProxyBridge)** |
| **网络连接 (Connections)** | One line per new connection: time, program (PID), destination, and how it was routed |
| **活动日志 (Activity Log)** | Messages from ProxyBridge and the engine (start-up, errors, proxy failures) |
| **实时连接 (Live Connections)** | What is being relayed through a proxy right now, with bytes sent and received |
| **Search field** | Filters the current log as you type (all fields, case-insensitive) |

### Proxy servers

Open **代理服务器 (Proxy Servers)**. Up to 32 proxies can be configured, SOCKS5 and HTTP mixed, and every rule chooses which one it uses.

- **添加... / 编辑... / 移除 (Add... / Edit... / Remove)** manage the list; double-click a proxy to edit it.
- In the editor: **名称 (Name)** is optional, **地址 (Address)** takes an IP or a host name (`127.0.0.1`, `proxy.example.com`), **端口 (Port)** is the proxy port, **协议 (Protocol)** is SOCKS5 or HTTP.
- **由代理解析 DNS (Let proxy resolve DNS)**: on, the proxy receives the host name the program looked up (socks5h-style / `CONNECT host:port`); off, it receives the IP address. Turn it off for a proxy that cannot resolve the names your PC can.
- **身份验证 (Authentication)**: tick **启用 (Enable)** and enter the username and password if the proxy needs them.
- **代理测试 (Proxy Test)** opens the Proxy Checker. Change the target host and port and click **重新测试 (Retest)** to try another destination.

### Rules

Open **规则 (Rules)**. Rules are checked **from top to bottom**; the first enabled rule that matches decides what happens. Traffic that matches no rule goes out directly.

| Field | Accepts |
|---|---|
| **名称 (Name)** | Optional label shown in the list |
| **应用程序 (Applications)** | `*` for every program; `chrome.exe`; several separated by `;` (`firefox.exe; chrome.exe`); wildcards (`fire*.exe`); a full path in quotes (`"C:\Tools\app.exe"`). **运行中... (Running...)** lists running programs, **浏览... (Browse...)** picks an `.exe` |
| **目标主机 (Target Hosts)** | `*` or empty for all; IPs `192.168.1.1`; wildcards `192.168.*.*`; ranges `10.10.1.1-10.10.255.255`; CIDR `10.0.0.0/8`; IPv6 `::1`, `2001:db8::/32`; domains `github.com`, `*.github.com`. IPs and domains can be mixed in one list, one entry per line is fine |
| **目标端口 (Target Ports)** | `*` or empty for all; `80; 443`; ranges `8000-9000` |
| **协议 (Protocol)** | TCP, UDP or BOTH |
| **操作 (Action)** | **Direct** (connect normally), **Block** (drop), or one of your proxies |
| **同时代理本地主机流量 (Also proxy localhost traffic)** | Off by default: this rule's connections to `127.0.0.1` / `::1` stay direct. See [Things to Note](#things-to-note) |

Working with the list:

- The check box in front of a rule enables or disables it.
- **克隆 (Clone)** copies the selected rule, **▲ / ▼** move it up or down to change its priority.
- The search box (top right, **Ctrl+F**) shows only the rules that contain **every** word you type, in name, applications, hosts, ports, protocol, action or proxy - for example `chrome github`. **Enter** or **Down** moves into the results, **Esc** clears the search. Moving rules is only possible while no search is active.
- Domain names are learned from the programs' own DNS lookups, so they only match with unencrypted DNS - turn off "Secure DNS" / DNS over HTTPS in browsers.
- UDP can only be relayed through a SOCKS5 proxy that supports UDP ASSOCIATE; with an HTTP proxy, UDP falls back to direct.

### Monitoring traffic

- **网络连接 (Connections)**: by default a connection is listed once per program + destination IP + port + action, so an app that opens 50 connections to the same server gets one line. **设置 → 记录每个连接 (Settings → Log Every Connection)** lists every new TCP connection and UDP flow instead.
- **实时连接 (Live Connections)**: one row per proxied TCP connection or UDP flow with program, target, time, rule and proxy, and bytes sent / received. Finished connections turn grey and stay until you click **清除已关闭 (Clear closed)**. Click a column header to sort. Direct and blocked traffic is not listed here.
- **代理 → 日志过滤器... (Proxy → Log Filters...)**: **Include** filters show only matching connections in the Connections log, **Exclude** filters hide them (excludes win). Fields: process (wildcards such as `chrome*`), IP, port, protocol, action.
- **清除所有日志 (Clear All Logs)** empties the current log. **设置 → 自动清除日志 (Auto Clear Logs)** trims the logs automatically to save memory.
- **设置 → 启用流量日志 (Enable Traffic Logging)** turns the Connections log off entirely; rules keep working.

### Pausing ProxyBridge

Flip the switch in the top-right corner, untick **代理 → 启用 ProxyBridge (Proxy → Enable ProxyBridge)**, or right-click the tray icon and untick the same item. While paused:

- new connections go out directly - proxy rules **and block rules** do not apply
- the header shows **代理已暂停 (Proxy is paused)** and the window title and tray tooltip show **(已暂停 / PAUSED)**
- connections that were already proxied keep working until they end

ProxyBridge always starts enabled; the switch is not remembered between runs.

### Profiles

A profile holds a set of proxies, rules, log filters and the settings in the **设置 (Settings)** menu, and is saved as a `.pbprofile` file in `%APPDATA%\ProxyBridge`. Use them for different jobs (work proxy, test setup, Tor).

- **配置文件 (Profile)** menu: **新建配置 (New Profile)**, **重命名配置 (Rename)**, **删除当前配置 (Delete Current Profile)**, **切换配置 (Switch Profile)**. The profile named `Default` cannot be renamed or deleted.
- **导出配置 / 导入配置 (Export / Import Profile)** save or load a whole profile as a `.pbprofile` file. An imported profile is added under its own name and becomes active.
- The format is shared with macOS and Linux, and the [CLI](#command-line-interface-cli) runs exported profiles directly.

**Profile JSON format** (abridged):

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

In profile files IP entries are saved as `TargetHosts` and domain names as `TargetDomains`.

### Settings

All in the **设置 (Settings)** menu. Everything except **Run at Startup** is saved in the active profile:

| Item | Effect |
|---|---|
| **外观 (Appearance)** | **跟随系统 (Use System Setting)** (default), **浅色 (Light)** or **深色 (Dark)**. With "Use System Setting" the window follows Windows' light/dark app mode as soon as you change it |
| **语言 (Language)** | 中文 (default) or English, applied at once |
| **关闭到系统托盘 (Close to Tray)** | Closing the window keeps ProxyBridge running in the tray; use **退出 (Exit)** in the tray menu to quit |
| **开机时运行 (Run at Startup)** | Starts ProxyBridge hidden in the tray when you sign in |
| **启用流量日志 / 记录每个连接 / 自动清除日志** | See [Monitoring traffic](#monitoring-traffic) |
| **放大文字 / 缩小文字 / 重置文字大小** | Text size; also **Ctrl + mouse wheel**, **Ctrl + +**, **Ctrl + -**, **Ctrl + 0** |

**帮助 (Help)** has the documentation link, **检查更新 (Check for Updates)** and **关于 (About)**. ProxyBridge checks for updates once at start-up; **不再提示 (Don't Ask Again)** in the update dialog turns that off.

### Troubleshooting

| Problem | What to check |
|---|---|
| Activity Log says the service failed to start | Reinstall with the installer; for a portable copy, keep `ProxyBridgeCore.dll` and `WinDivert64.sys` next to `ProxyBridge.exe` and accept the UAC prompt |
| "This account is not allowed to use the ProxyBridge service" | Sign out and back in after installing, or have an administrator add you to **ProxyBridge Users** |
| "ProxyBridge is already running" | Close the other GUI window or the CLI (check the tray) |
| A program is not proxied | Check the program name in **Connections**, that the rule is enabled and no rule above it matches first, and that the switch is on |
| Domain rules do not match | Turn off DNS over HTTPS ("Secure DNS") in the browser; IP rules always work |
| UDP / HTTP3 does not go through the proxy | UDP needs a SOCKS5 proxy with UDP ASSOCIATE; run **代理测试 (Proxy Test)** - test 4 reports UDP support |
| A local app breaks after adding a `*` rule | Leave **Also proxy localhost traffic** off for that rule |

## Command Line Interface (CLI)

<p align="center">
  <img src="../img/Windows/Proxy-CLI.png" alt="ProxyBridge CLI" width="700"/>
  <br/>
  <em>The CLI running a profile</em>
</p>

`ProxyBridge_CLI.exe` is a lightweight native CLI that loads a `.pbprofile` exported from the GUI and runs ProxyBridge headlessly - no GUI required.

### Profile Format

The CLI reads `.pbprofile` files exported directly from the GUI (**Profile → Export Profile**). These are JSON files containing proxy server configurations and routing rules. See the [Profile JSON Format](#profiles) section above for the schema.

**Key profile fields read by the CLI:**

| Field | Description |
|---|---|
| `ProxyConfigs[]` | Array of proxy servers (SOCKS5 or HTTP, up to 32) |
| `ProxyRules[]` | Array of routing rules (up to 256) |
| `ProxyRules[].LocalhostViaProxy` | Per rule: also proxy `127.x.x.x` / `::1` traffic that matches this rule (default `false`) |
| `IsTrafficLoggingEnabled` | Enable/disable connection logging |
| `ProxyConfigId` | Per-rule proxy assignment (maps to `ProxyConfigs[].Id`) |

### Basic Usage

```powershell
# Run a profile (requires Administrator)
ProxyBridge_CLI.exe --profile C:\Users\user\myconfig.pbprofile

# Run with connection logging
ProxyBridge_CLI.exe --profile myconfig.pbprofile --verbose 2

# Run with full log and connection output
ProxyBridge_CLI.exe --profile myconfig.pbprofile --verbose 3

# Check for updates (does not require Administrator)
ProxyBridge_CLI.exe --update

# Show version
ProxyBridge_CLI.exe --version

# Show help
ProxyBridge_CLI.exe --help
```

### Command Line Options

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

**Notes:**
- `--profile` requires Administrator (WinDivert kernel driver)
- `--update` and `--version` do not require Administrator
- Press `Ctrl+C` to stop ProxyBridge cleanly
- The CLI and `ProxyBridgeCore.dll` must be in the same directory

## Use Cases

- Redirect proxy-unaware applications (games, desktop apps) through InterceptSuite/Burp Suite for security testing
- Route specific applications through Tor, SOCKS5, or HTTP proxies
- Intercept and analyze traffic from applications that don't support proxy configuration
- Route different applications through different proxy servers simultaneously
- Test application behavior under different network conditions
- Analyze IPv4 and IPv6 protocols and communication patterns



## Things to Note

- **Localhost Traffic Handling**: Localhost traffic (`127.0.0.0/8` and IPv6 `::1`) is handled **per rule** with the **Also proxy localhost traffic** checkbox in the rule editor (off by default):

  **Default Behavior (checkbox off):**
  - Connections to localhost that match the rule are sent directly, not through the proxy
  - Other traffic from the same application still follows the rule as usual
  - This is the recommended setting for most rules

  **Why localhost should stay local:**
  - **Security**: Most proxy servers reject localhost traffic to prevent SSRF (Server-Side Request Forgery) attacks
  - **Compatibility**: Many applications run local services that must stay on your machine:
    - NVIDIA GeForce Experience (local API servers)
    - Chrome/Edge DevTools (`127.0.0.1:9222` debugging protocol)
    - Development servers (localhost web/database servers)
    - Inter-process communication (IPC) using TCP/UDP on `127.0.0.1`
  - **Routing Issues**: When localhost traffic goes to a remote proxy, the proxy server cannot reach services running on YOUR machine

  **When to tick "Also proxy localhost traffic" on a rule:**
  - ✅ Proxy server is running on the same machine (`127.0.0.1:1080`)
  - ✅ Security testing: Intercepting that application's localhost traffic in Burp Suite/InterceptSuite
  - ✅ Your proxy is configured to handle localhost requests properly
  - ❌ Do NOT tick it if the proxy is on a different machine/IP address

  Because the setting belongs to the rule, you can proxy localhost traffic for one application (for example your browser) while another (for example `curl.exe`) keeps its local connections direct.

  **CLI / profiles:** Controlled by the `LocalhostViaProxy` field of each rule in the `.pbprofile` file. Older profiles with a single global `LocalhostViaProxy` are still read; that value becomes the default for rules that have no setting of their own.

- **Automatic Direct Routing**: Certain addresses and ports always bypass proxy rules and use direct connection to preserve network stability:

  **IPv4:**
  - **Broadcast** (`255.255.255.255` and `x.x.x.255`) - Network broadcast
  - **Multicast** (`224.0.0.0–239.255.255.255`) - Group communication
  - **APIPA / Link-local** (`169.254.0.0/16`) - Automatic Private IP Addressing
  - **DHCP ports** (UDP 67, 68) - Dynamic Host Configuration Protocol

  **IPv6:**
  - **Multicast** (`FF00::/8`) - Replaces IPv4 broadcast entirely; includes DHCPv6 multicast (`FF02::1:2`), all-nodes (`FF02::1`), router solicitation, etc.
  - **Link-local** (`FE80::/10`) - Cannot be routed off-link; equivalent to IPv4 APIPA
  - **Site-local (deprecated)** (`FEC0::/10`) - Still seen on older equipment
  - **Unspecified** (`::`) - Equivalent to IPv4 `0.0.0.0`
  - **DHCPv6 ports** (UDP 546, 547) - Dynamic Host Configuration Protocol for IPv6

  You can still create rules with **DIRECT** or **BLOCK** actions targeting these addresses/ports to explicitly log or block such traffic, but **PROXY** is always overridden to **DIRECT** for them.

- **IPv6 Support**: ProxyBridge fully supports IPv6 traffic interception and routing for both TCP and UDP. IPv6 rules use the same format as IPv4 with additional notation:
  - Exact address: `::1`, `2001:db8::1`
  - CIDR: `2001:db8::/32`, `fe80::/10`
  - Range: `2001:db8::1-2001:db8::ff`
  - Wildcard `*` matches all IPv4 and IPv6 addresses

- **UDP Proxy Requirements**: UDP traffic only works when a SOCKS5 proxy is configured. HTTP proxies cannot relay UDP traffic - ProxyBridge will automatically fall back to direct for UDP when only an HTTP proxy is configured.

  **Important UDP Considerations**:
  - Most SOCKS5 proxies do not support UDP ASSOCIATE (including SSH SOCKS5 tunnels)
  - The SOCKS5 proxy must support the UDP ASSOCIATE command
  - Many UDP applications use HTTP/3 and DTLS protocols - ensure your proxy handles these
  - **Testing**: Try [Nexus Proxy](https://github.com/InterceptSuite/nexus-proxy) to test ProxyBridge UDP/HTTP3/DTLS support

- **Multiple Proxy Configurations**: Up to 32 proxy server configurations can be active simultaneously. Rules can each be assigned to a specific proxy config. If the assigned config is not found, ProxyBridge falls back to the first available config. This allows routing different apps through different proxies without any application-side configuration.

## How It Works

ProxyBridge use Windivert to inspect all TCP/UDP packets and use rules from user to perform action on them

Case 1: Packet does not match any rules

<p align="center">
  <img src="../img/flow1.png" alt="flow" width="600"/>
</p>


Case 2: Packet match with proxy rule


<p align="center">
  <img src="../img/flow.png" alt="flow" width="600"/>
</p>

**Traffic Flow:**
1. **Applications Generate Traffic** - User-mode applications (Chrome, Discord, Games, Services) create TCP/UDP packets
2. **Kernel Interception** - WinDivert.sys driver intercepts ALL outbound packets at kernel level
3. **User-Mode Delivery** - WinDivert.dll receives intercepted packets and delivers them to ProxyBridge
4. **Rule Evaluation** - ProxyBridge inspects each packet and applies configured rules:
   - **BLOCK** → Packet is dropped (no network access)
   - **DIRECT** → Packet is re-injected unchanged (direct connection)
   - **NO MATCH** → Packet is re-injected unchanged (direct connection)
   - **PROXY** → Packet destination is modified to TCP/UDP relay servers (34010/34011)
5. **Proxy Processing** - For PROXY-matched packets:
   - Relay servers store original destination IP and port
   - Convert raw TCP/UDP to SOCKS5/HTTP proxy protocol
   - Perform proxy authentication and forward to proxy server
6. **Proxy Forwarding** - Proxy server (Burp Suite/InterceptSuite) forwards traffic to original destination
7. **Response Handling** - Return traffic flows back through relay servers, which restore original source IP/port before re-injection

**Key Points:**
- All packet manipulation happens transparently - applications remain completely unaware
- WinDivert operates at kernel level for reliable interception before packets reach the network
- ProxyBridge rule engine provides granular control over which traffic gets proxied
- TCP/UDP relay servers handle protocol conversion between raw sockets and proxy protocols


## Build from Source

### Build requirements

- Windows 7 or later (64-bit)
- Administrator privileges (required for WinDivert driver)
- Visual Studio 2019 or later (MSVC - recommended) **or** MinGW-w64 (GCC)
- WinDivert 2.2.2-A or later

### Using the PowerShell Build Script (Recommended)

```powershell
cd Windows
.\compile.ps1
```

The script automatically:
- Locates your Visual Studio installation via `vswhere`
- Compiles `ProxyBridgeCore.dll` (C, MSVC, WinDivert)
- Compiles `ProxyBridge_CLI.exe` (C, MSVC, native)
- Builds `ProxyBridge.exe` (C GUI, MSVC, self-contained)
- Copies all outputs to `Windows\output\`

### Manual Build - DLL (MSVC)

```powershell
# From a Visual Studio Developer Command Prompt
cl /O2 /GL /W4 /D_WIN32_WINNT=0x0601 /DNDEBUG /GS /guard:cf ^
   /I"path\to\windivert\include" ^
   ProxyBridge.c /LD ^
   /link /LTCG /OPT:REF /RELEASE /DYNAMICBASE /NXCOMPAT ^
   WinDivert.lib ws2_32.lib iphlpapi.lib ^
   /OUT:ProxyBridgeCore.dll
```

### Manual Build - DLL (GCC / MinGW-w64)

```powershell
gcc -O2 -Wall -D_WIN32_WINNT=0x0601 -shared ^
    -I"C:\WinDivert-2.2.2-A\include" ^
    ProxyBridge.c ^
    -L"C:\WinDivert-2.2.2-A\x64" -lWinDivert -lws2_32 -liphlpapi ^
    -o ProxyBridgeCore.dll
```

### Manual Build - CLI (MSVC)

```powershell
cl /O2 /W4 /D_WIN32_WINNT=0x0601 /DNDEBUG /GS /guard:cf ^
   cli\main.c ^
   /link /RELEASE /DYNAMICBASE /NXCOMPAT /SUBSYSTEM:CONSOLE ^
   winhttp.lib shell32.lib advapi32.lib ^
   /OUT:ProxyBridge_CLI.exe
```

## InterceptSuite

ProxyBridge routes your traffic through a SOCKS5 or HTTP proxy. **[InterceptSuite](https://interceptsuite.com/?utm_source=proxybridge)** is the MITM SOCKS5 proxy server to pair it with - intercept and analyze TCP, UDP, StartTLS, DTLS, TLS traffic from any application without modifying it.

[**Try InterceptSuite →**](https://interceptsuite.com/?utm_source=proxybridge)

## License

MIT License - See LICENSE file for details
