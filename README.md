> **Portfolio Copy (Gen-1)**: [日本語 README (README_JA.md)](README_JA.md) ｜ 第2世代（2.5D 立体絵本版・Godot 4.7.2）: [chongjingwuyu-Portfolio](https://github.com/zqsbdks/chongjingwuyu-Portfolio)

# 星野农场 · 项目总入口

Godot 4.6.3 农场生活模拟游戏。唯一玩家入口为 `clear_farm.tscn`；Windows 双击根目录 **`启动游戏.cmd`**，或在 Godot 打开 `project.godot` 按 F5。

## 接手项目

1. [AGENTS.md](AGENTS.md)：项目约定。
2. [交接手册](docs/HANDOFF.md)：运行、测试和已知问题。
3. [项目进度](docs/PROGRESS.md#当前进行中与下一步)：当前状态、未完成内容和下一步。
4. [项目结构与文件归属](docs/PROJECT_STRUCTURE.md)：模块职责、依赖方向、功能定位和新增文件应该放哪里。

设定依据：[游戏档案](docs/design_source/游戏档案.md)、[世界观与主线剧情](docs/design_source/世界观与主线剧情.md)。实现前查对应章节，缺失资料标“暂定／待补”。只在本地 `main` 提交，不推送远端；大改动先确认方案。

## 目录导航

| 位置 | 作用 |
|---|---|
| [core/](core/) | 独立领域规则、时间、种植、交易、生产、畜牧、钓鱼、虫子、成长与事务账本 |
| [runtime/](runtime/) | 游戏会话、地图、配置适配、跨系统命令、内容登记和存读档 |
| [ui/clear_farm/](ui/clear_farm/) | 当前主体的输入、地图、地形和场景绘制 |
| [ui/components/](ui/components/) | 可复用界面、活动表现、反馈、表情与存档组件 |
| [config/](config/) | JSON 配置和带来源的内容资料；登记不等于可玩 |
| [examples/](examples/) | 仍被回归使用的独立宿主与事务示例 |
| [tests/](tests/README.md) | 规则、会话、界面、当前农场、测试辅助、旧档夹具和工具回归 |
| [tools/](tools/README.md) | 按测试、资料生成、启动打包、美术制作分类的开发工具 |
| [docs/](docs/README.md) | 交接、进度、结构规范、当前玩法、系统说明与历史记录 |
| [assets/](assets/) | 正式游戏素材 |
| [art_work/](art_work/) | 生成原稿、提示词和来源记录 |
| [reports/](reports/) | 按任务保存的正式验收证据 |
| `.test_runs/`、`build/`、`.godot/` | 临时验证、导出程序与引擎缓存，忽略入库 |

新增文件先按 [文件归属表](docs/PROJECT_STRUCTURE.md#新文件放哪里) 选择位置；不要在根目录堆临时脚本、截图或版本副本。`CLAUDE.md` 只转引 `AGENTS.md`。

## 玩法与美术

当前主体提供自由耕种、清障、商店出货、钓鱼、村民交谈赠礼、果树畜牧、料理、捕虫斗虫及部分神庙修复；地图已包含农场、商店街、蝉时雨森林和樱坂。具体完成度以进度文件为准。

- [当前试玩说明](docs/gameplay/CLEAR_FARM_PLAYTEST.md)：操作和验收边界。
- [美术总入口](docs/art/README.md)：当前标准、三张已确认参考图、资源、生成记录和工具。
- [历史记录](docs/README.md#历史记录)：旧版本、阶段方案和性能实验；已移除的 `main.tscn`、旧模块面板不是当前启动方式。

## 常用验证

```powershell
python tools/test/run_windows_tests.py --jobs 3
python -m unittest discover -s tests/tools -v
```

Windows 运行器会在隔离副本中执行测试；运行期间不要修改源文件。其他系统、单套测试和图形截图方法见 [测试说明](tests/README.md)。无头测试通过不等于完成画面验收。

本地引擎放 `tools/godot/`，构建输出放 `build/`；引擎、缓存、用户存档和测试副本不进入源码交付包。
