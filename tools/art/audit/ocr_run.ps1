# 找带字的图·第二步（2026-11-11，美术会话）：用 Windows 自带的文字识别逐张认 ocr_sheets.py 拼好的图，
# 每个词连同位置框写进 <目录>\ocr_<语言>.json。语言：zh-Hans-CN（中文，也认拉丁字母）、ja（假名）、en-US。
# 用法（Windows PowerShell 5.1）：powershell -NoProfile -File tools\art\audit\ocr_run.ps1 -Dir <目录> -Lang zh-Hans-CN
param([Parameter(Mandatory = $true)][string]$Dir, [string]$Lang = "zh-Hans-CN")

Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Storage.Streams.IRandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics, ContentType = WindowsRuntime]
$null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Globalization.Language, Windows.Foundation, ContentType = WindowsRuntime]

$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Await($op, $type) {
    $task = $asTask.MakeGenericMethod($type).Invoke($null, @($op))
    $task.Wait(-1) | Out-Null
    $task.Result
}

$engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage([Windows.Globalization.Language]::new($Lang))
if ($null -eq $engine) { Write-Output "没有这种语言的识别器：$Lang"; exit 1 }

$results = New-Object System.Collections.Generic.List[object]
$files = Get-ChildItem -LiteralPath $Dir -Filter *.png | Sort-Object Name
$n = 0
foreach ($f in $files) {
    $file = Await ([Windows.Storage.StorageFile]::GetFileFromPathAsync($f.FullName)) ([Windows.Storage.StorageFile])
    $stream = Await ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
    $decoder = Await ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
    $bitmap = Await ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
    $ocr = Await ($engine.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])
    $words = New-Object System.Collections.Generic.List[object]
    foreach ($line in $ocr.Lines) {
        foreach ($w in $line.Words) {
            $r = $w.BoundingRect
            $words.Add(@{ t = $w.Text; x = [int]$r.X; y = [int]$r.Y; w = [int]$r.Width; h = [int]$r.Height })
        }
    }
    $results.Add(@{ sheet = $f.Name; words = $words })
    $stream.Dispose()
    $bitmap.Dispose()
    $n++
    if ($n % 40 -eq 0) { Write-Output "已识别 $n / $($files.Count)" }
}
$json = $results | ConvertTo-Json -Depth 6 -Compress
[System.IO.File]::WriteAllText((Join-Path $Dir "ocr_$Lang.json"), $json, (New-Object System.Text.UTF8Encoding($false)))
Write-Output "完成：$n 张，写入 ocr_$Lang.json"
