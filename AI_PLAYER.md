# 《山海驭兽录》AI 玩家测试

适用于 `0.3.0-playtest.2`。Windows 游戏客户端使用与真人相同的菜单、键盘和鼠标入口。运行器为每局创建独立存档目录，默认从新档开始。`--seed-save` 可以复用一份归档原始字节，并在报告里记录起点 SHA-256。

## 启动

运行器需 Python。视觉模式和桌面截图使用 Pillow。默认的 `--driver desktop` 通过 Windows 发送输入，单台桌面逐局运行并保持游戏窗口前台，避免人工输入混入 AI 样本。`--driver game_events` 是实验室适配器，支持无前台焦点的状态测试。按键走 Godot 的正常输入队列，鼠标事件走实际视口，图像来自游戏渲染。它仅在 AI 专用进程中启用，状态模式未要求截图时可无界面运行。视觉模式可通过 `--vision-width` 调整传给模型的截图宽度，默认 640 像素。

```powershell
python scripts/ai_player.py --game "路径\Shanhai-Qingqiu-AI-Player-R1.exe" --mode script --driver game_events --seconds 45

python scripts/ai_player.py --game "路径\Shanhai-Qingqiu-AI-Player-R1.exe" --mode state --driver game_events --base-url http://127.0.0.1:11434/v1 --model "本机文本模型名称" --json-mode --seconds 240 --decisions 65

python scripts/ai_player.py --game "路径\Shanhai-Qingqiu-AI-Player-R1.exe" --mode vision --base-url http://127.0.0.1:11434/v1 --model "本机视觉模型名称" --seconds 120 --decisions 30 --save-frames
```

Windows 压缩包内含脚本。解压版的命令把 `scripts/` 改为 `tools/`。国产模型可用 Ollama 或 OpenAI 兼容 Chat Completions 连接本地 MiniCPM、Qwen，或提供远程服务的 `--base-url` 与 `--api-key-env`。状态模式可用文本模型，包括 DeepSeek。视觉模式需要支持图像输入的模型，例如 Qwen-VL。若提供方支持 JSON mode，可启用 `--json-mode`。阿里云可用 `--thinking-off` 控制支持该字段的模型。API 密钥取自进程环境，发行包和记录只含调用元数据。远程视觉模式会把当次游戏截图发往指定的模型服务。

## 操作边界

| 试玩来源 | 模型或策略输入 | 可用操作 |
| --- | --- | --- |
| `player` | 真实画面、键鼠操作 | 正常游玩 |
| `vision_ai` | 仅游戏客户区截图、当前目标和近期操作结果 | 限时方向键、转镜头、普通按键、游戏窗口内点击 |
| `state_ai` | 菜单、HUD 文本、角色自身粗略运动、画面内且视线可达的目标粗略方位 | 同上，以及按 HUD 罗盘、路标卡移动，按可见提示结契、骑乘与互动，选择战术执行 |
| `scripted_ai` | 与状态 AI 同一可见信息 | 固定的输入回归流程，用于验证链路 |
| `automated_test` | 原有程序回归数据 | 原有测试入口 |

本地技能以约 20 Hz 更新，有执行时限。高层模型在较长时间尺度选择路线或战术，请求在后台执行，本地技能继续运行到结束或被新决策替换。状态 AI 在等待回复且没有执行技能时，可对 HUD 上的扑击、横扫和碎地提示立即走位、择时闪避。防御动作单独记录，使用 `--no-reflex` 可做同条件对照。模型命令经过白名单、参数范围和状态检查。请求期间若菜单或关键战斗状况变化，旧决策会被丢弃。状态模式能跟随预先公开的地图路标，视觉模式自行看图。游戏遥测属于独立证据，运行期间只读取观察通道。敌人 AI 决策、未表现的判定状态和保存文件仅用于事后分析。窗口失焦时释放该运行器按下的键并停止操作。

## 消耗和复盘

`--seconds`、`--decisions`、`--cadence`、`--max-tokens`、`--timeout` 分别约束试玩、调用次数、最小调用间隔、模型单次输出和网络等待。按模型实际返回的 token 统计。使用云模型时，可传入每百万 token 的输入和输出价格，计算估算金额。请求失败会在摘要中保留原因。终点由游戏实际完成页和尝试结局复核。需要通关作为批次验收标准时使用 `--require-complete`。

每局 `run.json` 指向会话目录。该目录保留 `events.jsonl`、`summary.json`、`ai_decisions.jsonl`、`ai_summary.json`。AI 侧记录决策理由、发送的输入、可见变化、超时和受阻等结果。原游戏日志独立给出伤害、捕捉、坐骑状态、补给和实际存档。两套记录用会话号、游戏序号锚点和墙钟对齐。普通录屏可用原试玩方案对齐。

```powershell
python scripts/analyze_playtest.py "run.json 里的 session_directory" --output "analysis.json"
```

同一构建、同一起始存档与同一时间预算下，分开比较视觉 AI、状态 AI、脚本对照和真人。用结契、补给、胜利、失败后重试等真实事件判断到达阶段。遇到停滞先复核失败动作、画面及该段资源变化，区分看错提示、路线受阻、局部执行失败和模型策略问题。

## 研究依据

- Voyager 通过技能库、环境反馈和迭代决策执行长程目标。本项目用显式本地操作技能和可见反馈验证类似分工。[Voyager 论文](https://arxiv.org/abs/2305.16291)
- VPT 使用实际游戏帧和动作数据训练可实时操作的策略。本项目保留纯画面的独立评估入口。[VPT 论文](https://cdn.openai.com/vpt/Paper.pdf)
- Windows 输入和模型适配参考官方接口。[Win32 SendInput](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput) [Ollama API](https://docs.ollama.com/api/openai-compatibility) [Qwen-VL Chat Completions](https://help.aliyun.com/en/model-studio/qwen-vl-compatible-with-openai) [DeepSeek JSON Output](https://api-docs.deepseek.com/guides/json_mode)
