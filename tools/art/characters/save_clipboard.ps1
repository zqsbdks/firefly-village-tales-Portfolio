param([string]$Out, [string]$Prev = "")
# save clipboard image as PNG (after ChatGPT "copy image"); refuse if identical to -Prev
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Start-Sleep -Milliseconds 800
$img = [System.Windows.Forms.Clipboard]::GetImage()
if (-not $img) { "NO_IMAGE"; exit 1 }
New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null
$img.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$h = (Get-FileHash $Out -Algorithm SHA256).Hash
if ($Prev -and (Test-Path $Prev) -and ((Get-FileHash $Prev -Algorithm SHA256).Hash -eq $h)) { Remove-Item $Out; "DUPLICATE"; exit 1 }
"$($img.Width)x$($img.Height) $h"
