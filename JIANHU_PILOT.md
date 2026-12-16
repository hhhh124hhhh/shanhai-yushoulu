# 鉴渊旋龟 × 鉴湖 · 玩法试点

基于 `main` 的 `cc810e6` 单独开发。没有调整六兽的 kind 顺序、没有替换 GLB，也没有给其他五兽新增奖励。旧存档仍是 v1；新南岸奖励以可选的 expedition 标记保存。旧档已共鸣的状态保留，可领取一次新南岸奖励，再按 F 不重新加羁绊。

## 手动试玩

先用存档副本确认「继续旅程」可直接打开。到南段鉴湖泽台，从北岸有石碑的通道试走；徒步或别的坐骑靠近深水时，应先减速、后被挡住，并显示旋龟提示。北段道边潭仍使用原有阻入逻辑。

1. 派出鉴渊旋龟，按 R 上鞍，顺北岸标记往湖内走。
2. 在共鸣标记附近按 F；不能只站三秒拿到奖励。共鸣后看光引和湖面波纹。应获得羁绊 +3、经验 +12，原有回春和灵果 +2 保留。
3. 湖面深水中按 R 应被挡住，不会掉下坐骑。顺光引走到南岸浅滩再按 R。
4. 徒步靠近秘宝台按 E，得石英 +2 和一条白泽兽迹线索。重复按键或存档重开不能重领。
5. 骑裂碑狰或丹鬃驳测试原石隙、荆障。按 F 只有可执行时才消耗探索输入；错兽、缺骑乘条件或探索冷却时，已有战斗技能仍可尝试。探索与战斗冷却各自计时。

鉴湖圆盘中心仍为 `(-25,-180)`，共鸣圈放在 `(-30,-184)` 的深水处，避开位于 `(-24,-178)` 的必经驿火；南岸秘宝台在 `(-28,-198)` 附近。阻入与安全下鞍的浅水界限是 0.42 米。

## 脚本定位

- `beast_capabilities.gd`：只读物种能力表。`explore_actions.gd`、`world.gd`、`hud.gd`：F 状态快照、执行与情境提示。
- `valley_topography.gd`、`valley_routes.gd`、`landscape.gd`：地形授权、原北潭、南岸浅滩；`world.gd` 同步移动、上下鞍和旧档落点保护。
- `expedition.gd`、`valley_interactions.gd`、`jianhu_visuals.gd`：共鸣、光引、南岸 E 奖励、演出；`valley_journey.gd`、`companion_studies.gd`、`expansion_showcase.gd`：现有门障、观察提示与演示衔接。
- `scripts/check_explore_foundation.gd`、`scripts/check_jianhu_pilot.gd`：底座与闭环验证。`scripts/check_quality_r2.gd` 的旧被动共鸣断言改验主动共鸣。

验证脚本从隔离的测试档打开正式场景，不读个人存档。Windows 包默认 GL Compatibility；将 EXE 与同名 PCK 放在同一个目录。

## 云端验证

- Godot 4.7.2 Linux：底座 76/76、鉴湖 37/37、原有七组主线回归通过。闭环从主菜单继续合成的旧档，以正常键鼠完成。鉴湖 GL 已有实拍，不等同于 Windows 真机。
- 地形：原湖中心不挪，水上行进的走廊在 x≈-32 至 -26；修平南岸局部浅滩，测试路径最大水深约 0.89 米。湖心没有沿用靠驿火的旧触发位置。
- 旧 `--expansion-showcase` 整段自动演示在 R7 基线和试点都卡在更早的首狐步骤。其鉴湖片段独立跑通，不拿它冒充主线实测。

```sh
godot --headless --path . --import
XDG_DATA_HOME="$(mktemp -d)/shanhai-foundation" godot --headless --fixed-fps 60 --path . --script res://scripts/check_explore_foundation.gd
XDG_DATA_HOME="$(mktemp -d)/shanhai-jianhu-pilot" godot --headless --fixed-fps 60 --path . --script res://scripts/check_jianhu_pilot.gd
```
