<#
.SYNOPSIS
    卸载 Antigravity Clash 独立代理启动脚本和快捷方式（不影响原版 Antigravity）。
#>
[CmdletBinding()]
param(
    [string]$InstallDir = "",
    [switch]$NonInteractive
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($InstallDir)) {
    $InstallDir = Join-Path $env:LOCALAPPDATA "AntigravityProxy"
}

Write-Host "正在清理 Antigravity Clash 独立代理配置..." -ForegroundColor Cyan

$shortcuts = @(
    (Join-Path ([Environment]::GetFolderPath("Desktop")) "Antigravity (Clash).lnk"),
    (Join-Path ([Environment]::GetFolderPath("Programs")) "Antigravity (Clash).lnk")
)

foreach ($lnk in $shortcuts) {
    if ($lnk -and (Test-Path -LiteralPath $lnk)) {
        Remove-Item -LiteralPath $lnk -Force
        Write-Host "  [已删除] $lnk" -ForegroundColor Green
    }
}

if (Test-Path -LiteralPath $InstallDir) {
    Remove-Item -LiteralPath $InstallDir -Recurse -Force
    Write-Host "  [已删除] $InstallDir" -ForegroundColor Green
} else {
    Write-Host "  [跳过] 未找到安装目录: $InstallDir" -ForegroundColor Gray
}

Write-Host ""
Write-Host "卸载完成。原版 Antigravity 程序及原快捷方式未受影响。" -ForegroundColor Green
