# 春季房屋图片处理

本目录是图片处理专用的最小 Godot 项目。它直接用 `Image` 读取 PNG，用 JSON／文本读取现有布局和场景，不加载游戏自动加载节点、不导入主项目、不改地图、碰撞或入口。这里只生成素材和静态审阅证据，不运行测试。

从仓库根目录运行：

```powershell
& tools/godot/Godot_v4.6.3-stable_win64_console.exe --headless --path tools/art/style_variety_houses --script prepare_houses.gd -- process
& tools/godot/Godot_v4.6.3-stable_win64_console.exe --headless --path tools/art/style_variety_houses --script prepare_houses.gd -- preview
```

命令最后可增加 `H01 H02` 等阅读编号，只重做指定房屋；最终应运行一次不带编号的完整处理和拼图，以汇总全批记录。图片处理不是回归测试，无需启动测试运行器。

## 输入

- `art_work/style_variety_formal_20261109/houses/geometry.json`：从当前地图冻结的占地、入口、旧图定位与正式画布。
- 同目录 `raw_measurements.json`：生成后人工查看原稿，填写每张的门脚、门高和门宽。完整格式如下。

```json
{
  "records": [
    {
      "id": "H01",
      "raw_file": "art_work/style_variety_formal_20261109/houses/raw/H01_v1.png",
      "door_bottom_px": [800, 900],
      "door_height_px": 200,
      "door_width_px": 110,
      "notes": "坐标示例；必须替换为实际原稿测量"
    }
  ]
}
```

`door_bottom_px` 是门前最低一级台阶接地点的中心，采用像素边界坐标（整幅有效内容底边的下一行），用于对齐现有门格的南边缘；`door_height_px` 是门扇本身的高度，不含台阶。选用经过人工核准的其他等比尺寸时，可为单条增加 `scale_override`，但值不能大于 1。不根据提示词里的尺寸推断测量结果。

## 处理与边界

去底沿用现有 `prepare_season_art.gd` 的纯品红判断和背景邻边去溢色方法。原稿透明区域／底色边裁出后，整栋按同一比例缩小到原占地画布可容纳的最大尺寸，再把人工门脚移到冻结门位。门高 112～144 源像素作为约两格的审阅范围，超出时会留警告。工具拒绝放大、拒绝越界裁切，不通过局部拉伸修改门窗。若门旁固定花器比门槛略低，最多允许整图上移 4 成品源像素（1 世界单位）保留全部内容，并把实际门脚误差写进索引；超过容差必须复核标注或重画。

完整 PNG 保留透明画布，按每格 64 源像素、每世界单位 4 源像素登记。墙身／屋顶行数仅作为后续图层接入元数据；本批不依据新图的 alpha 重新计算碰撞。地面接触阴影只在审阅拼图时生成，不写进正式 PNG。

输出为 `assets/map_world/style_variety_houses/H01.png` 等和独立 `index.json`；不改 `config/art_variants.json`。索引记录尺寸、锚点、门脚、实际门高、原图哈希、等比系数、平移和冻结几何。后续接入应无损导入、最近邻采样、关闭 mipmap。

## 地图局部审阅

`preview` 从冻结 `layout_file` 读地面格种类，从原 `scene_file` 读现有精灵纹理、位置、偏移、缩放、镜像和颜色，仅在输出图片里替换相应房子。每户输出 1280×1024 局部，严格每格 64 像素，额外加入身高 104 源像素的现有图块版主角首帧（`assets/map_format/player/player_walk.png`）作为比例参照。`baseline H01` 可另出指定房屋旧图在原位置的尺度参考。

`*_地图局部_1比1.png` 为场景静态拼图；`*_门位占地核对.png` 叠加 64 像素网格，橙框表示原建筑占地，蓝框是门格，绿框是门前格。来源路径及哈希写入 `reports/style_variety_houses_20261109/地图拼图说明.json`。

这些图片用于尺度、门位和画风检查，不是游戏实机截图。地面用现有纹理依照原格种类铺排，没有模拟实时地面过渡着色器、昼夜、动画、遮挡、互动或移动；也不包含测试通过声明。
