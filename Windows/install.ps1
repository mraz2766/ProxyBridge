<#
.SYNOPSIS
  ProxyBridge for Windows: one-step build, install, update and uninstall.

.DESCRIPTION
  Run it from the Windows folder of a ProxyBridge checkout (double-click install.cmd, or run
  install.ps1 in PowerShell). Without arguments it shows a menu. It:

    1. updates the source code (git pull --ff-only, as the normal user, only for a git checkout)
    2. installs what the build needs when missing:
         - Visual Studio 2022 Build Tools with the C++ workload (winget)
         - WinDivert 2.2.2-A in C:\WinDivert-2.2.2-A (download, SHA256 checked)
         - NSIS + the EnVar plugin, for the installer (winget / download, SHA256 checked)
    3. builds everything with compile.ps1 (output in Windows\output, installer included)
    4. installs or updates ProxyBridge with the freshly built installer (silent)

  Everything after step 1 needs administrator rights; the script asks for them (UAC) itself.
  A log of each run is written to Windows\logs.

.PARAMETER Mode      Install (build + install/update), Build (build only), Portable (build, then run
                     output\ProxyBridge.exe without installing) or Uninstall. Omit it to get the menu.
.PARAMETER NoPull    Do not update the source code first.
.PARAMETER RunTests  Run the non-GUI test suite before building.
.PARAMETER Yes       Do not ask for confirmation and do not wait for Enter at the end.

.EXAMPLE
  .\install.ps1                      # menu
  .\install.ps1 -Mode Install -Yes   # update the code, build and install, no questions
  .\install.ps1 -Mode Build -NoPull  # just build the current code
