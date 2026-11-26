# 山海驭兽录

《山海驭兽录》是一款以《山海经》为母源的第三人称 3D 单机驭兽冒险。试玩篇「青丘雾谷」从驿火渡开始，经过赤叶坡与听岚台，在归墟门完成一段可存档的旅程。

当前开发版本为 **V0.3 商业品质探索**。烛尾狐采用可重建的蒙皮网格和骨骼动作，赤叶坡与听岚台可体验伙伴带来的路线差异。原版留在 Git 标签 `v0.1`。阶段实机、版本和成本记录见 [V0.3 交付记录](V0.3_PRODUCTION.md)。

## 开始游玩

解压 Windows V0.3 试玩版，双击 `Shanhai-V0.3.exe`。使用 Godot 4.7.1 打开 `project.godot` 并按 F5，也可以运行源码。游戏完全离线。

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

游戏从最近一次存档继续。驿火、F5、「存档并退出」和关闭窗口都会保存，V0.3 使用 `%APPDATA%\Godot\app_userdata\山海驭兽录\journey-v03.json`。

## 录制实机

在项目根目录运行下列命令。FFmpeg 须能从 PATH 调用。结束录制时，在手札中选择「存档并退出」，脚本会输出可分享的 MP4。自动演示走游戏原有的动作与场景逻辑，并使用独立存档。

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\record.ps1 -Game .\build\V0.3\Windows\Shanhai-V0.3.exe -Output Shanhai-gameplay.mp4
powershell -ExecutionPolicy Bypass -File .\scripts\record.ps1 -Game .\build\V0.3\Windows\Shanhai-V0.3.exe -Showcase -Output Shanhai-showcase.mp4
```

## 异兽志

- **烛尾狐**取意青丘九尾狐。九道尾焰与疾走步态构成剪影，擅长用烛火旋打击野兽。
- **听岚鹿**取意夫诸。四枝风角与青白披毛形成辨识度，风枝回响能在攻击时恢复旅人体力，骑乘速度最快。
- **裂碑狰**取意章莪之狰。单角、五尾与碎岩脊甲强调重量，玄岩崩可以打断敌方蓄力。

地形、建筑、异兽、旅人、动作、效果和音乐都由项目代码生成。按地点与交互拆分的代码入口见 `landscape.gd`、`beast.gd`、`traveler.gd` 与 `world.gd`。自动演示和端到端验证由 `showcase.gd` 驱动。
