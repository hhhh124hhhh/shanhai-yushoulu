<p align="center">
  <img src="gallery-assets/cover.webp" alt="山海驭兽录 · 骑狐穿行山海之间" width="100%">
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="gallery-assets/teamspark-logo.png">
    <img src="gallery-assets/teamspark-logo-light-bg.png" alt="TeamSpark" height="220">
  </picture>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Godot-4.7.1-ebc584?style=flat-square&labelColor=142d2d" alt="Godot 4.7.1">
  <img src="https://img.shields.io/badge/Version-1.0.2-ebc584?style=flat-square&labelColor=142d2d" alt="V1.0.2">
  <img src="https://img.shields.io/badge/Platform-Windows-ebc584?style=flat-square&labelColor=142d2d" alt="Windows">
  <img src="https://img.shields.io/badge/License-Proprietary-ebc584?style=flat-square&labelColor=142d2d" alt="License">
</p>

# 山海驭兽录

> 以天地为居，以万物为材，以异兽为伴。

为热爱开放世界与东方神话的玩家，打造一个可以自由探索、采集建造、收服异兽的山海世界，让《山海经》不再只是神话，而是可以亲身经历的冒险。

如果《山海经》中的世界真实存在，你会如何在这片充满未知与上古异兽的土地上生存？《山海驭兽录》是一款以中国古典神话《山海经》为灵感，融合开放世界探索、生存制作、异兽驯养与实时战斗的第三人称 3D 单机冒险游戏。玩家将扮演一名初入山海世界的旅人，从采集枝木、开采矿石、制作工具开始，逐渐建造营地、锻造武器、收服异兽，在昼夜与四季变化的世界中探索未知、挑战强敌，走出属于自己的冒险之路。

**主要玩法**

- **自由探索：** 穿越山林、峡谷、湖泊与古老遗迹，寻找资源、发现异兽与未知区域。旅程从驿火渡出发，经过青丘雾谷、丹穴火林与鉴湖泽台，抵达建木天门，包含七处可存档驿火。
- **生存与制作：** 采集自然资源，制作工具与武器，建设营地，体验从一无所有到逐渐成长的过程。
- **异兽驯养：** 收服烛尾狐、听岚鹿、裂碑狰、驳、旋龟、白泽六种特色异兽，培养伙伴，借助不同异兽的能力战斗与探索。异兽有各自的感知、活动范围与可读攻击信号，狩猎需要观察、走位并抓住收势。
- **实时战斗：** 结合近战、远程攻击、闪避及伙伴技能，根据不同敌人的特点选择战术。
- **动态世界：** 通过昼夜、天气、生存状态和资源需求的变化，让探索、成长与战斗相互驱动。

当前版本为 V1.0.2（场景、镜头、界面与音效优化，修复兽迹光球异常放大）。标题页使用实时 3D 驿火渡场景，正式旅程从营地穿过林间进入赤叶坡。制作、工坊与结契说明见 [制作与结契](WORKSHOP_RITUAL_V093.md)。

## 团队与创作过程

**TeamSpark** 是一支专注 AI 原生工作流的独立游戏团队。本项目由 TeamSpark 成员分工协作、借助多种 AI 模型持续创作，覆盖玩法设计、程序化美术、战斗调优、测试基线与发布工程。

从最初的驭兽玩法原型出发，经过商业游戏研究、战斗品质深化、世界扩展、真人试玩、数据遥测与自动化测试，逐步建立核心玩法循环与中层成长循环。

团队不仅探索如何利用 AI 快速制作游戏，更希望验证一种新的团队开发模式：由强模型探索创意与品质上限，通过测试基线保护已有成果，由低成本模型扩展游戏内容，再通过真人体验不断打磨游戏品质——把每个成员从重复劳动里解放出来，专心做判断与取舍。

## 开始游玩

