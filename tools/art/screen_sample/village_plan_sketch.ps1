param([string]$dst)
# 商店街规划图第二稿（120×84 格，每格 8 像素）：台地、泉川、路网、建筑与设施、地标、隐藏地点、一屏范围。
# 用户 2026-11-04：尺寸不受档案限制；商店街要有广场、公园等该有的设施。
Add-Type -AssemblyName System.Drawing
$s = 8
$MW = 120; $MH = 84
$W = $MW * $s; $H = $MH * $s; $legendH = 196
$bmp = New-Object System.Drawing.Bitmap $W, ($H + $legendH)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'
$g.TextRenderingHint = 'AntiAliasGridFit'
$g.Clear([System.Drawing.Color]::FromArgb(250, 248, 240))
function Col($c) { [System.Drawing.Color]::FromArgb($c[0], $c[1], $c[2]) }
function Brs($c) { New-Object System.Drawing.SolidBrush (Col $c) }
function PtF($p) { New-Object System.Drawing.PointF ([float]($p[0] * $s)), ([float]($p[1] * $s)) }
function FBox($x, $y, $w, $h, $c) { $g.FillRectangle((Brs $c), [float]($x * $s), [float]($y * $s), [float]($w * $s), [float]($h * $s)) }
function OBox($x, $y, $w, $h, $c, $wd = 1.2) { $pen = New-Object System.Drawing.Pen (Col $c), $wd; $g.DrawRectangle($pen, [float]($x * $s), [float]($y * $s), [float]($w * $s), [float]($h * $s)) }
function FPoly($pts, $c) { $a = @(); foreach ($p in $pts) { $a += (PtF $p) }; $g.FillPolygon((Brs $c), [System.Drawing.PointF[]]$a) }
function LPath($pts, $wd, $c, $dash = $false) { $pen = New-Object System.Drawing.Pen (Col $c), ([float]($wd * $s)); $pen.LineJoin = 'Round'; $pen.StartCap = 'Round'; $pen.EndCap = 'Round'; if ($dash) { $pen.DashStyle = 'Dot' }; $a = @(); foreach ($p in $pts) { $a += (PtF $p) }; if ($a.Count -gt 2) { $g.DrawCurve($pen, [System.Drawing.PointF[]]$a, 0.4) } else { $g.DrawLines($pen, [System.Drawing.PointF[]]$a) } }
function FDot($x, $y, $r, $c) { $g.FillEllipse((Brs $c), [float](($x - $r) * $s), [float](($y - $r) * $s), [float](2 * $r * $s), [float](2 * $r * $s)) }
$fBig = New-Object System.Drawing.Font "Microsoft YaHei", 11, ([System.Drawing.FontStyle]::Bold)
$fMid = New-Object System.Drawing.Font "Microsoft YaHei", 8.5
$fSmall = New-Object System.Drawing.Font "Microsoft YaHei", 7
function Txt($t, $x, $y, $f = $fMid, $c = @(30, 30, 30)) { $g.DrawString($t, $f, (Brs $c), [float]($x * $s), [float]($y * $s)) }
function TxtC($t, $x, $y, $f = $fMid, $c = @(30, 30, 30)) { $sz = $g.MeasureString($t, $f); $g.DrawString($t, $f, (Brs $c), [float]($x * $s - $sz.Width / 2), [float]($y * $s - $sz.Height / 2)) }

$gUpper = @(112, 158, 88); $gTown = @(132, 180, 96); $gLow = @(146, 192, 108); $forest = @(56, 100, 62)
$cliff = @(178, 128, 74); $stone = @(200, 190, 168); $inlay = @(218, 208, 186); $dirt = @(228, 190, 116)
$water = @(92, 162, 212); $house = @(212, 118, 88); $civic = @(196, 104, 120); $wood = @(196, 150, 96); $yard = @(234, 216, 172)
$park = @(168, 206, 120); $hidden = @(150, 70, 190); $grey = @(160, 152, 144)

