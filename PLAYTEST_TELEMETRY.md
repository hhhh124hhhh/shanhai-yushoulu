# 《山海驭兽录》真人试玩记录

## 开始一轮试玩

1. 启动 Windows 试玩版，照常新开旅程、继续旅程或进入归墟试战。每次启动独立记一局，局内新开、续程、重试和试战分别记录尝试编号。
2. 如果同时录制游戏画面，在试玩开始时开关一次暂停页。记下视频中暂停页出现的秒数，后续可用该帧和日志的 `page` 事件对齐。玩家反馈也请记到视频时间点，例如「02:13 守兽扑击时想闪避，但角色仍在挥杖」。
3. 正常退出后，在 Windows 资源管理器地址栏输入 `%APPDATA%\Godot\app_userdata\山海驭兽录\playtest`。按修改时间找到刚结束的会话文件夹，保留整个文件夹，并与同次录屏和体验反馈一起提供。旧版本游戏存档仍可正常使用。

| 文件 | 内容 |
| --- | --- |
| `events.jsonl` | 按顺序追加的事实记录。每行独立 JSON，包含会话、构建、关卡实例、尝试编号、同步时钟及结构化事件 |
| `summary.json` | 可直接阅读的单局摘要，包括尝试结果、事件计数、死亡窗口、最近状态、实际成功写入或加载的存档快照 |
| `profile.txt` | 日志根目录的本地随机标识。同一数据目录的会话可归组，输入日志不收集账户、文本输入、系统键盘或联网信息 |

Windows 图形版默认开启。命令行参数 `-- --no-playtest-log` 关闭本地记录。`-- --playtest-test` 显式启用自动验证记录，将 `source` 标为 `automated_test`。演示与无界面验证默认跳过，编辑器图形试玩标为 `editor_playtest`。版本取自 `application/config/version`，后续每个发行构建递增。测试存档可通过本地 profile、实际存档文件名和已读写文件的 SHA-256 区分。完全一致的存档副本有相同的快照哈希。目录首次创建时生成随机编号，日志不会修改存档格式。

## 证据与数据口径

| 问题 | 查阅的事件和口径 |
| --- | --- |
| 行程在哪里停滞 | `movement_input` 记录移动或镜头方向键的状态变化。`state_sample` 在探索每 0.50 秒、战斗相关状态每 0.20 秒记录位置、朝向、镜头参数、上下鞍、生命、资源、章节、目标与伙伴状态。`region_enter`、`route_taken`、`trace` 和 `chapter_milestone` 标出路径转折。路线事件表示首次完成，回访从位置样本读取 |
| 输入为什么没有产生动作 | `input` 是玩家请求，`staff_result`、`dodge_result`、`art_request`、`ride_result`、`stone_result` 区分开始、缓冲、受阻、命中、落空及完成。E 的 `interaction` 只表示目标选择，结契、兽迹、驿火的结果事件单独记录 |
| 敌人和伙伴怎样创造了机会 | `guardian_maneuver`、`guardian_target`、`guardian_attack` 记录守兽走位决策、转火、攻击承诺、范围和结果。`partner_intent` 记录意图变化，`beast_attack` 和 `partner_art` 区分自主、指令、野生攻击及命中。`guardian_opening`、`guardian_break`、`ward`、`partner_interrupt` 标出攻防窗口 |
| 哪一次攻击造成死亡 | `death.hit_seq` 引用真实扣血事件，`from_seq` 起覆盖本次尝试至多 12 秒有效游戏时间。失败页、重试或返回标题保留真实时序，重试后再保留 6 秒有效游戏时间。若提前退出或死亡，窗口截止到现有数据。守兽 `attack_id` 在同一场景实例内连接承诺、结果与伤害 |
| 成长和补给有何影响 | `growth`、`resources`、`feed_result`、`shrine` 记录升级、羁绊和资源变化。`save_io` 中真实回读一致才标为写入成功，记录文件名、快照及失败原因。按先后快照查明中途换档、读档与回退 |

`seq` 是单局的主排序键。`ms` 是启动后的单调墙钟毫秒，包含菜单等待，用于与普通录屏对齐。`play_ms` 来自有效物理步进，在暂停页停住，用于比较攻防节奏和重试时间。守兽招式编号 0、1、2 对应扑击、横扫、碎地，异兽种类编号 0、1、2 对应烛尾狐、听岚鹿、裂碑狰。坐标以米为单位。事件与抽样重建的是可分析的试玩轨迹。动画帧、遮挡和玩家当时的感受仍由视频和口述核对。

## 生成 AI 分析材料

```powershell
python scripts/analyze_playtest.py "路径\会话目录" --output "路径\analysis.json"
```

如果暂停页对应日志的 `ms=4000` 和视频的 `00:02.500`，增加 `--video-zero 1.5`，报告会给死亡窗口里的每条事件附加对应的视频秒数。可直接分析完整 JSONL，脚本会识别不完整行、序号缺口和未正常退出的会话。游戏约每两秒批量落盘，满 128 条提前写，死亡、重试决策和退出优先保留。突然终止时尾部可能缺失。磁盘写入失败时，遥测自行停写，游戏继续运行。

首轮分析从可证伪的问题出发，例如「闪避失败是否主要发生在杖击承诺期」。逐次核对伤害类型、攻击承诺与命中间隔、闪避请求与拒绝原因，再看录屏里预警与玩家视角。比较难度时将失败数与有效战斗时间、尝试次数和初始存档状态一起读。战术分析按徒步与三种坐骑分组，拆开伙伴自主与指令的参与、命中和制造破绽。成长按首遇至首契、完成路线与休整、守兽开战和通关分段，核对资源净变动及等级。只在同构建、同入口和相近初始状态下比较，首玩与重复尝试、真人与自动化样本分别统计。单次异常适合复盘，稳定的难度结论需要多局证据。

## 调研依据

- Microsoft Game Studios 的 TRUE 将行为、时序和上下文联合采集并配合其他体验数据。项目将这一方法用于死亡的致死伤害、动作承诺、玩家请求和重试事件。[Microsoft Research](https://www.microsoft.com/en-us/research/publication/true-instrumentation-tracking-real-time-user-experience-in-games/) [CHI 原论文](https://doi.org/10.1145/1357054.1357126)
- Bungie 分享的《Destiny》用户研究区分可用性、艺术意图验证与高水平团队测试。项目据此分开看首次探索、重复守兽试战和自评反馈。[Bungie GDC 演讲](https://gdcvault.com/play/1022355/User-Research-on)
- PlayFab 将分析记录与需要立即影响游戏的事件处理区分，并用事件来追踪成长、机制与关卡难度。本项目只在本机采集，分析在游戏外进行。[Microsoft PlayFab Telemetry](https://learn.microsoft.com/en-us/gaming/playfab/data-analytics/ingest-data/telemetry-overview) [PlayStream 事件能力](https://learn.microsoft.com/en-us/xbox/playfab/data-analytics/ingest-data/playstream-event-capabilities)
