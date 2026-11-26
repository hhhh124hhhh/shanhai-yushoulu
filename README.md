# 山海驭兽录

《山海驭兽录》是一款以《山海经》为母源的第三人称 3D 单机驭兽冒险。试玩篇「青丘雾谷」从驿火渡开始，经过赤叶坡与听岚台，在归墟门完成一段可存档的旅程。

当前开发版本为 **V0.3 战斗专项**。杖击与伙伴技在动作的接触阶段结算，骑乘从坐骑侧面上鞍。资料、实机和成本见 [战斗专项记录](COMBAT_STUDY.md)。上一阶段见 [V0.3 品质探索交付记录](V0.3_PRODUCTION.md)。

## 开始游玩

解压 Windows 战斗专项包，双击 `Shanhai-Combat.exe`。使用 Godot 4.7.1 打开 `project.godot` 并按 F5，也可以运行源码。游戏完全离线。

| 操作 | 按键 |
| --- | --- |
| 移动、疾行 | WASD、Shift |
| 转动镜头 | ← / →，或右键切换鼠标环视 |
| 杖击、闪避 | 左键或 J、Space |
| 结契、激活驿火 | E |
| 伙伴技、骑乘 | F、R |
| 更换伙伴、喂灵果 | Q、T |
| 手札、存档、隐藏界面 | Tab 或 Esc、F5、F9 |

用杖击把烛尾狐的体力降至四成左右，闪避扑击，趁落地用契印。骑狐可以过赤叶坡两盏火灯之间的余烬窄径，骑鹿可以穿过听岚台后的迎风坡。烛火旋留下余烬，紧接杖击可引爆。喂灵果或共同战斗可提升伙伴等级。驿火提供治疗、补充契印和存档，也会成为旅人体力耗尽时的返回点。挑战归墟门的裂碑狰后，靠近门下激活最后一处驿火。

面对目标并靠近后挥杖。接近伙伴侧面按 R 上鞍，落脚点受阻时可换一侧。游戏保存至 `%APPDATA%\Godot\app_userdata\山海驭兽录\journey-combat.json`，首次进入可继续原有 V0.3 存档。

## 录制实机

在项目根目录运行下列命令。FFmpeg 须能从 PATH 调用。结束录制时，在手札中选择「存档并退出」，脚本会输出可分享的 MP4。自动演示走游戏原有的动作与场景逻辑，并使用独立存档。

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\record.ps1 -Game .\build\Combat\Windows\Shanhai-Combat.exe -Output Shanhai-gameplay.mp4
powershell -ExecutionPolicy Bypass -File .\scripts\record.ps1 -Game .\build\Combat\Windows\Shanhai-Combat.exe -Showcase -Output Shanhai-showcase.mp4
```

## 异兽志

- **烛尾狐**取意青丘九尾狐。九道尾焰与疾走步态构成剪影，擅长用烛火旋打击野兽。
- **听岚鹿**取意夫诸。四枝风角与青白披毛形成辨识度，风枝回响能在攻击时恢复旅人体力，骑乘速度最快。
- **裂碑狰**取意章莪之狰。单角、五尾与碎岩脊甲强调重量，玄岩崩可以打断敌方蓄力。

地形、建筑、异兽、旅人、动作、效果和音乐都由项目代码生成。按地点与交互拆分的代码入口见 `landscape.gd`、`beast.gd`、`traveler.gd` 与 `world.gd`。自动演示和端到端验证由 `showcase.gd` 驱动。
