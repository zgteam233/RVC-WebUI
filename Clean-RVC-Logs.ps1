
param(
    [string]$Experiment = "",
    [string]$LogsPath = ".\logs",
    [switch]$Execute
)

$ErrorActionPreference = "Stop"

# 检查 logs 目录
$LogsRoot = Resolve-Path -LiteralPath $LogsPath -ErrorAction SilentlyContinue

if (-not $LogsRoot) {
    Write-Host "错误：找不到 logs 目录。" -ForegroundColor Red
    exit 1
}

# 获取实验名称
if ([string]::IsNullOrWhiteSpace($Experiment)) {
    $Experiment = Read-Host "请输入要清理的实验名称"
}

$Target = Join-Path $LogsRoot.Path $Experiment

if (-not (Test-Path -LiteralPath $Target -PathType Container)) {
    Write-Host "错误：实验目录不存在：$Target" -ForegroundColor Red
    exit 1
}

$Target = (Resolve-Path -LiteralPath $Target).Path

# 防止误操作 logs 根目录
if ($Target.TrimEnd('\') -eq $LogsRoot.Path.TrimEnd('\')) {
    Write-Host "错误：禁止清理整个 logs 目录。" -ForegroundColor Red
    exit 1
}

Write-Host "`n目标实验：$Experiment" -ForegroundColor Cyan
Write-Host "目录：$Target"

$Items = @()

# 1. 清理 F0 / HuBERT 特征目录
$FeatureDirs = @(
    "2a_f0",
    "2b-f0nsf"
)

foreach ($Name in $FeatureDirs) {
    $Path = Join-Path $Target $Name
    if (Test-Path -LiteralPath $Path -PathType Container) {
        $Items += Get-Item -LiteralPath $Path
    }
}

# HuBERT 特征目录：3_feature256、3_feature768 等
$Items += Get-ChildItem -LiteralPath $Target -Directory |
    Where-Object { $_.Name -like "3_feature*" }

# 2. 清理训练日志
$Items += Get-ChildItem -LiteralPath $Target -File -Recurse |
    Where-Object {
        $_.Name -like "*.log" -or
        $_.Name -like "events.out.tfevents*"
    }

# 3. 清理 trained / added 开头的索引文件
$Items += Get-ChildItem -LiteralPath $Target -File -Recurse |
    Where-Object {
        $_.Extension -ieq ".index" -and
        ($_.Name -like "trained*" -or $_.Name -like "added*")
    }

# 去重
$Items = @($Items | Sort-Object FullName -Unique)

if ($Items.Count -eq 0) {
    Write-Host "`n没有找到符合条件的文件或目录。" -ForegroundColor Yellow
    exit 0
}

Write-Host "`n以下内容将被清理：" -ForegroundColor Yellow

foreach ($Item in $Items) {
    if ($Item.PSIsContainer) {
        Write-Host "[目录] $($Item.FullName)"
    } else {
        Write-Host "[文件] $($Item.FullName)"
    }
}

if (-not $Execute) {
    Write-Host "`n当前为预览模式，没有删除任何文件。" -ForegroundColor Green
    Write-Host "确认清理后，使用以下命令执行："
    Write-Host ".\Clean-RVC-Logs.ps1 -Experiment `"$Experiment`" -Execute" -ForegroundColor Cyan
    exit 0
}

# 二次确认
$Confirm = Read-Host "`n确认永久删除以上内容？请输入 YES"

if ($Confirm -cne "YES") {
    Write-Host "已取消清理。" -ForegroundColor Yellow
    exit 0
}

foreach ($Item in $Items) {
    Remove-Item -LiteralPath $Item.FullName -Recurse -Force
}

Write-Host "`n清理完成！" -ForegroundColor Green
Write-Host "模型检查点和配置文件未被主动清理。"