# —— 三层台地 ——
FBox 0 0 $MW $MH $gTown
FPoly @(@(0,0),@(120,0),@(120,24),@(84,24),@(82,19),@(72,19.5),@(56,19.5),@(56,16.5),@(36,16.5),@(36,18.5),@(22,18.5),@(22,20.5),@(0,20.5)) $gUpper
FPoly @(@(0,62),@(20,63),@(40,62),@(60,60),@(70,60),@(84,61.5),@(100,63),@(120,63),@(120,84),@(0,84)) $gLow
# 上层的林子（参道、月影竹林小径、展望台处留空地）；东北角整片林
FPoly @(@(0,0),@(7,0),@(7,6),@(5,12),@(0,14)) $forest
FPoly @(@(14,0),@(30,0),@(29,6),@(24,9),@(16,8)) $forest
FPoly @(@(37,0),@(70,0),@(70,10),@(60,13),@(48,12),@(40,9)) $forest
FPoly @(@(82,0),@(120,0),@(120,22),@(100,21),@(86,19),@(83,10)) $forest
FPoly @(@(0,80),@(8,81),@(12,84),@(0,84)) $forest
FPoly @(@(104,80),@(120,76),@(120,84),@(100,84)) $forest
# 土崖（上层→镇上，凹凸错落，房子背靠崖面）
foreach ($seg in @(@(0,20.5,22), @(22,18.5,14), @(36,16.5,20), @(56,19.5,16), @(84,24,36))) { FBox $seg[0] $seg[1] $seg[2] 2 $cliff }
# 南边的矮坎（镇上→河边低地）
LPath @(@(0,62),@(20,63),@(40,62),@(60,60),@(70,60)) 0.7 $cliff
LPath @(@(84,61.5),@(100,63),@(120,63)) 0.7 $cliff

# —— 泉川：北边峡谷 → 崖口跌水 → 穿镇 → 分水堰 → 西支与田川 ——
LPath @(@(77,0),@(77,10),@(77.5,19),@(76.5,30),@(77,44),@(75,54),@(72.5,62)) 4.4 $water
FDot 77.3 20.5 1.8 @(235, 245, 250)
LPath @(@(71,64),@(60,67),@(46,70),@(32,72),@(18,74),@(8,76),@(0,77)) 3.4 $water
LPath @(@(75,64),@(86,65.5),@(100,66.5),@(120,67)) 2.2 $water
FBox 69.5 62 8 1.6 $grey; TxtC "分水堰" 73.5 60.6 $fSmall

# —— 路网 ——
FBox 30 23 28 23.5 $stone
FBox 38 30 14 10 $inlay
LPath @(@(0,50),@(4,48.6),@(8,47.4)) 3.6 $dirt
LPath @(@(8,47.2),@(30,46.8),@(58,46.6),@(73,46.4)) 3.6 $stone
FBox 72.5 44.4 10 4.4 @(170, 140, 100)
LPath @(@(82,46.6),@(95,44.6),@(108,42),@(120,40)) 3.4 $dirt
LPath @(@(0,28),@(10,28.6),@(20,30),@(30,31)) 2.8 $dirt
LPath @(@(10,0),@(10.5,8),@(12,14),@(11,19.5)) 1.8 $dirt
LPath @(@(11,23),@(11,28.4)) 1.8 $dirt
LPath @(@(12,12),@(18.5,12)) 1.0 $dirt $true
LPath @(@(33,0),@(33.5,8),@(33,15)) 2.6 $stone
LPath @(@(71.5,39),@(72.6,33),@(73.8,27),@(75.2,23.4)) 1.0 $dirt $true
LPath @(@(36,49),@(36,58.6)) 2.0 $dirt
LPath @(@(6,60),@(36,59.6),@(60,58.6),@(70,58.2)) 2.0 $dirt
FBox 70.5 57 9 2.4 @(170, 140, 100)
LPath @(@(83.6,47.5),@(83.4,53),@(84,60.4),@(100,62),@(110,63.4),@(120,64.4)) 2.8 $dirt
LPath @(@(80,59.5),@(86,60.5)) 2.0 $dirt
foreach ($yy in @(69.6, 71.2, 72.8, 74.4)) { FDot 38 $yy 0.5 @(175, 170, 160) }
LPath @(@(38,75.2),@(38,77.5)) 1.4 $dirt
# 石阶
FBox 31.5 18.5 3.6 4 @(160, 150, 140); FBox 9.8 20.5 2.4 2.6 @(160, 150, 140)
# 参道鸟居（地标之一）
FBox 30.8 23.4 5 0.7 @(200, 60, 50); FBox 31.2 23.4 0.6 3 @(200, 60, 50); FBox 34.8 23.4 0.6 3 @(200, 60, 50)

