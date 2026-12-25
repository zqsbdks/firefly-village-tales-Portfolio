# 把剪贴板里的 PNG（ChatGPT 网页“复制图像”）存成文件；和上一张哈希相同就不存（防复制失败存成旧图）。
# 用法：powershell -STA -File tools/opening_film/save_clip.ps1 <输出路径>
param([string]$out)
Add-Type -AssemblyName System.Windows.Forms
$d = [Windows.Forms.Clipboard]::GetData("PNG")
if ($d -eq $null) {
	$img = [Windows.Forms.Clipboard]::GetImage()
	if ($img -eq $null) { Write-Output "剪贴板里没有图"; exit 1 }
	$img.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
} else {
	[IO.File]::WriteAllBytes($out, $d.ToArray())
}
$h = (Get-FileHash $out -Algorithm SHA256).Hash
$last = Join-Path (Split-Path $out) ".last_hash"
if ((Test-Path $last) -and ((Get-Content $last) -eq $h)) { Remove-Item $out; Write-Output "和上一张相同，没存"; exit 2 }
Set-Content $last $h
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Image]::FromFile($out)
Write-Output ("已存 {0} {1}x{2} {3}" -f $out, $bmp.Width, $bmp.Height, $h)
$bmp.Dispose()
