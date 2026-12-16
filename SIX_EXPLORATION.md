# 六兽探索闭环 · 鉴湖修整与五兽试点

原型从已验证的鉴湖试点 `0247e5b` 继续。六兽 `kind`、原 GLB、旧 v1 存档与战斗冷却保持兼容；此分支不属于已发布主线。

## 鉴湖画面与可读性

同机位对比能看到：翻掉朝谷地悬空的旧南侧山面，后移和压低山脊，远侧山峰进原有雾域；石碑保留金字并加石砌基座、倒角和小飞檐；南岸青金爪印为原大小 65%，不盖住奖励点；44 处南段旧圆盘树换成 R7 迎客松，保留既有资源与碰撞逻辑。上层播报发现与拾取；下层独立显示探索能力和阻入提示。同一帧可显示两者。

## 手工复测顺序

1. 旧存档从标题选择继续。鉴湖徒步靠水边，看上方发现与下方阻入；换旋龟渡湖，按 F 共鸣；深水按 R 应不下鞍，到浅滩可落地。已领取的南岸奖不再重发。
2. 在丹穴读窄径路标，先用别的兽试走，再骑烛尾狐穿过；抵达末端再查火系资源与高阶兽迹。北段原余烬窄径保留。
3. 同一坡脚分别走迎风线和背风石道，骑听岚鹿走迎风线时观察是否有风致减速／偏移；到坡顶平台验证一次性奖励。
4. 裂碑狰上鞍后到封铃石隙，确认「F 破障」，通过后骑乘原路返回；保存后重开，障碍不应恢复。
5. 丹鬃驳出战但不上鞍，确认「F 开障」，走通采集林；保存再开，荆障、羁绊和经验不重复发。
6. 南段带白泽按 F，用短时青金流光去找最近未拾取兽迹。指引不代为拾取；拾取后改指下一个，近战有有效目标时仍能打出战斗伙伴术。

没有连接用户的 Windows；实拍为云端 Godot GL Compatibility 或另注的渲染方式。Windows ZIP 中 EXE 与同名 PCK 必须同放。

## 自动验收入口

```sh
godot --headless --path . --import
XDG_DATA_HOME="$(mktemp -d)/shanhai-six-beasts" godot --headless --fixed-fps 60 --path . --script res://scripts/check_six_beasts.gd
XDG_DATA_HOME="$(mktemp -d)/shanhai-jianhu-pilot" godot --headless --fixed-fps 60 --path . --script res://scripts/check_jianhu_pilot.gd
XDG_DATA_HOME="$(mktemp -d)/shanhai-foundation" godot --headless --fixed-fps 60 --path . --script res://scripts/check_explore_foundation.gd
```

五兽脚本先从主菜单继续，使用各区域的独立合成旧档；此后走正式 WASD / R / F / E / C / F5 输入，不传送、不清空野兽。听岚鹿对比使用同一只鹿、同起终点：迎风 168 个 60 Hz 物理帧（2.80 秒），背风 416 帧（6.93 秒）；是游戏内脚本路线对比，不是 Windows 性能数据。白泽流光 6 秒；它是方位提示，不是路径规划器。
