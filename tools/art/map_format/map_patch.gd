@tool
extends Node2D
## 地图补丁：节日布置、修好的桥、翻新的房子这类只改一部分样子的情况。补丁场景里只放改动，游戏里叠到原地图上（原地图文件不改）。
## 子节点按名字对应原图的层：图块层（地面数据、墙身、屋顶、区域、房间、标记、改写·*）里画的格盖掉原图那一格；
## 节点层（桥码头、阴影、贴地、摆设、点位、触发点）里的东西复制进原图；erase 是要删的格（层名 → 格子列表），
## remove 是要藏起来的原图节点（路径相对地图根节点，比如“摆设/水井”）。用法见 map_root.gd 的 apply_patch。

@export var patch_name := ""
@export var erase := {}
@export var remove := PackedStringArray()
