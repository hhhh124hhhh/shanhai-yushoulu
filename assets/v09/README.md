# V0.9 资产源文件与权属

游戏与独立模型共用 [stylized_meshes.gd](stylized_meshes.gd) 的确定性网格生成器。可直接修改控制点、截面、分枝、屋顶曲面参数及顶点颜色。每个资源在进程内按名称缓存。林地按空间块合批，局部植被和远景雾中山脊关闭实时投影。

| 资源 | 模型构造 |
| --- | --- |
| `wind_pine`、`copper_maple`、`ravine_cedar` | 沿曲线生成连续渐缩截面，增加根须和分叉。横展、圆展与纵向轮廓由各自的枝序决定。叶簇使用非同心截面和不规则边缘，分枝之间保留空隙。 |
| `scree`、`slate`、`escarpment` | 闭合的不对称切面网格。切面角度、体积与色阶分别控制粒石、板岩和岩壁。 |
| `tussock`、`brush`、`berry`、`wildflowers` | 折面叶片、弯茎、侧叶和独立花簇。种植位置在场景侧控制。 |
| `post_roof`、`post_frame`、`gate_pier`、`gate_span` | 曲面瓦顶、带倒角的木构及台基。棚柱脚根据游戏地面高程拟合，标准 GLB 保留平地基准。 |
| `bench`、`bed`、`fire`、`lantern` | 四脚案、软边铺盖、错落的石围火塘与木格纸灯。 |
| `valley_ridge` | 由山脚、前肩、折线山脊、背坡和后脚构成的远景网格。 |

资产全部为本轮为项目编写的程序化原创几何与颜色参数。外部模型、纹理、扫描数据和生成服务使用量均为零。本轮未引入第三方资产授权条款，资产使用权沿用项目的权属安排。Godot 引擎仍按其原有许可分发。参考游戏仅用于观察形体、道路构图及远近分层。

GLB 可由 Godot 4.7.1 重新导出，也可直接导入 Blender。Godot 项目文件夹下运行：

```powershell
godot --headless --path . --script res://scripts/witness_v09_assets.gd -- --output=D:/exported-v09 --export-assets
```

[场景接入](../../landscape.gd)负责树种、位置、阴影、碰撞代理及坡面贴合。[入口牌楼](../../valley_journey.gd)负责组装和各部件高度。[营地设施](../../habitat.gd)沿用原交互坐标。GLB 保存标准网格与顶点色。场景地形拟合、物体淡出、游戏交互及角色行为由项目源码提供。
