<#
.SYNOPSIS
    为 Windows 上的 Google Antigravity 桌面端配置独立 Clash 代理启动脚本和快捷方式（无需开启系统代理）。

.EXAMPLE
    .\install.ps1
    交互式安装，自动检测 Clash 端口与 Antigravity 安装路径。

.EXAMPLE
    .\install.ps1 -NonInteractive
    全自动无交互安装（适合自动化脚本或 AI Agent 直接执行）。

.EXAMPLE
    .\install.ps1 -Port 7897 -NonInteractive
    指定固定 Clash 端口 7897 进行安装。
#>
[CmdletBinding()]
param(
    [string]$Port = "",
    [string]$ProxyHost = "127.0.0.1",
    [string]$AntigravityExe = "",
    [string]$InstallDir = "",
    [switch]$FixPort,
    [switch]$NoDesktopShortcut,
    [switch]$NoStartMenuShortcut,
    [switch]$NonInteractive
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($InstallDir)) {
    $InstallDir = Join-Path $env:LOCALAPPDATA "AntigravityProxy"
}

function Test-ValidPort {
    param([string]$Value)
    $num = 0
    return ([int]::TryParse($Value, [ref]$num) -and $num -ge 1 -and $num -le 65535)
}

function Find-AntigravityExe {
    param([string]$CustomPath)

    if (-not [string]::IsNullOrWhiteSpace($CustomPath)) {
        if (Test-Path -LiteralPath $CustomPath) {
            return (Resolve-Path -LiteralPath $CustomPath).Path
        }
        throw "指定的 Antigravity.exe 路径不存在: $CustomPath"
    }

    $candidates = @(
        (Join-Path $env:LOCALAPPDATA "Programs\antigravity\Antigravity.exe"),
        (Join-Path $env:ProgramFiles "Antigravity\Antigravity.exe"),
        (Join-Path ${env:ProgramFiles(x86)} "Antigravity\Antigravity.exe")
    )

    foreach ($p in $candidates) {
        try {
            if ($p -and (Test-Path -LiteralPath $p -ErrorAction SilentlyContinue)) {
                return $p
            }
        } catch {
            # ignore inaccessible path
        }
    }

    # 尝试从现有开始菜单快捷方式读取
    try {
        $startMenuPrograms = [Environment]::GetFolderPath("Programs")
        $existingLnk = Join-Path $startMenuPrograms "Antigravity.lnk"
        if (Test-Path -LiteralPath $existingLnk -ErrorAction SilentlyContinue) {
            $wsh = New-Object -ComObject WScript.Shell
            $sc = $wsh.CreateShortcut($existingLnk)
            if ($sc.TargetPath -and (Test-Path -LiteralPath $sc.TargetPath -ErrorAction SilentlyContinue)) {
                return $sc.TargetPath
            }
        }
    } catch {
        # ignore
    }

    return $null
}

function Get-ClashConfigPort {
    $candidates = @(
        @{ Name = "Clash Verge Rev"; Path = (Join-Path $env:APPDATA "io.github.clash-verge-rev.clash-verge-rev\clash-verge.yaml") },
        @{ Name = "Clash Verge Rev"; Path = (Join-Path $env:APPDATA "io.github.clash-verge-rev.clash-verge-rev\verge.yaml") },
        @{ Name = "Clash Verge";     Path = (Join-Path $env:APPDATA "io.github.zzzgydi.clash-verge\clash-verge.yaml") },
        @{ Name = "Clash Verge";     Path = (Join-Path $env:APPDATA "io.github.zzzgydi.clash-verge\verge.yaml") },
        @{ Name = "Clash Nyanpasu";  Path = (Join-Path $env:APPDATA "clash-nyanpasu\clash-config.yaml") },
        @{ Name = "Mihomo Party";    Path = (Join-Path $env:APPDATA "mihomo-party\mihomo.yaml") },
        @{ Name = "Clash Party";     Path = (Join-Path $env:APPDATA "clash-party\mihomo.yaml") },
        @{ Name = "Clash for Windows"; Path = (Join-Path $env:APPDATA "clash_win\config.yaml") },
        @{ Name = "Clash CLI";       Path = (Join-Path $env:USERPROFILE ".config\clash\config.yaml") }
    )

    $found = @()
    foreach ($item in $candidates) {
        try {
            if (Test-Path -LiteralPath $item.Path -ErrorAction SilentlyContinue) {
                $lines = Get-Content -LiteralPath $item.Path -TotalCount 250 -ErrorAction SilentlyContinue
                $mixedPort = $null
                $httpPort = $null
                foreach ($line in $lines) {
                    $trim = $line.Trim()
                    if ($trim -match '^(?i)(mixed-port|verge_mixed_port)\s*:\s*["'']?(\d{1,5})["'']?') {
                        if (Test-ValidPort $Matches[2]) {
                            $mixedPort = $Matches[2]
                            break
                        }
                    } elseif ($null -eq $httpPort -and $trim -match '^(?i)port\s*:\s*["'']?(\d{1,5})["'']?') {
                        if (Test-ValidPort $Matches[2]) {
                            $httpPort = $Matches[2]
                        }
                    }
                }
                $portVal = if ($mixedPort) { $mixedPort } else { $httpPort }
                if ($portVal) {
                    $fi = Get-Item -LiteralPath $item.Path
                    $found += [PSCustomObject]@{
                        Client        = $item.Name
                        Port          = $portVal
                        Path          = $item.Path
                        LastWriteTime = $fi.LastWriteTime
                    }
                }
            }
        } catch {
            # ignore unreadable config
        }
    }

    if ($found.Count -gt 0) {
        return ($found | Sort-Object LastWriteTime -Descending | Select-Object -First 1)
    }
    return $null
}