# —— 建筑与设施 ——
function Bldg($x, $y, $w, $h, $name, $c = $house, $f = $fMid) { FBox $x $y $w $h $c; OBox $x $y $w $h @(110, 55, 40); TxtC $name ($x + $w / 2) ($y + $h / 2) $f @(255, 255, 255) }
# 主街北侧（门朝主街）
Bldg 6 38 8 8 "维修铺"
Bldg 15 36 13 10 "松原杂货店"
FBox 15 33 13 3 $yard; TxtC "后院：送货车、虫笼" 21.5 34.5 $fSmall
Bldg 59 36 11 10 "花井餐馆"
FBox 70 39 3 7 $yard; TxtC "河景座" 71.5 42.5 $fSmall
# 广场北面（背靠土崖，门朝广场）
Bldg 21 15 8 9 "祭典仓库" $civic $fSmall
Bldg 37 12 15 11 "集会所" $civic
Bldg 52 24 6 6 "斗虫赛台" $wood $fSmall
Bldg 57 13.5 9 9 "斗虫用品店" $house $fSmall
# 广场设施
Bldg 56 34 2.6 11 "" @(150, 90, 60); TxtC "火警瞭望塔" 57.3 32.6 $fSmall @(120, 40, 30)
Bldg 52 41.6 3.6 3.6 "" $civic; TxtC "器材库" 53.8 40.6 $fSmall
FDot 33 37.5 2.4 @(60, 120, 60); TxtC "大樟树" 33 37.5 $fSmall @(255, 255, 255)
FBox 31 31.4 1.6 1.6 $grey; TxtC "手压井" 32 30.2 $fSmall
FBox 31 42 1.4 2.4 @(200, 60, 50); FBox 32.8 42.4 1.8 2 @(90, 150, 200); TxtC "邮筒·电话亭" 33.2 41 $fSmall
FBox 44 43.6 2.4 1 @(150, 100, 60); TxtC "告示板" 45.2 42.6 $fSmall
Txt "广场：中间方砖是节日站人处" 38.2 40.3 $fSmall
# 主街南侧：儿童公园、高桥家
FBox 12 50 22 9 $park; OBox 12 50 22 9 @(90, 130, 70)
TxtC "儿童公园" 25 52 $fMid
Txt "秋千 滑梯 沙坑 单杠" 18 54.5 $fSmall
Bldg 13 51 5 3 "藤架" $wood $fSmall
Bldg 27 55.4 5 3 "斗虫练习台" $wood $fSmall
LPath @(@(11.2,50),@(11.2,59)) 0.6 @(60, 110, 60)
Bldg 38 49 9 8 "高桥家"
FBox 38 57 9 1.4 $yard
FDot 48 50.5 0.9 @(150, 150, 140); TxtC "地藏" 50.6 50.5 $fSmall
# 低地：河边公园、钓鱼台、洗衣石阶、菜园、无人摊
foreach ($p in @(@(10,64),@(20,64.6),@(30,64.4),@(44,63.4),@(56,62.4),@(64,62))) { FDot $p[0] $p[1] 1.3 @(120, 170, 80) }
Txt "河边柳树步道、长椅" 14 65.8 $fSmall
FBox 21 69.4 4.5 1.2 @(170, 165, 150); TxtC "洗衣石阶" 23.3 67.9 $fSmall
FBox 50 67.4 4 2.6 @(160, 120, 80); TxtC "钓鱼台" 52 65.8 $fSmall
FBox 28 76 16 6 $yard; OBox 28 76 16 6 @(150, 110, 70); TxtC "河边菜园" 36 79 $fMid
FBox 45 76.4 2.6 2.2 $wood; TxtC "无人蔬菜摊" 49.6 77.5 $fSmall
# 东边：工匠街
Bldg 88 29 10 9 "黑川铁匠铺"
FBox 88 38 10 5 $yard; TxtC "铁砧·饰品小摊" 93 40.5 $fSmall
Bldg 99 31 5 6 "学徒屋" $house $fSmall
Bldg 88 50 12 9 "森田木工房"
FBox 102 50 10 8 $yard; TxtC "木料场" 107 54 $fMid
Bldg 84 68 6 4.4 "水车屋" $wood $fSmall; FBox 56 71 14 4 @(205, 198, 180); TxtC "河滩（捉水生虫）" 63 73 $fSmall; Bldg 64 76.4 5 3.4 "凉亭" $wood $fSmall; LPath @(@(38,77.6),@(52,77.4),@(64,78)) 1.4 $dirt
FDot 86.6 66.4 1.5 @(150, 110, 70)
FDot 110 61 0.8 @(150, 150, 140); TxtC "地藏" 112.4 61 $fSmall

