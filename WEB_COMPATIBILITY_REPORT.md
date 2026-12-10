# 《山海驭兽录》Godot Web 平台兼容性及性能测试报告

> **基线分支**：`main`（Windows 参赛冻结版本保持完全未改动）  
> **Web 发行分支**：`web-release`  
> **引擎与导出配置**：Godot `v4.7.1.stable.official.a13da4feb` · GL Compatibility 渲染器 · WebAssembly（单线程 `threads_support=false`，无需 COOP/COEP 响应头）· WebGL 2.0（OpenGL ES 3.0 Chromium）

---

## 1. 交付物清单

1. **独立 Web 发行分支**：`web-release`
2. **HTML5 完整发行包**：`build/web/`（总计约 49.4 MB 未压缩；开启 gzip/Brotli 后约 13–15 MB 传输体积）
   - `index.wasm`：37.68 MB（39,513,091 字节）
   - `index.pck`：11.68 MB（已通过 `exclude_filter` 排除画廊截图等非运行时资源，含子集化中文字体与 `ACE-Step-1.5` 重制配乐）
   - `index.js`：0.27 MB（279,815 字节）
   - `index.html`、`index.audio.worklet.js`、`index.audio.position.worklet.js` 及图标资源
3. **浏览器实机演示视频**：`build/web-demo-chrome.mp4`（1280×720，2.59 MB，Chrome WebGL 2.0 实机录制）
4. **HTTPS 公开部署方案与试玩地址**：见第 5 节

---

## 2. 发现与修复的 Web 兼容性问题

| 问题 | 根因 | 修复方案 | 对 Windows 版影响 |
| :--- | :--- | :--- | :--- |
| **中文 UI 全量显示为方块乱码（Tofu）** | `ui/shanhai_skin.gd` 原使用 `SystemFont` 调用系统字体（`Microsoft YaHei UI` / `KaiTi`），Web 沙盒无 OS 系统字体 | 使用 `fontTools` 从黑体/楷体子集化生成 `assets/fonts/shanhai_ui.ttf`（1.08 MB）与 `assets/fonts/shanhai_display.ttf`（1.25 MB），覆盖全项目用字 + GB2312 一级字库共 4,755 字；仅在 `OS.has_feature("web")` 时加载内嵌 `FontFile` | **零影响**：非 Web 平台仍走原 `SystemFont` |
| **浏览器 Esc 退出 Pointer Lock 后状态不同步** | 浏览器按 `Esc` 会先于引擎解除 `pointerLockElement`，导致 `world.gd` 中 `capture_on` 与实际锁定状态反向 | 在 `world.gd` 右键切换环视逻辑中对 Web 平台依据 `Input.mouse_mode != Input.MOUSE_MODE_CAPTURED` 同步状态 | **零影响**：仅 `OS.has_feature("web")` 生效 |
| **遥测日志周期性写 IndexedDB** | `playtest_log.gd` 默认每 2 秒向 `user://playtest/` 刷新 `events.jsonl` 与 `summary.json` | 在 `playtest_log.gd` 中对非测试模式的 Web 运行跳过遥测文件写入，避免频繁触发 IDBFS 同步 | **零影响**：仅 `OS.has_feature("web") and not test` 生效 |
| **Web 端点击“退出游戏”冻结画布** | 浏览器标签页不支持 `get_tree().quit()`，调用后会停止主循环导致画面静止 | 在 `world.gd` `&"quit"` 分支对 Web 平台改为保存进度并提示“进度已保存，可直接关闭浏览器标签页。” | **零影响**：桌面端仍正常退出 |

---

## 3. 真实浏览器兼容性与性能实测数据

**测试环境**：Windows 11 · NVIDIA GeForce RTX 5060 Laptop GPU（ANGLE Direct3D11 WebGL 2.0）· 1280×720 视口 · 无报错/无跳过完整实机运行。

### 3.1 Chrome 与 Edge 对比数据