从 [Releases](https://github.com/hhhh124hhhh/shanhai-yushoulu/releases/latest) 下载 Windows 发行包，解压后双击 `Shanhai.exe`。使用 Godot 4.7.1 打开 `project.godot` 并按 F5，也可以运行源码。游戏完全离线。

V1.0 继续读取 V0.9.2 至 V0.9.5 的旅程存档，并写入原有文件 `journey-world-v08.json`（默认位于 `%APPDATA%\Godot\app_userdata\山海驭兽录\`）。青玉契印与挣脱记录随旅程保存。

| 操作 | 按键 |
| --- | --- |
| 移动、疾行、闪避 | WASD、Shift、空格 |
| 转动镜头 | 鼠标；← / → 或右键切换 |
| 攻击、格挡 | 左键或 J、H |
| 切换武器、长枪突刺、藤索弹药 | B、U、Y |
| 交互、采集 | E、C |
| 切换契印、合印、取消加工或施契 | N、灵纹提示时按 E、Esc |
| 行囊、装备、建设、手记 | I、O、K、M |
| 伙伴管理、切换、喂食、同行指令 | G、Q、T、V |
| 异兽能力、上下鞍、观察 | F、R、Z |
| 展开状态、显隐开篇提示、保存 | F1、F2、F5 |

## 异兽狩猎

异兽用视野、近处脚步和受击判断是否注意到玩家。部分异兽会守自己的活动范围；暂时丢失目标时会前往最后感知的位置，搜索失败或追到活动范围边缘就退出追击。出招需要先转向，方向在动作前摇开始时确定，多个野生敌人接近时会错开新出招。

| 异兽 | 可读信号 | 应对 |
| --- | --- | --- |
| 烛尾狐 | 压低身体并收尾意味着扑击；中距离尾火落点先于火团出现 | 横移出落点，等它扑空落地再反击 |
| 听岚鹿 | 鹿角抬高时沿固定风线发力 | 向侧面切出风线，再用藤索牵制 |
| 裂碑狰 | 抬前足，地面出现落点 | 离开范围攻击，趁收势接近 |
| 丹鬃驳 | 压低独角后沿一条路线冲刺，碰障碍会缩短实际冲刺 | 离开直线，等它过身或收势后架枪 |
| 鉴渊旋龟 | 甲壳收紧，水环围绕它自身 | 退离水环，用长枪的距离反制 |
| 建木白泽 | 金瞳聚光并拉开距离，随后释放有限射程的定向光路 | 侧移，再按距离选择近战或投石 |

藤木护臂可以处理有来向的攻击，踏落与水环仍需移动。雨中藤索射程可用防雨扎带补偿，稳枪箍适合格挡后抢收势，同行旋龟可以减轻失误代价。新战斗延续原有装备成长、工位、捕获和结契；归墟守兽仍沿用专门的阶段和破防机制。

## 录制实机

在项目根目录运行下列命令。FFmpeg 须能从 PATH 调用；`-Game` 指向解压后的 `Shanhai.exe`。结束录制时在手札中选择「存档并退出」，脚本会输出可分享的 MP4。自动演示走游戏原有的动作与场景逻辑，并使用独立存档。

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\record.ps1 -Game ".\Shanhai.exe" -Output Shanhai-gameplay.mp4
powershell -ExecutionPolicy Bypass -File .\scripts\record.ps1 -Game ".\Shanhai.exe" -Studies -Output Shanhai-studies.mp4
powershell -ExecutionPolicy Bypass -File .\scripts\record.ps1 -Game ".\Shanhai.exe" -MenuShowcase -Output Shanhai-showcase.mp4
```

可选开关：`-Showcase`、`-MenuShowcase`、`-Portrait`、`-Expansion`、`-Studies`。

## 异兽志

- **烛尾狐**取意青丘九尾狐。九道尾焰与疾走步态构成剪影，擅长用烛火旋打击野兽。
- **听岚鹿**取意夫诸。四枝风角与青白披毛形成辨识度，风枝回响能在攻击时恢复旅人体力，骑乘速度最快。
- **裂碑狰**取意章莪之狰。单角、五尾与碎岩脊甲强调重量，玄岩崩可以打断敌方蓄力。
- **丹鬃驳**取意《山海经》中的驳马，压低独角沿直线冲刺。
- **鉴渊旋龟**取意旋龟，甲壳收紧后以自身为中心展开水环。
- **建木白泽**取意白泽，金瞳聚光后释放有限射程的定向光路。

地形、建筑、异兽、旅人、动作、效果和音乐都由项目代码生成。按地点与交互拆分的代码入口见 `landscape.gd`、`beast.gd`、`traveler.gd` 与 `world.gd`；自动演示和端到端验证由 `showcase.gd` 与 `scripts/check_*.gd` 驱动。

## 开发协作

欢迎参与开发。TeamSpark 的协作约定如下：

**环境**：Godot 4.7.1，克隆后用编辑器打开 `project.godot` 即可运行。游戏完全离线，不依赖外部服务。

**分支与提交**

- `main` 保持可运行状态，不直接 push；改动走 feature 分支 + Pull Request，至少一人 review 后合并。
- 提交信息用中文简述改动与原因，一次提交只做一件事。
- 任务分工走 GitHub Issues + label（`combat` / `world` / `ui` / `audio`），动手前先在 Issue 里认领，避免两人改同一系统。

**验证**：提交 PR 前，运行与改动相关的 `scripts/check_*.gd` 验证脚本（基线清单见各脚本头部说明），全绿再提。这套测试基线是保护已有成果的核心，改坏了已有行为比没做新功能更严重。

**代码约定**

- 代码按系统拆分为根目录单文件（`world.gd`、`beast.gd`、`traveler.gd`、`combat.gd` 等），文件较大，同一时间段一个文件只由一人修改，需要交叉改动时先在 Issue 里协调。
- 跟随现有文件的命名与结构风格，不引入新依赖；地形、异兽、动作、音乐等均由代码生成，新增资产优先走同样的程序化路线。
- 引擎自动生成的 `.godot/`、`*.import` 变更随对应资源一起提交；本地日志、`.bak` 备份文件不要提交。
