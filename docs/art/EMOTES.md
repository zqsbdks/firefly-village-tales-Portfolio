# 人物头顶表情（可替换像素占位）

本文说明表情表现接口，占位图不作为画风基准。正式素材按 [美术标准](GAME_ART_STANDARD.md) 制作，当前玩法接入状态见 [项目进度](../PROGRESS.md)；资料导航见 [美术总入口](README.md)。

`ui/components/emote_bubbles.gd` 是纯表现层 `RefCounted`，不依赖游戏会话、社交、经济或存档模块。显示表情**不会增加好感、奖励或改写游戏结果**。

## 六种占位

| ID | 中文名 | 稳定美术键 |
|---|---|---|
| `happy` | 开心 | `emotes/happy` |
| `sad` | 难过 | `emotes/sad` |
| `surprise` | 惊讶 | `emotes/surprise` |
| `question` | 疑问 | `emotes/question` |
| `heart` | 喜爱 | `emotes/heart` |
| `angry` | 生气 | `emotes/angry` |

2026-11-08 起换成正式泡泡图：`assets/ui/<asset_key 把 / 换成 _>.png`（如 `emotes_happy.png`，由人物样稿 `art_work/characters_sample_20261108/raw/05_头顶表情泡泡.png` 切出，`tools/art/ui/prepare_ui_art.gd`），`texture_for()` 取图，图在就画图、不在才画 9×9 像素占位。六种 ID 对应：开心＝音符、难过＝泪滴、惊讶＝感叹号、疑问＝问号、喜爱＝爱心、生气＝青筋。样稿另外 10 个泡泡（`emotes_silence` 省略号、`sweat` 冒汗、`idea` 灯泡、`sleep` 睡觉、`gloomy` 乌云、`sparkle` 闪光、`heartbreak` 心碎、`shy` 脸红、`dizzy` 晕、`gift` 礼物）先存着备用，加新 ID 时照这个规则取图。不要改变触发 ID 或结算流程。中文名和像素行来自 `catalog()`，返回独立副本。

地图上已接入（`ui/clear_farm/farm.gd`）：和村民聊天、送礼成功后，关掉窗口那 3 秒村民头上冒泡泡（这次好感涨 80 以上爱心、涨了开心、降了生气）；窗口、菜单开着时泡泡时钟停着。泡泡画在地图最上层（`emote_layer`），跟着村民补间后的位置走；人多时离主角近的 32 人优先。

## 地图接入契约

```gdscript
const EmoteBubbles = preload("res://ui/components/emote_bubbles.gd")
var emotes = EmoteBubbles.new()

# 玩家与当前实际在地图上的 NPC；离开的 NPC 自动清理。
emotes.sync_actors(["player", "npc_01"])
emotes.trigger("player", "happy")
# 在实际指令成功之后触发表情，不以表情来决定指令是否成功。
emotes.trigger("npc_01", "heart", 1)

# 菜单/活动暂停、失焦均冻结，不应补算暂停期间时间。
emotes.set_paused(world_paused_or_unfocused)
emotes.advance(delta)

# 在地图 CanvasItem._draw() 内；head_position 来自人物本帧世界位置。
for bubble in emotes.snapshot():
    var head_position = current_actor_head_position(bubble.actor_id)
    emotes.draw_bubble(self, head_position, bubble.emote_id, 2.0)

# 新游戏、成功读档、换地图时都先清掉，再注册当前角色。
emotes.clear_all()
emotes.sync_actors(current_actor_ids)
```

- `register_actor(id) -> bool`：显式注册角色；最多 32 个角色。未知角色不能触发表情。
- `sync_actors(Array) -> bool`：更新完整角色名单，并立即清理已移除角色的可见和排队表情。非法条目忽略；非法容器不修改当前名单；超出上限的条目忽略。
- `trigger(actor_id, emote_id, priority=0) -> bool`：`true` 表示接收或合并，**不代表任何游戏指令成功**。优先级必须为整数，并限制为 0–3。
- `advance(delta)`：只接收有限的正数秒，错误类型、负数、NaN、无穷大无操作。大时间步最多消耗全部 9 秒队列，不循环模拟任意长时间。
- `snapshot() -> Array`：只返回可见气泡，按角色 ID 排序，包含 `actor_id / emote_id / name_zh / asset_key / pixel_rows / color / remaining / duration / priority / queued_count`。返回深复制数据。
- `clear_actor(id)`：同时删除注册和所有表情；再次出现时需重新注册。
- `clear_all()`：清理注册、可见/排队气泡与暂停标志；表情不存档，不在读档后重播。

## 有界显示规则

每个人物最多 **1 个可见 + 2 个等待**，每个显示 **3 秒**。重复当前或等待的同一种表情会合并，绝不刷新计时，因此持续点击不能把一个气泡永久留在头上。更高优先级立即打断当前表情，被打断者直接丢弃，不会稍后重播。等待队列优先显示更高优先级，同级按先后顺序。队列已满时只允许更高优先级替换最低优先级的较新条目，其余请求返回 `false`。

`draw_bubble` 只绘图，不设置相机或 CanvasItem 的变换。传入的是人物头顶的**世界坐标**，气泡随人物移动；图标像素使用单一缩放值（0.5–4），始终等比。地图相机本身也必须保持等比缩放。`bubble_geometry()` 可单独验证位置、尺寸、尾尖和等比关系。

## 验证

`tests/ui/test_emote_bubbles.gd` 覆盖生命周期、队列限额、重复触发、优先级打断/晋升、暂停与恢复、角色移除/重建、无效输入、计时边界、深复制、六种可替换像素元数据、世界坐标几何与实际绘图调用。单测不替代地图上的图形交互验收。
