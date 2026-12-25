# 跑物品缺图批次的处理（独立进程、带超时；脚本解析出错时 Godot 不会自己退出，超时就结束它）。
# 用法：powershell -File tools/art/items_20261110/run.ps1 <seeds|tiles|sheets|all|oldmaps|qa> [-Names 原图名,原图名]
#   -Godot 指定 Godot 控制台程序（默认先找本工作目录的 tools/godot，再找主目录的）。
param([Parameter(Mandatory = $true)][string]$Mode, [string[]]$Names = @(), [string]$Godot = "", [int]$TimeoutSec = 600)
$Names = @($Names | ForEach-Object { $_ -split "," } | Where-Object { $_ -ne "" })  # 用 -File 调用时逗号分开的名字是一整个字符串，这里拆开
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..\..")).Path
if ($Godot -eq "") {
  foreach ($g in @((Join-Path $root "tools\godot\Godot_v4.6.3-stable_win64_console.exe"), "F:\gg_game_cloud\tools\godot\Godot_v4.6.3-stable_win64_console.exe")) {
    if (Test-Path $g) { $Godot = $g; break }
  }
}
if ($Godot -eq "") { Write-Error "找不到 Godot 控制台程序，用 -Godot 指定"; exit 1 }
$logDir = Join-Path $root ".test_runs"
New-Item -ItemType Directory -Force $logDir | Out-Null
$out = Join-Path $logDir "ii_$Mode.log"
$err = Join-Path $logDir "ii_$Mode.err"
$argv = @("--headless", "--path", $root, "--script", "res://tools/art/items_20261110/process_batch.gd", "--", $Mode) + $Names
$p = Start-Process -FilePath $Godot -ArgumentList $argv -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
if (-not $p.WaitForExit($TimeoutSec * 1000)) { $p.Kill(); "超时（$TimeoutSec 秒），已结束进程" }
Get-Content $out -Encoding utf8 | Where-Object { $_ -match '^(DONE|NOTE|MISS|SKIP|SEEDS|TILES|HOLD|TEMPLATE|QA|OLDMAPS)' }
Get-Content $err -Encoding utf8 | Where-Object { $_ -match 'ERROR' } | Select-Object -First 10