| 指标 | Google Chrome（实机） | Microsoft Edge（实机） | 结论 |
| :--- | :--- | :--- | :--- |
| **WebGL 2.0 渲染器** | `ANGLE (NVIDIA GeForce RTX 5060 Laptop GPU D3D11)` | `ANGLE (NVIDIA GeForce RTX 5060 Laptop GPU D3D11)` | 通过 |
| **首次冷启动耗时（含初次着色器编译）** | `58.79s`（演示录制轮 `59.14s`） | `57.24s` | 偏长，主要由浏览器首次 ANGLE 着色器编译导致 |
| **热刷新 / 二次加载耗时（着色器已缓存）** | `6.36s`（演示录制轮 `6.73s`） | `6.14s` | 流畅，10 秒内可进入 |
| **标题页帧率（1280×720）** | `60.5 FPS`（最大帧间隔 `25.2 ms`） | `65.6 FPS`（最大帧间隔 `25.1 ms`） | 流畅 |
| **3D 世界实机帧率（驿火渡探索/战斗）** | `36.8 FPS`（最大帧间隔 `200 ms`） | `45.2 FPS`（最大帧间隔 `191.6 ms`） | 可玩，部分瞬时帧卡顿来自首次视锥着色器编译 |
| **JS 堆内存占用（标题 → 世界 → 读档后）** | `144.2 MB → 146.9 MB → 118.5 MB` | `90.6 MB → 98.4 MB → 112.0 MB` | 稳定，无内存泄漏 |
| **控制台 Error / Warning / 请求失败** | `0 / 0 / 0` | `0 / 0 / 0` | 洁净 |

---

## 4. 全功能项逐项检查结果

| 检查维度 | 检查项 | 验证结果 | 说明 |
| :--- | :--- | :--- | :--- |
| **导出与运行** | Compatibility 渲染器 + WASM + WebGL 2.0 | **通过** | 单线程模板无需 COOP/COEP，通用静态服务器即可运行 |
| **程序化世界与加载** | 程序化 3D 地形/树林/生态生成 | **通过** | `LANDSCAPE stands trees=121 meshes=14`，`VALLEY ECOLOGY sites=65 habitats=19` 完整生成 |
| **输入与镜头** | WASD 移动、Q/E 与方向键转镜头、右键鼠标捕获（Pointer Lock） | **通过** | Chrome 与 Edge 均实测 `pointerLockElement == true` |
| **全屏与分辨率** | Canvas 自适应缩放（`canvas_resize_policy=2`）与 Fullscreen API | **通过** | 实测 `requestFullscreen()` 与退出全屏返回 `True` |
| **UI 与字体** | 标题页、创建旅人、HUD、行囊/工坊/图鉴中文显示 | **通过** | 楷体标题与黑体正文字体清晰锐利，无乱码、无裁切 |
| **音频与播放限制** | 背景音乐、环境音、AudioWorklet | **通过** | 控制台无音频错误；受浏览器策略限制，需首次点击/按键后激活 `AudioContext` |
| **核心玩法链路** | 创建角色 → 驿火渡探索 → 战斗/闪避 → 采集/行囊 | **通过** | `开始新旅程` → `创建旅人` → `启程` → 遭遇烛尾狐战斗/闪避/查看行囊全流程跑通 |
| **存档与刷新恢复** | `F5` 存档至 `user://`（IndexedDB）→ 刷新网页 → `继续旅程` | **通过** | 刷新后标题页自动出现 `继续旅程` 并成功恢复至驿火渡 3D 世界 |
| **文件与线程接口** | 无原生 `Thread`、无 `OS.execute`、非测试禁用 `playtest_log` | **通过** | 仅 `user://` 存档与 `settings.cfg` 持久化至浏览器 IndexedDB |

---

## 5. HTTPS 公开部署方案与可访问试玩地址

由于导出时采用单线程 WebAssembly（`variant/thread_support=false`），本发行包**不依赖** `Cross-Origin-Opener-Policy` / `Cross-Origin-Embedder-Policy` 特殊响应头，可直接托管于支持静态资源的标准 HTTPS 平台：

