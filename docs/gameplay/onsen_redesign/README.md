# 云隐温泉草图状态

2026-11-18 文档核对批次。本目录的两份 JSON 和两张 PNG 是 2026-11-12 重做温泉时的来源草图，不是尚未接入的新任务，也不是当前运行场景。

- **温泉重做已完成接入（2026-11-12，`37b0f416b`）**：正式布局由 `tools/art/map_grid/maps_batch3.py` 等生成，游戏登记在 `runtime/tile_maps.gd`、`runtime/clear_world.gd`。户外温泉水与可钓范围另有 `tests/clear_farm/test_clear_farm_outdoor.gd` 覆盖；村民汤屋与足汤日程见 `tests/clear_farm/test_clear_farm_villagers.gd`。
- **更衣室与浴巾切换已完成（2026-11-16，`dc7f97823`、`e8e6b02f3`）**：现行为大堂 → 对应更衣室 → 浴场；进入浴场换浴巾，回到更衣室恢复衣服。`tests/clear_farm/test_clear_farm_bath_change.gd` 覆盖男女限制、必经更衣室、存读档和村民。旧草图里一张汤屋室内的结构不能覆盖这套后续实现。
- 原始草图脚本 `tools/art/map_grid/candidates/onsen_v2.py` 仍以本目录为输出路径，所以文件保留原位。重新生成候选草图不等于更新正式游戏。

现行设定先看 [最新设定对照表](../../最新设定对照表.md) 的泡汤要求；布局设计背景见 [云隐温泉重做方案](../云隐温泉重做方案.md)。该根目录文档由另一会话负责，其中仍混有“候选、游戏没动”的旧段落，本轮只在本目录说明实际状态，已列入 [核对报告](../../../reports/cleanup_20261118/文档核对_docs_gameplay_b.md) 供主管衔接。

当前未完成与下一步：本目录没有待重复接入的温泉版本；本次未运行 Godot 或重新验收画面。草图不作为完整视觉验收证据。
