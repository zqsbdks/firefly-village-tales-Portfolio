param([ValidateSet('clear')][string]$Mode = 'clear')
$ErrorActionPreference = 'Stop'
$taskRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$engine = Join-Path $taskRoot 'tools\godot\Godot_v4.6.3-stable_win64.exe'
$consoleEngine = Join-Path $taskRoot 'tools\godot\Godot_v4.6.3-stable_win64_console.exe'
if (-not (Test-Path -LiteralPath $engine)) {
    throw 'Godot 4.6.3 is missing. Put the official Windows x64 executables in tools\godot.'
}
$projectPath = $taskRoot
$scene = 'res://clear_farm.tscn'
# 第一次启动要先导入资源。之后合并、拉取带来新图或新脚本时，导入缓存里还没有它们，游戏会读不到
# （2026-11-08 合并后房子、人物都不显示）：比上次导入还新的资源或脚本就先补导入，没有就直接启动。
$stamp = Join-Path $projectPath '.godot\launch_import.stamp'
$needImport = -not (Test-Path -LiteralPath (Join-Path $projectPath '.godot\global_script_class_cache.cfg')) -or -not (Test-Path -LiteralPath $stamp)
if (-not $needImport) {
    $since = (Get-Item -LiteralPath $stamp).LastWriteTimeUtc
    $exts = @('.png', '.jpg', '.jpeg', '.webp', '.svg', '.wav', '.ogg', '.mp3', '.ttf', '.otf', '.glb', '.gltf', '.gd', '.tscn', '.tres', '.import')
    $skip = @('.godot', '.git', '.claude', '.test_runs', 'art_work', 'reports', 'docs', 'tests')
    $dirs = Get-ChildItem -LiteralPath $projectPath -Directory | Where-Object { $skip -notcontains $_.Name }
    $newer = @(Get-ChildItem -LiteralPath $projectPath -File) + @($dirs | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Recurse -File -ErrorAction SilentlyContinue }) |
        Where-Object { $exts -contains $_.Extension.ToLowerInvariant() -and $_.LastWriteTimeUtc -gt $since } | Select-Object -First 1
    $needImport = $null -ne $newer
}
if ($needImport) {
    & $consoleEngine --headless --path $projectPath --editor --import
    if ($LASTEXITCODE -ne 0) { throw 'Godot resource import failed.' }
    Set-Content -LiteralPath $stamp -Value (Get-Date -Format o) -Encoding ascii
}
Start-Process -FilePath $engine -ArgumentList @('--path', ('"' + $projectPath + '"'), $scene) -WorkingDirectory $projectPath