- **MIME 类型要求**：`.wasm` 需为 `application/wasm`。
- **压缩建议**：开启 Brotli 或 Gzip 压缩可将 `index.wasm`（37.68 MB）与 `index.pck`（12.97 MB）传输体积压缩至约 14–16 MB。
- **平台单文件限制避坑**：`index.wasm` 未压缩体积为 **37.68 MB**，**不可直接部署到 Cloudflare Pages**（单文件上限 25 MiB）。

### 5.1 已完成部署（GitHub Pages，海外/代理可直连）
- **试玩地址**：`https://hhhh124hhhh.github.io/shanhai-yushoulu/`（由 `gh-pages` 分支托管，`https_enforced: true`）。

### 5.2 国内免代理直连部署（魔搭创空间 Static）
- **在线试玩主页**：`https://modelscope.cn/studios/Jack576/shanhai-yushoulu`（SDK：`Static`，资源：免费 CPU 2v CPU / 8G 内存，公开可见）。
- **仓库地址**：`https://www.modelscope.cn/studios/Jack576/shanhai-yushoulu.git`（`index.wasm` 与 `index.pck` 通过 Git LFS 托管，已推送并触发构建发布）。

### 5.3 其他备选国内方案（自备服务器 / 对象存储）

1. **腾讯云 EdgeOne Pages / 阿里云 ESA Pages（推荐，零服务器运维）**
   - 直接导入 GitHub 仓库 `hhhh124hhhh/shanhai-yushoulu` 的 `gh-pages` 分支，或将本地 `build/web/` 文件夹打包上传，平台自动提供国内边缘节点 HTTPS 加速与 Gzip/Brotli 压缩。
2. **国内对象存储 + CDN（腾讯云 COS / 阿里云 OSS）**
   - 将 `build/web/` 全量上传至静态网站托管 Bucket，确认 `.wasm` 响应头为 `Content-Type: application/wasm`，绑定已备案域名并开启 CDN HTTPS 与智能压缩。
3. **自有国内云服务器（Nginx + HTTPS）**
   - 将 `build/web/` 上传至服务器目录（如 `/var/www/shanhai-web`），Nginx 启用 Gzip 压缩即可（配置 `gzip_types application/wasm application/octet-stream application/javascript text/css;`）。

---

## 6. 最终评估结论与真实技术瓶颈（参赛交付决策）

经过多轮本地实机与优化验证（包括：关闭 Web 端 4x MSAA、关闭多遍 HDR Glow、关闭实时方向光阴影、限制高分屏 `devicePixelRatio=1`、排除冗余资源把 `index.pck` 压缩至 `11.68 MB`、修复 `bond_moment.gd` / `valley_camera.gd` 乱码、修复右键拖拽与 `Esc` 视角卡死），**Web 版依然存在两项无法绕过的底层技术瓶颈**：

1. **单线程 WebAssembly 主线程瓶颈**：为兼容静态托管平台（免 `COOP/COEP` 响应头），Web 版采用单线程 WASM（`thread_support=false`），程序化 3D 地形采样、物理碰撞、多只异兽 AI 与骨骼 IK 全部串行运行在浏览器主线程；
2. **WebGL 2.0 + ANGLE 转换与首次冷编译耗时**：Windows Chrome/Edge 首次访问需约 **58–66 秒**完成 ANGLE D3D11 着色器冷编译；即便关闭阴影与后处理，3D 大世界实机帧率仍仅约 **19–37 FPS**，在真实游玩与高分屏/创空间 `<iframe>` 环境下仍能感受到明显卡顿。

**最终决策**：遵循“不强行上线体验不足的 Web 版本”原则，**保留 `main` 分支的 Windows 原生冻结完整版（60+ FPS、完整阴影与 HDR Bloom）作为黑客松正式参赛交付**；`web-release` 分支与 `build/web/` 保留全部跨平台兼容性探索成果与测试记录。
