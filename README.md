# 山海驭兽录

《山海驭兽录》是一款以《山海经》为母源的第三人称 3D 单机驭兽冒险。扩展试玩篇从驿火渡开始，经过青丘雾谷、丹穴火林与鉴湖泽台，最终抵达建木天门，包含七处可存档驿火与六种异兽。

当前试玩版包含启动页、存档继续、重开确认、失败重试、通关页、图鉴和设置。最新品质深化版位于 `build/R2/`；性能、镜头、伙伴路线、探索事件和建木结尾整改见 [第二轮品质分析](QUALITY_R2.md)，三版本回归与遥测见 [第二轮测试报告](QUALITY_R2_TEST_REPORT.md)。首轮内容规模与生产效率保留在 [内容扩展分析](EXPANSION_V1.md)。

## 开始游玩

解压 Windows 试玩包，双击 `Shanhai-Qingqiu.exe`。使用 Godot 4.7.1 打开 `project.godot` 并按 F5，也可以运行源码。游戏完全离线。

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

从标题页选择「开始新旅程」，或按 Esc / Tab 后选择「重开游戏」。已有进度需要确认才会替换。战败可从最近的驿火重试。归墟门完成后可以继续探索。

## 录制实机

在项目根目录运行下列命令。FFmpeg 须能从 PATH 调用。结束录制时，在手札中选择「存档并退出」，脚本会输出可分享的 MP4。自动演示走游戏原有的动作与场景逻辑，并使用独立存档。

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\record.ps1 -Game .\build\Playable\Windows\Shanhai-Qingqiu.exe -Output Shanhai-gameplay.mp4
powershell -ExecutionPolicy Bypass -File .\scripts\record.ps1 -Game .\build\Playable\Windows\Shanhai-Qingqiu.exe -MenuShowcase -Output Shanhai-showcase.mp4
```

## 异兽志

- **烛尾狐**取意青丘九尾狐。九道尾焰与疾走步态构成剪影，擅长用烛火旋打击野兽。
- **听岚鹿**取意夫诸。四枝风角与青白披毛形成辨识度，风枝回响能在攻击时恢复旅人体力，骑乘速度最快。
- **裂碑狰**取意章莪之狰。单角、五尾与碎岩脊甲强调重量，玄岩崩可以打断敌方蓄力。

地形、建筑、异兽、旅人、动作、效果和音乐都由项目代码生成。按地点与交互拆分的代码入口见 `landscape.gd`、`beast.gd`、`traveler.gd` 与 `world.gd`。自动演示和端到端验证由 `showcase.gd` 驱动。