# —— 出入口 ——
function ExitMark($x, $y, $t, $tx, $ty) { FDot $x $y 1 @(30, 90, 200); Txt $t $tx $ty $fSmall @(20, 60, 160) }
ExitMark 10 0.8 "北：月影竹林" 11.4 0.3
ExitMark 33 0.8 "北：清源神社参道" 34.4 0.3
ExitMark 0.8 28 "西：地藏小路" 1.2 25.4
ExitMark 0.8 50 "西：樱坂" 1.2 51.4
ExitMark 119.2 40 "东：住宅巷" 111.5 37.4
ExitMark 119.2 64.4 "东：农场" 113 65.8
# —— 隐藏地点 ——
function Hid($n, $x, $y) { FDot $x $y 1.4 $hidden; TxtC $n $x $y $fMid @(255, 255, 255) }
Hid "1" 30.2 21.4; Hid "2" 77.6 50; Hid "3" 94.5 27; Hid "4" 19.5 12; Hid "5" 75.2 22.6; Hid "6" 4 74; Hid "7" 9.4 54.5
# —— 区域标注 ——
Txt "上层：神社林、月影竹林小径" 40 3 $fBig @(240, 240, 230)
Txt "工匠街" 100 44.6 $fBig @(90, 50, 30)
Txt "主街（石板，路缘石）" 40 47.4 $fSmall
Txt "低地：泉川西支、河边公园" 46 81 $fBig @(40, 70, 40)
Txt "去农场的路" 89 59.4 $fSmall
# —— 一屏范围（30×17 格）——
$pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(150, 255, 255, 255)), 1.3; $pen.DashStyle = 'Dash'
foreach ($x in @(30, 60, 90)) { $g.DrawLine($pen, [float]($x * $s), 0, [float]($x * $s), [float]$H) }
foreach ($y in @(17, 34, 51, 68)) { $g.DrawLine($pen, 0, [float]($y * $s), [float]$W, [float]($y * $s)) }
# —— 图例 ——
$ly = $H + 6
$g.DrawString("商店街规划图第二稿（120×84 格，约 20 屏；白虚线＝一屏 30×17 格）", $fBig, (Brs @(30, 30, 30)), 6, $ly)
$items = @(@($gUpper, "上层台地"), @($gTown, "镇上"), @($gLow, "河边低地"), @($cliff, "土崖"), @($stone, "石板"), @($dirt, "泥路"), @($water, "泉川"), @($house, "店与住家"), @($civic, "公共建筑"), @($park, "公园"), @($hidden, "隐藏地点"))
$lx = 6
foreach ($it in $items) { $g.FillRectangle((Brs $it[0]), [float]$lx, [float]($ly + 28), 13, 13); $g.DrawString($it[1], $fMid, (Brs @(30, 30, 30)), [float]($lx + 16), [float]($ly + 26)); $lx += 86 }
$g.DrawString("隐藏：①祭典仓库后面的窄缝（旧灯笼、旧长椅，从缝里看广场）　②主街木桥下（叶太的捕虫地）　③铁匠铺后的旧井（夏夜萤火虫）", $fMid, (Brs @(80, 40, 110)), 6, [float]($ly + 52))
$g.DrawString("　　　④竹丛后的崖上展望台　⑤斗虫用品店和餐馆之间沿河上溯，到跌水下的岩棚　⑥西支下游芦苇后的钓位　⑦公园树篱缺口里孩子们的秘密基地", $fMid, (Brs @(80, 40, 110)), 6, [float]($ly + 72))
$g.DrawString("地标：火警瞭望塔（全村最高，四面都看得见）、参道鸟居和石阶、跌水、水车。节点：广场、主街木桥、分水堰、公园。", $fMid, (Brs @(30, 30, 30)), 6, [float]($ly + 96))
$g.DrawString("视线：主街往北看是鸟居和参道；从西口进来先看到火警瞭望塔；过桥前看到餐馆河景座和跌水；从农场来先看到水车和木料场。", $fMid, (Brs @(30, 30, 30)), 6, [float]($ly + 116))
$g.DrawString("门一律朝南：北排店面向广场和主街；主街南侧是公园、高桥家和河边公园；东边过河是工匠街（铁匠铺、木工房、木料场）。", $fMid, (Brs @(30, 30, 30)), 6, [float]($ly + 136))
$g.DrawString("节日：斗虫大会＝赛台和广场；冬物产展＝集会所；百鬼夜行、春山巡游＝广场集合；雨天备选＝集会所、祭典仓库前廊。", $fMid, (Brs @(30, 30, 30)), 6, [float]($ly + 156))
$g.Dispose(); $bmp.Save($dst, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
