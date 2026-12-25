# v10 防御性窄读取手工移植（独立性能候选）

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

工作目录 `gg_game_v10_perf_work` 从已冻结的 v10 主机工作副本复制。未覆盖 main、原 v10 或 UI 接线目录；最终合并须用显式文件清单，且另做同一版本整轮验收。

## 仅改变读取量，不改变游戏规则

源原型为 `/tmp/gg-v9-narrow-readers/narrow_readers_v9.patch`，SHA-256 `0e5799926280989ca5151b9cffd1e59c7de08a9ee7cfa2ab239108f8a5923816`。没有盲目应用其旧 v9 Session，而是逐处审阅当前 v10 调用后移植。

- `SequencedLedger.resource_snapshot()` 只返回存在的 `money/stamina/slots/revision/committed_seq/compacted_through`，整体深复制；缺失保持缺失，不补默认值、不规范化浮点数。
- `domain_snapshot(key)` 直接深复制所选域；未知域返回新空字典。原来先复制全账本再复制目标域的额外工作消除。
- `SessionLedger` 仅委托这两种读取。已有公开全量 `snapshot()`、序列回执、完整恢复/验证、编码、提交、候选发布都不变。
- 没有新增缓存、身份/版本号捷径、可变对象泄漏或调用者提交权限。

## 26 处当前主机调用审阅

| 调用类别 | 实际需要的字段 |
|---|---|
| 请求顺序、退休与精确回执前置检查 | committed_seq、compacted_through；回执本身仍从完整game域读取 |
| Clock 镜像、食物/耗尽后日终差额 | stamina |
| 钓鱼/斗虫实际会话身份 | revision |
| 医药费与精确槽位损失 | slots、money |
| 同一候选发布、上限核验 | revision、money |
| 捕虫投影、真实工具数量、完整view的资源部分 | slots、stamina、money、committed_seq、compacted_through |
| 外部读取协议窗口/域序号核验 | committed_seq、compacted_through；外部恢复仍先完整解析并校验全部回执和域 |
| 强制日终请求、买卖临时报价、商家钱包 | committed_seq、revision、money |
| **v10杂草投影与实际工具所有权** | slots、stamina；点状态仍取完整gathering域 |
| **v10合成报价** | committed_seq、revision；生产候选与真实cost/reward仍走完整领域与临时账本 |

`SessionLedger.commit_day_end` 的内部完整快照未改，所有固定v6/v7/v8/v9 reader、配置profile与私有v9昆虫算法文件未改。存档版本、配置指纹、物品、价格、掉落、工具、配方、年龄、原始回执和 RNG 均未改。不存在新存档迁移步骤。

## 证据与限制

新 `tests/session/test_game_narrow_reads.gd` 检验值及数值类型完全一致、嵌套槽位/点/虫来源/回执深复制、未知键新对象、缺失键不补值、失败命令/报价不发布、真实v9转换/采集/重放/小数时钟重读、坏计数/回执/点seed/虫来源保留活动对象。

另在同一进程加载实际不同的冻结v10与性能候选脚本，逐边界比较结果、完整账本字节、保留类型的view、待汇聚秒数与保存原字节。路径不同会是正确的API返回差异；最终测试使用同一个输出路径顺序保存两份再比较，因此不剔除任何结果字段。初版测试使用两个不同文件名，只有7个save返回路径差异，所有账本/view/文件内容当时已相同；已修正测试设置并完整重跑，不把它计作产品缺陷。

范围包含：真实旧幼虫转换、全部16点的支付清理与原回执、纤维/木材采购→肥料合成→施肥、0G出售、出货、4+6秒保存边界、手动日终失败、持有26:00的真实旧档失败/重读/恢复、自然195虫旧档转换后继续采集/捕虫/喂养/跨日，以及活动中坏档保护。

原v9性能实测属于原v9：15条混合路径总服务耗时约减少8.7%，大虫箱暖view约减少51%，**capture/feed未改善，不能称全面流畅或60FPS达标**。此移植没有把这些旧测量冒称当前v10数据；当前v10主要交付等价性和安全验证，后续性能或实际GUI结果应单独记录。

### 2026-10-28 01:35 UTC 当前验证结果

- **26套作用域回归 / 53,302检查 / 0失败**，无引擎错误或警告。包括新采集658、完整迁移373、固定v9读者1,515、新窄读取合同104、序列账本10,110及既有经济/生存/时间/虫/村民/变异边界；不与原v10计数重复相加。
- 最终基线/候选配对：**103个边界 / 485检查 / 0差异**。确实实例化两个不同脚本，基线adapter没有新API而候选有；完整结果、原始账本、typed view和保存字节相同。
- 当前并未测量新的v10延迟提升，没有把原v9实测或空闲帧结果冒称当前新玩法收益。
- 日志 `/tmp/gg_v10_perf_scoped/results.json`、`/tmp/gg_v10_narrow_contract.log`、`/tmp/gg_v10_narrow_pairs.log`；配对driver `/tmp/gg_v10_narrow_pairs.gd`；最终报告 `/tmp/gg_v10_pair_a8f592a6cb98304c6440b5bd/report.json`。
- 独立复核/组合UI冷检查仍需相应负责人另记，尚未覆盖main。
