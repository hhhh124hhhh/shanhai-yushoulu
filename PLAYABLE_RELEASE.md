# 山海驭兽录 · 青丘雾谷试玩版

从标题页可以开始新旅程或继续已有进度。游玩时按 Esc 或 Tab 打开手札，其中有存档、重开、异兽图鉴、操作指南、设置、返回标题和存档并退出。战败页可以选择从驿火重试，归墟门完成后可以继续探索。

已有旅程重开前会显示确认。取消会保留当前状态与磁盘存档。确认后写入一份干净进度，再从驿火渡重新载入场景。普通试玩沿用 `journey-combat.json` 和上一版的存档兼容入口。主音量和全屏单独保存。

## 可运行版本与实机

| 交付 | 内容 |
| --- | --- |
| [Windows 试玩包](build/Playable/Shanhai-Qingqiu-Windows.zip) | 解压后双击 `Shanhai-Qingqiu.exe` |
| [横屏实机](build/Playable/Shanhai-Gameplay.mp4) | 48.5 秒，1280 × 720。标题、新旅程、结契、上鞍、归墟门、通关和重开 |
| [小红书竖屏](build/Playable/Shanhai-Xiaohongshu.mp4) | 23.2 秒，1080 × 1920。以「这只九尾狐能带你抄近路」开场，串起扑击窗、结契、捷径与三种伙伴技 |
| [竖屏封面](build/Playable/Shanhai-Xiaohongshu-Cover.jpg) | 从成片首段抽帧 |

横屏由从 ZIP 解出的 Windows 版本自动游玩录制。竖屏使用同一可执行文件的 540 × 960 取景，成片包含实机剪辑、中文字幕与经过响度调整的游戏原声。录制脚本使用专用存档，用户的正常存档不参与回放。

## 验证与生产

- [页面验收](build/Playable/page-verify.log)通过。覆盖标题、指南、设置持久化、图鉴、存档继续、取消重开、确认重开、失败重试和通关后继续。
- [原游玩流程](build/Playable/story-verify.log)通过。覆盖两次结契、两条伙伴路线、守兽和读档。
- [Windows 横屏采集](build/Playable/gameplay-capture.log)和竖屏的[旅程采集](build/Playable/portrait-story-capture.log)、[战斗采集](build/Playable/portrait-combat-capture.log)记录了真实引擎运行和事件时点。
- 2026-11-26 13:43:04 开始核对旧流程，13:54:06 生成 Windows 包，13:58:21 完成横屏编码，14:00:49 完成竖屏编码与封面。从首次记录到成片齐备历时 17 分 45 秒，包含工具和机器等待。
- 首轮自动化发现快速切页后旧按钮仍试图拿到焦点，改用当前页按钮的即时焦点后复验通过。使用现有 Godot、FFmpeg 和系统字体，新增工具支出 ¥0。