function Get-RunningClashPorts {
    $ports = @()
    try {
        $procs = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match 'clash|mihomo|verge|nyanpasu|flclash' }
        if ($procs) {
            $pids = $procs | ForEach-Object { $_.Id }
            $conns = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $pids -contains $_.OwningProcess }
            foreach ($c in $conns) {
                $ports += [string]$c.LocalPort
            }
        }
    } catch {
        # ignore if Get-NetTCPConnection is restricted
    }
    return ($ports | Select-Object -Unique)
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  Antigravity Clash 独立代理配置安装向导（免系统代理）" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

# 1. 查找 Antigravity.exe
$exePath = Find-AntigravityExe -CustomPath $AntigravityExe
if (-not $exePath) {
    Write-Host "[错误] 未找到 Antigravity.exe。" -ForegroundColor Red
    Write-Host "请先安装 Google Antigravity，或通过参数指定路径：" -ForegroundColor Yellow
    Write-Host "  .\install.ps1 -AntigravityExe `"C:\path\to\Antigravity.exe`""
    exit 1
}
Write-Host "[1/4] 已检测到 Antigravity：" -ForegroundColor Green
Write-Host "      $exePath"

# 2. 确定 Clash 端口
$detectedPort = "7890"
$detectSource = "默认端口"
$overridePort = ""

if (-not [string]::IsNullOrWhiteSpace($Port)) {
    if (-not (Test-ValidPort $Port)) {
        throw "无效端口号: $Port（应为 1-65535 的整数）"
    }
    $detectedPort = $Port.Trim()
    $overridePort = $detectedPort
    $detectSource = "命令行参数指定（已固定）"
} else {
    $configDetect = Get-ClashConfigPort
    $livePorts = Get-RunningClashPorts
    if ($configDetect) {
        $detectedPort = $configDetect.Port
        $detectSource = "$($configDetect.Client) 配置文件"
        if ($livePorts -contains $detectedPort) {
            $detectSource += "（当前正在监听）"
        }
    } elseif ($livePorts.Count -gt 0) {
        # 优先挑选常见代理端口，避开 9090/9700 等控制端口
        $preferred = $livePorts | Where-Object { $_ -in @("7897", "7890", "7891", "10808", "10809", "1080", "20171") } | Select-Object -First 1
        if ($preferred) {
            $detectedPort = $preferred
            $detectSource = "运行中的 Clash 进程监听端口"
        } else {
            $detectedPort = $livePorts[0]
            $detectSource = "运行中的 Clash 进程监听端口"
        }
    }

    if ($FixPort) {
        $overridePort = $detectedPort
    }

    Write-Host ""
    Write-Host "[2/4] Clash 代理端口检测结果：" -ForegroundColor Green
    Write-Host "      代理地址: http://${ProxyHost}:${detectedPort}  [$detectSource]"

    if (-not $NonInteractive) {
        Write-Host ""
        $inputPort = Read-Host "直接按回车采用上述配置（启动时自动同步 Clash 端口），或输入自定义端口号固定"
        if (-not [string]::IsNullOrWhiteSpace($inputPort)) {
            $inputPort = $inputPort.Trim()
            if (-not (Test-ValidPort $inputPort)) {
                throw "无效端口号: $inputPort"
            }
            $detectedPort = $inputPort
            $overridePort = $inputPort
            Write-Host "      已切换并固定端口为: $overridePort" -ForegroundColor Cyan
        }
    }
}

if (-not [string]::IsNullOrWhiteSpace($Port)) {
    Write-Host ""
    Write-Host "[2/4] 使用指定代理地址: http://${ProxyHost}:${detectedPort} [$detectSource]" -ForegroundColor Green
}

# 3. 写入启动脚本到独立目录（不受 Antigravity 更新覆盖）
Write-Host ""
Write-Host "[3/4] 正在写入代理启动脚本到: $InstallDir" -ForegroundColor Green

$templateVbs = Join-Path $PSScriptRoot "launch-antigravity-clash.vbs"
if (-not (Test-Path -LiteralPath $templateVbs)) {
    throw "缺少启动脚本模板文件: $templateVbs"
}

New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null

$vbsContent = Get-Content -LiteralPath $templateVbs -Raw -Encoding ASCII
$safeOverridePort = $overridePort.Replace('$', '$$')
$safeDetectedPort = $detectedPort.Replace('$', '$$')
$safeProxyHost    = $ProxyHost.Replace('$', '$$')

$vbsContent = $vbsContent -replace '(?m)^Const OVERRIDE_PORT\s*=\s*".*"(?=\r?$)', ("Const OVERRIDE_PORT = `"{0}`"" -f $safeOverridePort)
$vbsContent = $vbsContent -replace '(?m)^Const DEFAULT_PORT\s*=\s*".*"(?=\r?$)',  ("Const DEFAULT_PORT  = `"{0}`"" -f $safeDetectedPort)
$vbsContent = $vbsContent -replace '(?m)^Const PROXY_HOST\s*=\s*".*"(?=\r?$)',    ("Const PROXY_HOST    = `"{0}`"" -f $safeProxyHost)

# 仅当 Antigravity 不在默认路径时才写入 OVERRIDE_EXE，否则保持自动检测
$defaultExe = Join-Path $env:LOCALAPPDATA "Programs\antigravity\Antigravity.exe"
$overrideExeValue = if ($exePath -ieq $defaultExe) { "" } else { $exePath.Replace('$', '$$') }
$vbsContent = $vbsContent -replace '(?m)^Const OVERRIDE_EXE\s*=\s*".*"(?=\r?$)',  ("Const OVERRIDE_EXE  = `"{0}`"" -f $overrideExeValue)

$targetVbs = Join-Path $InstallDir "launch-antigravity-clash.vbs"
$targetCmd = Join-Path $InstallDir "launch-antigravity-clash.cmd"

# 使用纯 ASCII 写入 .vbs 与 .cmd，避免任意中文/英文系统代码页乱码
[System.IO.File]::WriteAllText($targetVbs, $vbsContent, [System.Text.Encoding]::ASCII)
$cmdContent = "@echo off`r`nwscript.exe //B //NoLogo `"%~dp0launch-antigravity-clash.vbs`" %*`r`n"
[System.IO.File]::WriteAllText($targetCmd, $cmdContent, [System.Text.Encoding]::ASCII)

Write-Host "      已写入: $targetVbs"
Write-Host "      已写入: $targetCmd"

# 4. 创建桌面与开始菜单快捷方式
Write-Host ""
Write-Host "[4/4] 正在创建快捷方式并验证..." -ForegroundColor Green

$wsh = New-Object -ComObject WScript.Shell
$wscriptExe = Join-Path $env:SystemRoot "System32\wscript.exe"
$workDir = Split-Path -Parent $exePath
$iconLoc = "${exePath},0"
$createdShortcuts = @()

$shortcutTargets = @()
if (-not $NoDesktopShortcut) {
    $desktopDir = [Environment]::GetFolderPath("Desktop")
    if ($desktopDir) {
        $shortcutTargets += (Join-Path $desktopDir "Antigravity (Clash).lnk")
    }
}
if (-not $NoStartMenuShortcut) {
    $programsDir = [Environment]::GetFolderPath("Programs")
    if ($programsDir) {
        $shortcutTargets += (Join-Path $programsDir "Antigravity (Clash).lnk")
    }
}

foreach ($lnk in $shortcutTargets) {
    $sc = $wsh.CreateShortcut($lnk)
    $sc.TargetPath = $wscriptExe
    $sc.Arguments = "//B //NoLogo `"$targetVbs`""
    $sc.WorkingDirectory = $workDir
    $sc.IconLocation = $iconLoc
    $sc.Description = "Launch Antigravity via Clash proxy without system proxy"
    $sc.Save()
    $createdShortcuts += $lnk
    Write-Host "      已创建快捷方式: $lnk"
}

# 自检 dry-run
Write-Host ""
Write-Host "--- 启动参数自检 (--dry-run) ---" -ForegroundColor Cyan
$dryOutput = & cscript.exe //NoLogo $targetVbs --dry-run
if ($LASTEXITCODE -ne 0) {
    throw "启动脚本自检失败（退出码 $LASTEXITCODE）。"
}
$dryOutput | ForEach-Object { Write-Host "  $_" }

Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host "  配置完成！后续无需开启 Clash 系统代理，直接打开" -ForegroundColor Green
Write-Host "  [Antigravity (Clash)] 快捷方式即可正常使用。" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green

$runningAgy = Get-Process -Name "Antigravity" -ErrorAction SilentlyContinue
if ($runningAgy) {
    Write-Host ""
    Write-Host "[重要提醒] 检测到 Antigravity 当前正在运行：" -ForegroundColor Yellow
    Write-Host "  请先彻底退出当前 Antigravity（包括右下角系统托盘图标右键退出），" -ForegroundColor Yellow
    Write-Host "  关闭 Clash 系统代理后，再用新的 [Antigravity (Clash)] 快捷方式重新打开。" -ForegroundColor Yellow
}
