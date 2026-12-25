# 新虫骨架：把每个部件放到“整只背面”那张里找位置和大小（按颜色比对，部件可以缩放；翅膀还可以转角度、左右翻），
# 结果给 make_rigs.gd 拼骨架用（2026-11-09 用户：拼出来的比例不对，七星瓢虫展翅不对）。
# 用法：powershell -File tools/art/items_20261108/match_parts.ps1 <jobs.json> <result.json>
# jobs.json（make_rigs.gd -- jobs 写）：[{no, whole, whole_scale, parts: {名字: {file, s0, kind}}}]
#   whole_scale：整只缩到工作尺寸的倍数（身长约 120 像素）；s0：部件图每像素在工作尺寸里预计占几个像素；
#   kind：body（中线上找，不转）、wing（右半边找，转 -30～30 度、可左右翻）、limb（腿、触角、大颚、收拢的翅：转 -90～90 度、可左右翻）；
#   y0f、y1f：在工作尺寸里上下找的范围（占高的比例，默认全部）。
# result.json：{no: {名字: {score, s, rot, mirror, x, y}}}，x、y 是部件图中心在工作尺寸里的位置。
param([string]$jobs, [string]$out)
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;

public class RigImg {
    public int W, H;
    public byte[] A, R, G, B;
    public static RigImg From(Bitmap bmp) {
        var r = new RigImg();
        r.W = bmp.Width; r.H = bmp.Height;
        int n = r.W * r.H;
        r.A = new byte[n]; r.R = new byte[n]; r.G = new byte[n]; r.B = new byte[n];
        var data = bmp.LockBits(new Rectangle(0, 0, r.W, r.H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        var buf = new byte[data.Stride * r.H];
        System.Runtime.InteropServices.Marshal.Copy(data.Scan0, buf, 0, buf.Length);
        bmp.UnlockBits(data);
        for (int y = 0; y < r.H; y++) for (int x = 0; x < r.W; x++) {
            int o = y * data.Stride + x * 4, i = y * r.W + x;
            r.B[i] = buf[o]; r.G[i] = buf[o + 1]; r.R[i] = buf[o + 2]; r.A[i] = buf[o + 3];
        }
        return r;
    }
}

public static class PartMatch {
    // 部件图按 s 缩放、绕中心转 rot 度（顺时针）、mirror 时左右翻；(ox, oy) 是部件图中心在结果里的位置。
    public static RigImg Render(Bitmap src, double s, double rot, bool mirror, out double ox, out double oy) {
        double w = src.Width * s, h = src.Height * s, rad = rot * Math.PI / 180.0;
        double c = Math.Abs(Math.Cos(rad)), sn = Math.Abs(Math.Sin(rad));
        int bw = Math.Max(1, (int)Math.Ceiling(w * c + h * sn) + 2), bh = Math.Max(1, (int)Math.Ceiling(w * sn + h * c) + 2);
        using (var bmp = new Bitmap(bw, bh, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(bmp)) {
                g.Clear(Color.Transparent);
                g.InterpolationMode = InterpolationMode.HighQualityBilinear;
                g.PixelOffsetMode = PixelOffsetMode.Half;
                g.TranslateTransform(bw / 2f, bh / 2f);
                g.RotateTransform((float)rot);
                g.ScaleTransform((float)(mirror ? -s : s), (float)s);
                g.DrawImage(src, -src.Width / 2f, -src.Height / 2f, src.Width, src.Height);
            }
            ox = bw / 2.0; oy = bh / 2.0;
            return RigImg.From(bmp);
        }
    }

    static double Cost(RigImg whole, RigImg p, int[] idx, int stride, int tx, int ty) {
        double cost = 0; int n = 0;
        for (int k = 0; k < idx.Length; k += stride) {
            int i = idx[k], px = i % p.W + tx, py = i / p.W + ty;
            n++;
            if (px < 0 || py < 0 || px >= whole.W || py >= whole.H) { cost += 1.0; continue; }
            int j = py * whole.W + px;
            if (whole.A[j] < 128) { cost += 1.0; continue; }
            int d = Math.Abs(p.R[i] - whole.R[j]) + Math.Abs(p.G[i] - whole.G[j]) + Math.Abs(p.B[i] - whole.B[j]);
            cost += Math.Min(1.0, d / 180.0);
        }
        return cost / Math.Max(1, n);
    }

    // 在 [x0,x1]×[y0,y1]（部件中心的位置范围）里按 step 找最吻合的；返回 {score, s, rot, mirror, x, y}。
    public static double[] Search(RigImg whole, Bitmap part, double[] scales, double[] rots, bool[] mirrors,
            int x0, int x1, int y0, int y1, int step, double s0) {
        double best = 1e18; double[] res = null;
        foreach (double s in scales) foreach (double rot in rots) foreach (bool m in mirrors) {
            double ox, oy;
            RigImg p = Render(part, s, rot, m, out ox, out oy);
            var list = new List<int>();
            for (int i = 0; i < p.A.Length; i++) if (p.A[i] > 127) list.Add(i);
            if (list.Count < 12) continue;
            int[] idx = list.ToArray();
            int stride = idx.Length > 2400 ? 2 : 1;
            double prior = 0.12 * Math.Abs(Math.Log(s / s0));
            for (int cy = y0; cy <= y1; cy += step) for (int cx = x0; cx <= x1; cx += step) {
                double sc = Cost(whole, p, idx, stride, (int)Math.Round(cx - ox), (int)Math.Round(cy - oy)) + prior;
                if (sc < best) { best = sc; res = new double[] { sc, s, rot, m ? 1 : 0, cx, cy }; }
            }
        }
        return res;
    }
}
"@

function Load([string]$path) { return New-Object Drawing.Bitmap $path }
function Range([double]$lo, [double]$hi, [int]$n) { $r = @(); for ($i = 0; $i -lt $n; $i++) { $r += $lo * [Math]::Pow($hi / $lo, $i / [Math]::Max(1, $n - 1)) }; return ,$r }

$list = Get-Content -Raw -Encoding UTF8 $jobs | ConvertFrom-Json
$result = [ordered]@{}
foreach ($job in $list) {
  $src = Load $job.whole
  $ox = 0.0; $oy = 0.0
  $whole = [PartMatch]::Render($src, [double]$job.whole_scale, 0.0, $false, [ref]$ox, [ref]$oy)
  $src.Dispose()
  $cx = [int]($whole.W / 2)
  $mine = [ordered]@{}
  foreach ($prop in $job.parts.PSObject.Properties) {
    $name = $prop.Name; $p = $prop.Value
    $bmp = Load $p.file
    $s0 = [double]$p.s0
    $y0 = 0; $y1 = $whole.H - 1
    if ($p.PSObject.Properties.Name -contains "y0f") { $y0 = [int]([double]$p.y0f * $whole.H); $y1 = [int]([double]$p.y1f * $whole.H) }
    if ($p.kind -eq "limb") {
      $scales = Range ($s0 * 0.6) ($s0 * 1.8) 9
      $rots = @(); for ($a = -90; $a -le 90; $a += 10) { $rots += [double]$a }
      $r = [PartMatch]::Search($whole, $bmp, $scales, $rots, @($false, $true), [int]($cx - $whole.W * 0.05), $whole.W - 1, $y0, $y1, 2, $s0)
      if ($r -ne $null) {
        $scales2 = @($r[1] * 0.94, $r[1], $r[1] * 1.06); $rots2 = @($r[2] - 5.0, $r[2], $r[2] + 5.0)
        $r = [PartMatch]::Search($whole, $bmp, $scales2, $rots2, @([bool]$r[3]), [int]$r[4] - 2, [int]$r[4] + 2, [int]$r[5] - 2, [int]$r[5] + 2, 1, $s0)
      }
    } elseif ($p.kind -eq "wing") {
      $scales = Range ($s0 * 0.5) ($s0 * 2.4) 14
      $rots = @(-30.0, -22.5, -15.0, -7.5, 0.0, 7.5, 15.0, 22.5, 30.0)
      $r = [PartMatch]::Search($whole, $bmp, $scales, $rots, @($false, $true), [int]($cx - $whole.W * 0.05), $whole.W - 1, $y0, $y1, 3, $s0)
      if ($r -ne $null) {
        $scales2 = @($r[1] * 0.94, $r[1], $r[1] * 1.06); $rots2 = @($r[2] - 3.75, $r[2], $r[2] + 3.75)
        $r = [PartMatch]::Search($whole, $bmp, $scales2, $rots2, @([bool]$r[3]), [int]$r[4] - 3, [int]$r[4] + 3, [int]$r[5] - 3, [int]$r[5] + 3, 1, $s0)
      }
    } else {
      $scales = Range ($s0 * 0.55) ($s0 * 1.8) 13
      $r = [PartMatch]::Search($whole, $bmp, $scales, @(0.0), @($false), $cx - 3, $cx + 3, $y0, $y1, 1, $s0)
    }
    $bmp.Dispose()
    if ($r -ne $null) { $mine[$name] = [ordered]@{ score = [Math]::Round($r[0], 4); s = [Math]::Round($r[1], 5); rot = $r[2]; mirror = [int]$r[3]; x = $r[4]; y = $r[5] } }
  }
  $result[[string]$job.no] = $mine
  Write-Host ("{0} {1}" -f $job.no, (($mine.Keys | ForEach-Object { "{0}:{1}" -f $_, $mine[$_].score }) -join " "))
}
[IO.File]::WriteAllText($out, ($result | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding $false))
