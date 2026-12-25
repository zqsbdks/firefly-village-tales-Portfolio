param([string]$Name)
Add-Type -AssemblyName System.Windows.Forms
$dir = Join-Path $PSScriptRoot "../../../art_work/ui_icons_20261119/raw"
aw"  # 从剪贴板存 ChatGPT 原图（同一张不重复存）
$data = [System.Windows.Forms.Clipboard]::GetData("PNG")
if ($data -eq $null) { Write-Output "no png"; exit 1 }
$bytes = $data.ToArray()
$sha = [System.BitConverter]::ToString([System.Security.Cryptography.SHA256]::Create().ComputeHash($bytes)).Replace("-", "").ToLower()
$last = Join-Path $dir ".last_hash"
if ((Test-Path $last) -and ((Get-Content $last) -eq $sha)) { Write-Output "same as last"; exit 2 }
$out = Join-Path $dir ($Name + ".png")
if (Test-Path $out) { Write-Output "exists $out"; exit 3 }
[System.IO.File]::WriteAllBytes($out, $bytes)
Set-Content -Path $last -Value $sha
Write-Output "saved $out $($bytes.Length) bytes $sha"
