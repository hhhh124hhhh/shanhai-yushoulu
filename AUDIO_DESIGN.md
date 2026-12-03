# 《山海驭兽录》声音专项

## 创作依据

璃月制作特辑展示了中国传统乐器与管弦乐团的合作，原声专辑也为地域探索和战斗保留了各自的曲目。本作采用古琴、箫、笛、阮、琵琶与弦乐的音色方向。由箫与古琴描绘雾谷，山路用较明亮的笛声与扬琴，战斗用鼓皮、木击和短促拨弦建立节奏。参考 [HOYO-MiX 璃月录音特辑](https://www.youtube.com/watch?v=pFrKZxStL_U) 与 [璃月原声专辑](https://genshin.hoyoverse.com/en/news/detail/6448)。

任天堂曾说明《旷野之息》的配乐以钢琴音色为主，并追求鸟鸣等近处环境声音的可信度。本作用间歇配乐留出风、水、脚步和鸟鸣的聆听空间，再用交战节奏标记明确的危险。参考 [任天堂开发者访谈](https://www.nintendo.com/en-gb/News/2023/May/Ask-the-Developer-Vol-9-The-Legend-of-Zelda-Tears-of-the-Kingdom-Chapter-1-2383804.html) 与 [《旷野之息》声音与配乐说明](https://www.nintendo.com/us/store/products/the-legend-of-zelda-breath-of-the-wild-deluxe-x8lp-boxset-127953/)。

《凯娜：精神之桥》使用巴厘竹制加美兰乐团录音，把有辨识度的击奏音色融进灵性叙事。本作将这个思路用于合印、制作和成长的声音标记，以轻磬和木质共鸣区分仪式与操作。参考 [作曲者发行页及录音说明](https://theophany-rmx.bandcamp.com/album/kena-bridge-of-spirits-original-game-soundtrack)。

以上商业录音用于研究。本项目的游戏与录制素材来自工程既有声音、ACE-Step 本地文生音乐和项目内合成音效。

## 既有素材评估

| 既有声音 | 工程检查 | 处理 |
| --- | --- | --- |
| 全局背景曲 | 24 秒单声道合成，16 kHz。每秒一个拨弦音，带三层回声和连续低音，主题易辨认。原先从标题到战斗共用整段循环。 | 保留为工坊间歇曲，继续使用原旋律和音色。 |
| 风和篝火 | 4 秒局部循环，通过距离衰减定位既有地标。音色有明确的气流与爆裂区别，短循环首尾的包络容易形成周期。 | 继续随原地标播放，加入较长的立体声环境床和动态天气混合。 |
| 脚步、蹄声和骑乘 | 短时合成瞬态搭配音高变化，动作节奏清楚。旧版共享 8 个声道，连击和步伐会相互抢占。 | 保留原音色，拆分为环境动作与战斗播放池。 |
| 杖风、预警和异兽技能 | 连续扫频、短噪声及泛音用于表现不同材质和招式阶段。 | 保留预警和大部分技能音，给高频操作补充杖击、受击和闪避的瞬态层次。 |
| 采集、锻造、仪式、界面 | 多个行为复用石击或通用音阶。仪式开始、窗口应答和成功的区别主要来自画面。 | 木、矿、金属各用独立合成，完成事件与界面各用独立短音。 |

音档检查基于源合成参数、解码、实机录制和响度观测。当前工具无法回传可供听辨的音频，完整的人工听感验收未完成。

## 声音逻辑

- 配乐由全局 `GameAudio` 接收场景状态，两个播放器负责交叉淡化。首页和旅程切换期间播放器跨场景保留。交战按危险、交手、守兽逐级提高强度，脱战等待 2.5 至 5 秒。地区、雨天、骑乘等低紧迫度变化经过 2.2 秒确认。
- 首页、骑乘、危险、交手、守兽和结契仪式使用循环。营地、雾谷、高地、夜晚、雨天和工坊之间切换时缓存未播完的探索段落。自然播放完成后安静 18 至 32 秒。
- 环境层持续运行，以平滑增益响应昼夜、天气和水体范围。鸟鸣与异兽声使用独立随机间隔和空间衰减；任务完成提示音暂时将背景配乐压低 8 dB。脚步、采集等声音有独立的播放池与总线，连续操作时不会占用战斗声音的声道。
- 主音量沿用现有设置。总线分为 Music、Environment、Foley、Combat、UI、Accents，经 Master 输出，Master 设 −1 dB 峰值上限。

## 音乐清单

| 游戏情境 | 音频 | 来源 |
| --- | --- | --- |
| 实时 3D 首页 | `title.ogg` | ACE-Step，古琴主题、箫与弦乐 |
| 日间雾谷 | `valley.ogg` | ACE-Step，古琴与箫 |
| 听岚台及高地区段 | `heights.ogg` | ACE-Step，笛、扬琴与低弦 |
| 入夜 | `night.ogg` | ACE-Step，低箫和古琴泛音 |
| 雨天 | `rain.ogg` | ACE-Step，疏朗的暗色拨弦 |
| 骑乘 | `ride.ogg` | ACE-Step，木击与琵琶节奏 |
| 营地 | `camp.ogg` | ACE-Step，阮与扬琴 |
| 工坊和制作 | `score.gd` | 项目原有 24 秒合成曲，作为间歇段落 |
| 危险接近 | `danger.ogg` | ACE-Step，稀疏木质脉冲与弦乐 |
| 普通战斗 | `battle.ogg` | ACE-Step，拨弦与皮鼓 |
| 守兽战斗 | `boss.ogg` | ACE-Step，低鼓、短弦与重拍 |
| 合印 | `ritual.ogg` | ACE-Step，磬音、箫与古琴 |
| 章节完结 | `chapter.ogg` | ACE-Step，柔和收束主题 |

ACE 曲目均由 `scripts/render_audio_score.py` 的原始提示词和 Seed 生成。模型为本地 ACE-Step 1.5 Turbo，纯器乐模式。母带去除生成首尾填充，循环曲做首尾交叠，再统一响度后转为立体声 Ogg Vorbis。配器描述是制作方向。模型安装附带 MIT 许可。

## 环境及事件音效清单

| 位置 | 音频或工程来源 | 用途 |
| --- | --- | --- |
| `assets/audio/environment` | `wind`、`rain`、`water`、`night` | 风、雨滴、近水与夜虫底声 |
| `assets/audio/environment` | `bird_1`、`bird_2`、`bird_3`、`beast` | 三种鸟鸣与带泛音的异兽远声 |
| `assets/audio/effects` | `strike`、`dodge`、`hurt`、`wood`、`mine`、`forge` | 杖击、闪避、受击、砍树、采矿、锻打 |
| `assets/audio/effects` | `ui`、`crafted`、`bonded`、`growth`、`chapter` | 菜单交互、制作完成、结契、升级和章节收束 |
| `world.gd` | 原有脚步、蹄声、杖风、预警、技能、骑乘等合成音色 | 原有行为反馈及缺失资源回退 |
| `valley_journey.gd` | 原有峡谷风与篝火合成循环 | 原有地标的空间声音 |

所有新增环境及事件声音由 `scripts/render_sound_effects.py` 合成，可由脚本重新生成。音频输出文件是 Ogg Vorbis，模型、Python 环境和外部工具留在制作机上。

## 实机验收

- [音频文件清单](build/audio-pass/Audio-assets.csv)记录各文件的来源、时长、声道、采样率、响度、峰值与散列。循环文件另记录首尾采样差。
- 循环母带再编码后复测，六首循环曲的首尾采样差为 −82.4 至 −63.1 dBFS。首页和骑乘分别由 −16.7 与 −13.3 dBFS 降至 −77.2 与 −63.1 dBFS。
- [动静态切换日志](build/audio-pass/environment.log)覆盖首页、营地、临水日间、雨天、夜间的曲目选择与播放状态。[章节日志](build/audio-pass/chapter.log)用建木前置进度验证实际点亮最后一处驿火后的音乐和结束页。
- [工坊与结契实机](build/audio-pass/workshop.log)通过 24 项检查。[守兽实录日志](build/audio-pass/guardian.log)记录闪避、上鞍协战、打断和获胜。旧版与专项版的守兽展示脚本都未触发听岚鹿卸力与反击一段，固有行为可对照 [旧版日志](build/audio-pass/old-guardian.log)。
- 两条成片源于 Godot 录下的画面和混音。横屏分段展示环境、工坊、结契、骑乘、守兽和章节结束。竖屏使用 540×960 独立取景，输出 1080×1920。剪辑处理包括镜头切分、字幕、切点短淡化和整体响度调整。

| 交付 | 验证 |
| --- | --- |
| [Windows x64 便携包](build/audio-pass/Shanhai-Audio-Windows.zip) | 解压后运行 `Shanhai-Audio.exe`。独立解压启动正常。[启动日志](build/audio-pass/windows-smoke.log) |
| [玩法基线](build/audio-pass/final-verification/baseline.json) | 13/13 通过，覆盖存档与进度、营地、骑乘、区域路线、战斗、页面及渲染。 |
| [横屏声音实录](build/audio-pass/Shanhai-Audio-Gameplay.mp4) | 76.9 秒，1280×720，30 fps，48 kHz 立体声。综合响度 −17.5 LUFS，真峰值 −1.1 dBTP。 |
| [小红书视频](build/audio-pass/Shanhai-Audio-Xiaohongshu.mp4) · [封面](build/audio-pass/Shanhai-Audio-Xiaohongshu-Cover.jpg) | 27.4 秒，1080×1920，30 fps，48 kHz 立体声。综合响度 −16.9 LUFS，真峰值 −1.6 dBTP。 |