#>
param(
    [ValidateSet('Install', 'Build', 'Portable', 'Uninstall')]
    [string]$Mode = '',
    [switch]$NoPull,
    [switch]$RunTests,
    [switch]$Yes,
    [switch]$Elevated      # internal: set on the relaunch as administrator
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'          # Invoke-WebRequest is much faster without the progress bar
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$WinRoot  = $PSScriptRoot                         # ...\Windows
$RepoRoot = Split-Path -Parent $WinRoot

# Downloads, pinned to the same versions and hashes as the CI build (.github/workflows/build-windows.yml)
$WinDivertDir  = 'C:\WinDivert-2.2.2-A'
$WinDivertUrl  = 'https://github.com/basil00/WinDivert/releases/download/v2.2.2/WinDivert-2.2.2-A.zip'
$WinDivertHash = '63CB41763BB4B20F600B6DE04E991A9C2BE73279E317D4D82F237B150C5F3F15'
$EnVarUrl      = 'https://nsis.sourceforge.io/mediawiki/images/7/7f/EnVar_plugin.zip'
$EnVarHash     = 'E9AA92DE351345ED82795251D838F1AE9041BA35AF9D381A5780C7843B01F56A'
$NsisDir       = "${env:ProgramFiles(x86)}\NSIS"
$MakeNsis      = Join-Path $NsisDir 'Bin\makensis.exe'   # the path compile.ps1 looks for
$VsWhere       = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$InstallDir    = Join-Path $env:ProgramFiles 'ProxyBridge'
$UninstKey     = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\ProxyBridge'

# ---------------------------------------------------------------------------------------------
# output helpers

function Say-Step([string]$text) { Write-Host ''; Write-Host "==> $text" -ForegroundColor Cyan }
function Say-Ok([string]$text)   { Write-Host "    $text" -ForegroundColor Green }
function Say-Info([string]$text) { Write-Host "    $text" -ForegroundColor Gray }
function Say-Warn([string]$text) { Write-Host "    $text" -ForegroundColor Yellow }
function Fail([string]$text)     { throw $text }

function Confirm-Step([string]$question) {
    if ($Yes) { return $true }
    $a = Read-Host "    $question [Y/n]"
    return ($a -eq '' -or $a -match '^(y|yes|是)$')
}

function Wait-Exit {
    if (-not $Yes) { Write-Host ''; Read-Host '按回车键关闭窗口' | Out-Null }
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function New-TempDir {
    $d = Join-Path $env:TEMP ('ProxyBridge-setup-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $d | Out-Null
    return $d
}

# Downloads $url to $file and checks its SHA256 against $hash; a mismatch deletes the file and stops.
function Get-Verified([string]$url, [string]$file, [string]$hash) {
    Say-Info "下载 $url"
    Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing
    $actual = (Get-FileHash $file -Algorithm SHA256).Hash
    if ($actual -ne $hash) {
        Remove-Item $file -Force -ErrorAction SilentlyContinue
        Fail "文件校验失败（SHA256 不一致），已删除：$url`n    期望 $hash`n    实际 $actual"
    }
    Say-Ok '下载完成，SHA256 校验通过'
}

function Test-Winget { return [bool](Get-Command winget.exe -ErrorAction SilentlyContinue) }

function Install-WithWinget([string]$id, [string]$name, [string[]]$extra) {
    if (-not (Test-Winget)) {
        Fail "需要安装 $name，但系统里没有 winget。请从 Microsoft Store 安装“应用安装程序”(App Installer)，或手动安装 $name 后重新运行本脚本。"
    }
    Say-Info "通过 winget 安装 $name（可能需要几分钟）..."
    $wargs = @('install', '--id', $id, '-e', '--accept-package-agreements', '--accept-source-agreements') + $extra
    & winget.exe @wargs | Out-Host
    if ($LASTEXITCODE -ne 0) { Fail "winget 安装 $name 失败（退出码 $LASTEXITCODE）。" }
}

function Get-SourceVersion {
    $nsi = Get-Content (Join-Path $WinRoot 'installer\ProxyBridge.nsi') -Raw
    if ($nsi -match '!define PRODUCT_VERSION "([^"]+)"') { return $Matches[1] }
    return '?'
}

function Get-InstalledVersion {
    $k = Get-ItemProperty -Path $UninstKey -ErrorAction SilentlyContinue
    if ($k -and $k.DisplayVersion) { return [string]$k.DisplayVersion }
    if (Test-Path (Join-Path $InstallDir 'ProxyBridge.exe')) { return '（版本未知）' }
    return $null
}

function Stop-ProxyBridge {
    $p = Get-Process -Name 'ProxyBridge', 'ProxyBridge_CLI' -ErrorAction SilentlyContinue
    if ($p) {
        Say-Info '关闭正在运行的 ProxyBridge...'
        $p | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
}

# Starts a program as the signed-in user (not elevated), through Explorer.
function Start-AsUser([string]$exe) {
    Start-Process -FilePath "$env:SystemRoot\explorer.exe" -ArgumentList "`"$exe`""
}

# ---------------------------------------------------------------------------------------------
# steps

function Update-Source {
    Say-Step '更新源代码'
    if ($NoPull) { Say-Info '已跳过（-NoPull）'; return }
    if (-not (Test-Path (Join-Path $RepoRoot '.git'))) { Say-Info '不是 git 仓库（可能是下载的压缩包），跳过更新。'; return }
    if (-not (Get-Command git.exe -ErrorAction SilentlyContinue)) { Say-Warn '没有找到 git，跳过更新。安装 Git 后可自动拉取最新代码：winget install Git.Git'; return }
    Push-Location $RepoRoot
    try {
        $branch = (& git rev-parse --abbrev-ref HEAD).Trim()
        $dirty = & git status --porcelain --untracked-files=no
        if ($dirty) { Say-Warn "工作区有未提交的修改，为避免冲突跳过 git pull（分支 $branch）。"; return }
        $upstream = & git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>$null
        if (-not $upstream) { Say-Warn "分支 $branch 没有跟踪的远程分支，跳过 git pull。"; return }
        Say-Info "git pull --ff-only（$branch ← $upstream）"
        $before = (& git rev-parse HEAD).Trim()
        & git pull --ff-only | Out-Host
        if ($LASTEXITCODE -ne 0) { Say-Warn 'git pull 失败（可能本地和远程分叉了），继续使用当前代码构建。'; return }
        $after = (& git rev-parse HEAD).Trim()
        if ($before -eq $after) { Say-Ok '已经是最新代码' } else { Say-Ok ("已更新到 " + (& git log -1 --format='%h %s')) }
    } finally { Pop-Location }
}

function Ensure-BuildTools {
    Say-Step '检查 Visual Studio C++ 构建工具'
    $vs = $null
    if (Test-Path $VsWhere) {
        $vs = & $VsWhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    }
    if ($vs) { Say-Ok "已找到：$vs"; return }
    Say-Warn '未安装 C++ 构建工具（约需 3-6 GB 磁盘空间，下载时间取决于网速）。'
    if (-not (Confirm-Step '现在通过 winget 安装 Visual Studio 2022 Build Tools？')) { Fail '缺少 C++ 构建工具，无法构建。' }
    Install-WithWinget 'Microsoft.VisualStudio.2022.BuildTools' 'Visual Studio 2022 Build Tools' @(
        '--override', '--quiet --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended')
    $vs = $null
    if (Test-Path $VsWhere) {
        $vs = & $VsWhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    }
    if (-not $vs) { Fail '构建工具安装后仍未检测到 C++ 工具集，请重启电脑后再运行本脚本。' }
    Say-Ok "安装完成：$vs"
}

function Ensure-WinDivert {
    Say-Step '检查 WinDivert 2.2.2-A'
    if (Test-Path (Join-Path $WinDivertDir 'include\windivert.h')) { Say-Ok "已找到：$WinDivertDir"; return }
    $tmp = New-TempDir
    try {
        $zip = Join-Path $tmp 'WinDivert.zip'
        Get-Verified $WinDivertUrl $zip $WinDivertHash
        Expand-Archive -Path $zip -DestinationPath 'C:\' -Force
    } finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    if (-not (Test-Path (Join-Path $WinDivertDir 'include\windivert.h'))) { Fail "解压后没有找到 $WinDivertDir" }
    Say-Ok "已安装到 $WinDivertDir"
}

function Ensure-Nsis {
    Say-Step '检查 NSIS（用于生成安装包）'
    if (-not (Test-Path $MakeNsis)) {
        Install-WithWinget 'NSIS.NSIS' 'NSIS' @('--silent')
        if (-not (Test-Path $MakeNsis)) { Fail "NSIS 安装后没有找到 $MakeNsis" }
    }
    Say-Ok "已找到：$MakeNsis"
    $plugin = Join-Path $NsisDir 'Plugins\x86-unicode\EnVar.dll'
    if (Test-Path $plugin) { Say-Ok 'EnVar 插件已安装'; return }
    $tmp = New-TempDir
    try {
        $zip = Join-Path $tmp 'EnVar.zip'
        Get-Verified $EnVarUrl $zip $EnVarHash
        $dst = Join-Path $tmp 'EnVar'
        Expand-Archive -Path $zip -DestinationPath $dst -Force
        Copy-Item (Join-Path $dst 'Plugins\x86-unicode\EnVar.dll') -Destination $plugin -Force
    } finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    Say-Ok 'EnVar 插件已安装'
}

# Runs another script of this folder in a fresh 64-bit Windows PowerShell and returns its exit code.
function Invoke-Child([string]$script, [string[]]$arguments) {
    $ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    # Out-Host: the child's output goes to the console (and the log), not into this function's return value
    & $ps -NoProfile -ExecutionPolicy Bypass -File (Join-Path $WinRoot $script) @arguments | Out-Host
    return $LASTEXITCODE
}

function Invoke-Tests {
    Say-Step '运行测试（不含需要桌面的 GUI 测试）'
    Push-Location $WinRoot
    try { $rc = Invoke-Child 'tests\run_tests.ps1' @('-SkipUi', '-WinDivertPath', $WinDivertDir) } finally { Pop-Location }
    if ($rc -ne 0) { Fail "测试未通过（退出码 $rc），已停止。日志在 Windows\tests\out。" }
    Say-Ok '测试通过'
}

function Invoke-Build([bool]$withInstaller) {
    Say-Step ("构建 ProxyBridge " + (Get-SourceVersion))
    Stop-ProxyBridge          # a running output\ProxyBridge.exe would lock the files compile.ps1 replaces
    Push-Location $WinRoot
    try { $rc = Invoke-Child 'compile.ps1' @('-NoSign') } finally { Pop-Location }
    $out = Join-Path $WinRoot 'output'
    foreach ($f in 'ProxyBridge.exe', 'ProxyBridgeCore.dll', 'ProxyBridgeSvc.exe', 'ProxyBridge_CLI.exe') {
        if (-not (Test-Path (Join-Path $out $f))) { Fail "构建失败：output 中缺少 $f（compile.ps1 退出码 $rc）。" }
    }
    Say-Ok "构建完成：$out"
    if ($withInstaller) {
        $setup = Get-ChildItem -Path $out -Filter 'ProxyBridge-Setup-*.exe' -ErrorAction SilentlyContinue |
                 Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if (-not $setup) { Fail '没有生成安装包（检查 NSIS 和 EnVar 插件）。' }
        Say-Ok "安装包：$($setup.FullName)"
        return $setup.FullName
    }
    return $null
}

function Install-Built([string]$setup) {
    Say-Step '安装 / 更新 ProxyBridge'
    $old = Get-InstalledVersion
    if ($old) { Say-Info "当前已安装：$old，将更新为 $(Get-SourceVersion)" } else { Say-Info '首次安装' }
    Stop-ProxyBridge
    $p = Start-Process -FilePath $setup -ArgumentList '/S' -Wait -PassThru
    if ($p.ExitCode -ne 0) { Fail "安装程序返回错误（退出码 $($p.ExitCode)）。" }
    if (-not (Test-Path (Join-Path $InstallDir 'ProxyBridge.exe'))) { Fail "安装后没有找到 $InstallDir\ProxyBridge.exe" }
    Say-Ok "已安装到 $InstallDir"

    $svc = Get-Service -Name 'ProxyBridgeSvc' -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -eq 'Running') { Say-Ok 'ProxyBridge 服务正在运行' }
    elseif ($svc) { Say-Warn "ProxyBridge 服务状态：$($svc.Status)" }
    else { Say-Warn '没有找到 ProxyBridge 服务（ProxyBridgeSvc）' }

    # the installer adds the console user to "ProxyBridge Users"; the current sign-in does not have it yet
    $groups = (& whoami.exe /groups) -join "`n"
    if ($groups -notmatch 'ProxyBridge Users') {
        Say-Warn '首次安装后请注销并重新登录一次 Windows，账户才能使用 ProxyBridge 服务。'
        return
    }
    if (Confirm-Step '现在打开 ProxyBridge？') { Start-AsUser (Join-Path $InstallDir 'ProxyBridge.exe') }
}

function Uninstall-App {
    Say-Step '卸载 ProxyBridge'
    $uninst = Join-Path $InstallDir 'uninst.exe'
    if (-not (Test-Path $uninst)) { Say-Info '没有找到已安装的 ProxyBridge。'; return }
    if (-not (Confirm-Step "确定卸载 $InstallDir 中的 ProxyBridge？配置文件（%APPDATA%\ProxyBridge）会保留。")) { Say-Info '已取消'; return }
    Stop-ProxyBridge
    Start-Process -FilePath $uninst -ArgumentList '/S' -Wait | Out-Null
    # the NSIS uninstaller copies itself to %TEMP% and returns at once; wait for the files to go
    for ($i = 0; $i -lt 60 -and (Test-Path (Join-Path $InstallDir 'ProxyBridge.exe')); $i++) { Start-Sleep -Seconds 1 }
    if (Test-Path (Join-Path $InstallDir 'ProxyBridge.exe')) { Say-Warn '部分文件可能要重启后才会删除。' } else { Say-Ok '已卸载' }
}

function Run-Portable {
    Say-Step '便携运行'
    $exe = Join-Path $WinRoot 'output\ProxyBridge.exe'
    Say-Info "程序位于 $exe。未安装服务时，它会请求管理员权限并直接加载同目录的驱动。"
    if (Get-Service -Name 'ProxyBridgeSvc' -ErrorAction SilentlyContinue) {
        Say-Warn '注意：系统里已安装 ProxyBridge 服务，便携版会连接到已安装的服务（引擎版本需一致）。'
    }
    if (Confirm-Step '现在运行？') { Start-AsUser $exe }
}

function Select-Mode {
    Write-Host ''
    Write-Host '  ProxyBridge for Windows  一键构建 / 安装' -ForegroundColor White
    Write-Host '  ----------------------------------------'
    $inst = Get-InstalledVersion
    if ($inst) { Write-Host "  已安装版本：$inst" -ForegroundColor Gray } else { Write-Host '  尚未安装' -ForegroundColor Gray }
    Write-Host "  源码版本：  $(Get-SourceVersion)" -ForegroundColor Gray
    Write-Host ''
    Write-Host '  [1] 安装 / 更新（拉取最新代码、构建并安装，推荐）'
    Write-Host '  [2] 只构建（生成 Windows\output 和安装包，不安装）'
    Write-Host '  [3] 便携运行（构建后直接运行，不安装）'
    Write-Host '  [4] 卸载'
    Write-Host '  [Q] 退出'
    Write-Host ''
    switch ((Read-Host '  请选择').Trim().ToUpper()) {
        '1' { return 'Install' }
        '2' { return 'Build' }
        '3' { return 'Portable' }
        '4' { return 'Uninstall' }
        default { return '' }
    }
}

# ---------------------------------------------------------------------------------------------
# main

# compile.ps1 builds for the bitness of the PowerShell running it: always use the 64-bit one
if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
    $ps64 = "$env:SystemRoot\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
    $pass = New-Object System.Collections.Generic.List[string]
    foreach ($a in '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath) { $pass.Add($a) }
    if ($Mode)     { $pass.Add('-Mode'); $pass.Add($Mode) }
    if ($NoPull)   { $pass.Add('-NoPull') }
    if ($RunTests) { $pass.Add('-RunTests') }
    if ($Yes)      { $pass.Add('-Yes') }
    if ($Elevated) { $pass.Add('-Elevated') }
    & $ps64 $pass.ToArray()
    exit $LASTEXITCODE
}
if (-not [Environment]::Is64BitOperatingSystem) {
    Write-Host 'ProxyBridge 只支持 64 位 Windows。' -ForegroundColor Red
    Wait-Exit; exit 1
}

try {
    if (-not $Mode) { $Mode = Select-Mode }
    if (-not $Mode) { exit 0 }

    if (-not (Test-Admin)) {
        # git runs as the normal user (so the checkout keeps its owner), everything else elevated
        if ($Mode -ne 'Uninstall') { Update-Source }
        Say-Step '请求管理员权限（UAC）...'
        $argList = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Mode $Mode -NoPull -Elevated"
        if ($RunTests) { $argList += ' -RunTests' }
        if ($Yes) { $argList += ' -Yes' }
        try {
            $p = Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList $argList -Verb RunAs -Wait -PassThru
        } catch {
            Fail '没有获得管理员权限，已取消。'
        }
        exit $p.ExitCode
    }

    $logDir = Join-Path $WinRoot 'logs'
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    $log = Join-Path $logDir ('install-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
    Start-Transcript -Path $log | Out-Null

    if (-not $Elevated -and $Mode -ne 'Uninstall') { Update-Source }   # started elevated directly

    switch ($Mode) {
        'Uninstall' { Uninstall-App }
        default {
            Ensure-BuildTools
            Ensure-WinDivert
            if ($Mode -ne 'Portable') { Ensure-Nsis }
            if ($RunTests) { Invoke-Tests }
            $setup = Invoke-Build ($Mode -eq 'Install' -or $Mode -eq 'Build')
            if ($Mode -eq 'Install')  { Install-Built $setup }
            if ($Mode -eq 'Portable') { Run-Portable }
        }
    }
    Write-Host ''
    Write-Host '完成。' -ForegroundColor Green
    Write-Host "日志：$log" -ForegroundColor DarkGray
    Stop-Transcript | Out-Null
    Wait-Exit
    exit 0
}
catch {
    Write-Host ''
    Write-Host "出错：$($_.Exception.Message)" -ForegroundColor Red
    if ($log) { Write-Host "日志：$log" -ForegroundColor DarkGray; try { Stop-Transcript | Out-Null } catch { } }
    Wait-Exit
    exit 1
}
