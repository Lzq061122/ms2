# V2-COCKPIT-001 / MiniMax M4 独立设计试验

RX-93 ν 高达驾驶舱的独立重设计方案。本目录是自包含的试验产物，不修改现有游戏。

- 交付分支：`codex/cockpit-001-minimax-m4`（从 `main` 的 `2bde3d4` 拉出的独立 worktree）
- 全部产物在 `experiments/cockpit-001/` 下
- 设计说明、自审与修订记录见 [REPORT.md](REPORT.md)

## 目录

| 路径 | 内容 |
| --- | --- |
| `concepts/REFERENCE_NOTES.md` | 实际查看过的参考资料、原作已确认事实与本作原创推定的分界 |
| `concepts/CANDIDATES.md` | 两个候选方案的量化对比与选型理由 |
| `concepts/graybox/A/`、`concepts/graybox/B/` | 两个候选方案的灰盒实测渲染 |
| `concepts/ref_crops/` | 参考图裁切（仅供对照，未用于生成任何像素） |
| `prototype/blender/` | 全部建模源码：`layout.py`（几何唯一来源）、`geo.py`、`build_cockpit.py`、`projection.py`、`measure_occupancy.py`、`analyze_graybox.py` |
| `prototype/blender/build/` | 构建产物：`cockpit.glb`、`cockpit.blend`、`layout.json` |
| `prototype/godot/` | Godot 工程：驾驶舱场景、三块 MFD、HUD、环幕外部代理、截图/录像/页面导出 |
| `evidence/shots/` | 修订后 1920×1080 驾驶位截图（8 张） |
| `evidence/views/` | 侧视、俯视、正视剖面、四分之三剖面、Arm Raker 近景、踏板近景 |
| `evidence/mfd/` | 三块 MFD 的原始页面图（11 张） |
| `evidence/record/` | 真实操作录像 `operation.avi`（1920×1080，30 fps，20.3 s）与逐步操作日志 |
| `evidence/draft/`、`evidence/mfd_draft/`、`evidence/views_draft/` | 冻结初稿的同机位图，用于修订前后对照 |

已知最重要的一项缺陷（操纵球与手遮挡侧 MFD 约 12.3%）记录在 [REPORT.md](REPORT.md) 第 9 节。

## 重跑

工具链（本次实际使用的版本）：Blender 5.3.0、Godot 4.7.2（Vulkan Forward+）。

```bash
# 1. 重建模型与布局（唯一几何来源 layout.py）
cd prototype/blender
blender -b --python build_cockpit.py -- build/cockpit.glb build/layout.json build/cockpit.blend

# 2. 驾驶位截图 / MFD 原始页 / 操作录像
cd ../godot
godot --path . --resolution 1920x1080 --scene res://cockpit.tscn -- \
      --mode=shots --out=<abs>/evidence/shots
godot --path . --resolution 1920x1080 --scene res://cockpit.tscn -- \
      --mode=mfd   --out=<abs>/evidence/mfd
godot --path . --resolution 1920x1080 --scene res://cockpit.tscn \
      --write-movie <abs>/evidence/record/operation.avi --fixed-fps 30 -- \
      --mode=record --out=<abs>/evidence/record --frames=0

# 3. 外部视图与近景
godot --path . --resolution 1920x1080 --scene res://render_views.tscn -- \
      --glb=<abs>/prototype/blender/build/cockpit.glb \
      --layout=<abs>/prototype/blender/build/layout.json \
      --out=<abs>/evidence/views

# 4. 驾驶位各屏幕像素占比
cd ../blender && python measure_occupancy.py
```

`--light=neutral` 可切换到无色中性光，用于只看形体与比例。

## 交互操作（可实际运行）

```bash
godot --path . --resolution 1920x1080 --scene res://cockpit.tscn -- --mode=run
```

| 按键 | 作用 |
| --- | --- |
| `1` `2` `3` `4` | 夹具状态：正常 / 右臂 62% / 右臂 0% 且 4 号遥控单元丢失 / 恢复 |
| `Z` `X` `C` | 左 / 中 / 右 MFD 翻页（三块屏各自独立） |
| `G` | 故障聚焦：钉住当前最严重故障；再按一次释放 |
| `Esc` | 释放光标，或释放故障钉 |
| 按住 `F` | 释放鼠标光标，可直接点 MFD 软键与环幕上的故障环 |
| 鼠标 | 视角转动 |
| `P` | 显隐人体与手部代理 |

## 说明

- 全部界面图形由 `CanvasItem` 程序化绘制（`draw_polyline` / `draw_colored_polygon` / `draw_string`），没有位图贴图，没有任何生成式像素素材。
- 环幕上的外部画面是标注为 PROXY 的代理场景（星空、机体方块、夹具目标），不是成品美术。
- 所有读数都是夹具数据（FIXTURE），不是真实飞行、损伤或武器模型。
