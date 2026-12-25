# 风格多样化服装图片处理

`process_clothes.gd` 继承上一批处理工具，只复用图像切格、去品红、普通服装提取及主角原图读取。入口已覆盖，不能遍历旧物品表，也不写 `assets/items/index.json`。它只处理本批原图、独立层和验收记录，不加载游戏场景、不运行测试。

## 单件任务格式

```json
{
  "schema_version": 1,
  "item_id": "C15",
  "name": "云朵连帽卫衣",
  "hero": "male",
  "motion": "walk",
  "slot": "top",
  "source": "res://art_work/style_variety_formal_20261109/clothes/raw/C15_male_walk.png",
  "output": "res://art_work/style_variety_formal_20261109/clothes/processed/C15_male_walk.png",
  "report_prefix": "res://reports/style_variety_clothes_20261109/C15_male_walk"
}
```

- `hero`：`male` 或 `female`；`motion`：`walk` 或 `run`。
- `slot`：`top`、`bottom`、`full`（上衣和下装合在一层）或 `shoes`。
- `source`、`output`、`report_prefix` 必须使用上述各自目录内的规范 `res://` 路径；不允许目录穿越或写旧资源目录。
- 可选 `cell_rects`：按行排列的 16 个 `[x,y,w,h]` 整数切框，仅在人工确认自动分格不正确时填写。切框不能重叠、越界或为空；它不改变姿势，也不能修补画坏的衣服。

调用方式（引擎路径由当前任务提供，不启动编辑器）：

```text
Godot --headless --path . --script res://tools/art/style_variety_clothes/process_clothes.gd -- res://art_work/style_variety_formal_20261109/clothes/tasks/C15_male_walk.json
```

## 输出和检查范围

输出一张 384×512 真透明服装层；每格 96×128，四行依次朝下、朝上、朝左、朝右，每行四帧。沿用当前主角中位身高 116 源像素、脚底锚点 `(48,126)`，不得为了套用美术标准中的旧 96×120／104 条目缩改现有身体。

报告前缀生成：

- `_qa.png`：16 行、3 列，原像素大小；行按方向及帧顺序，列依次主角原身、独立服装层、换装合成。不只检查四张站立帧。
- `_processing.json`：原图大小、实际切框、缩放倍率、每帧裁切像素数、头部平移量、头部轮廓交并比、服装有效像素和输出状态。

少于／多于 16 格、空帧、原图需要放大、归一化或对齐后裁掉可见像素（Alpha ≥ 0.05）均拒绝正式层输出。处理失败不会删除之前的同名文件，因此每轮生成使用独立文件名，并以本轮记录的 `output_written` 和 `processing_status` 判断结果，不能只看文件是否存在。

`processed_pending_visual_review` 仅表示图片处理完成。每个方向、每一帧仍须实际查看画风、肩颈手腕、腿和鞋的位置、边缘残留、旧身体漏出、款式连续性；不符合就重画。`head_alpha_iou` 只是诊断数据，不是画风或身体对齐的合格分。

## 尚未支持的服饰

普通提取法按旧主角衣物范围扩张，再排除其他衣物标记色。它会剔除脖子以上超过 4 像素的区域并删除细小分离块，不能用于帽子、戴起的帽兜、发夹、发带、围巾手套、挎包或胸针。连帽卫衣仅在帽子自然垂在颈后且不改变头部时属于普通上衣；雨斗篷或戴起帽兜须专门处理，不能假装普通算法已经支持。

本工具预览沿用上一批身体→下装→鞋→上衣的叠法；当前游戏 `prop.gd` 的顺序为身体→下装→上衣→鞋。长裙、套装、长外套的遮挡要求应写入本批独立索引，由后续换装任务接入。本工具不修改运行时，也不代表游戏内换装已经验收。

已用本工作树官方 Godot 4.6.3 无界面处理 `tasks/c04_m_walk_v1.json`，退出码0；首件男主走路版的全16帧静态检查见本批生成记录。其他款式尚未运行；帽子和配饰仍不支持。用户已要求紧急收尾，续作入口为 `art_work/style_variety_formal_20261109/clothes/README.md`。
