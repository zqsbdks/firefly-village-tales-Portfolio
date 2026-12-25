param([string]$Godot = '', [ValidateRange(1,3)][int]$Jobs = 3, [string[]]$Suite = @())
$ErrorActionPreference = 'Stop'
# Windows uses the same frozen runner and isolated saves from either entry point.
$runnerArgs = @((Join-Path $PSScriptRoot 'run_windows_tests.py'), '--jobs', [string]$Jobs)
if ($Godot) { $runnerArgs += @('--godot', (Get-Command $Godot -ErrorAction Stop).Source) }
foreach ($name in $Suite) { $runnerArgs += @('--suite', $name) }
& python @runnerArgs
exit $LASTEXITCODE
