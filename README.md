# Regz V2 · FT-01 宇宙训练场

下载 [Windows x64 游戏包](deliverables/FT01-Windows-x64.zip)，完整解压后双击 `Regz-FT01.exe`。检出本分支后也可双击 [Run-Regz-V2.cmd](Run-Regz-V2.cmd)。启动即坐在 FT-01 驾驶席内。头顶单镜头把靶场、真实机械手和训练枪投到驾驶席外景上。圆形固定靶 SILT-2 略偏航道右侧，方形移动靶 KITE-7 在其旁。按 **H** 查看中文操作卡。

| 想做什么 | 操作 |
|---|---|
| 先试飞 | W/S 前后，A/D 左右，空格/Ctrl 升降。Tab 切换松杆自动减速或保持滑行，Shift 主动制动 |
| 改变飞行方向 | 默认移动鼠标带动头部与机身转向，W 沿指定航向推进。两种鼠标模式都可用左右方向键偏航、PgUp/PgDn 俯仰、Q/E 滚转 |
| 四处看、瞄准、开火 | 单击 G 切换独立枪口：鼠标移动机械臂和枪，再按 G 恢复随视转向。按住右键可单独环顾，I/J/K/L 可微调，左键单发。M 切换区域辅助与精确模式 |
| 选择移动靶 | Z 选左屏，2 打开航迹页，↓ 浏览至 KITE-7，Enter 指定；把枪指向方靶，看到其锁定提示后单击 |
| 使用设备 | Z/X/C 选左中右屏，1–4 调页，↑↓ 浏览，Enter 确认，退格返回。R 自动伸手切页；按住 F 点屏或中屏下实体键 |
| 查询与恢复 | 按住 V 暂借左屏，松开归还；按住 Y 对准视线里的对象，稳定后松开指定。F8 开关这两项快捷操作 |
| 注入故障 | F5 左主喷、F6 右臂，F7 恢复这两处；F9 单独断开或接回移动靶数据。F3 切内外视角，F4 检视驾驶员 |
| 看头镜与机械手 | F2 依次查看顶部单镜头、右臂和驾驶席。T 收枪或举枪。P 对比随推力调整与稳定战斗姿态，F10 显示飞行矢量 |
| 确认提示、重开或退出 | B 逐条确认，V 查看状态与故障详情。Home 重开训练。H 打开操作卡后按 Q 退出 |

[飞控设计报告、实机截图与录像](communication%20docs/FLIGHT-001/REPORT.md) · [完整操作卡](communication%20docs/FLIGHT-001/READ-ME-ZH.txt) · [DEV-002 原型报告](communication%20docs/DEV-002/REPORT.md) · [本轮正式派单](https://github.com/Lzq061122/ms2/blob/4ead193a9d69f582b5b32245065d8d29e3cd600f/docs/design-v2/04_DISPATCH/V2-FLIGHT-001-FLIGHT-CONTROL-AND-HEAD-VIEW.md)

## 从源代码运行

在 Godot 4.7.2 中导入 [game/project.godot](game/project.godot) 后按 F6 运行已打开的训练场景，或按 F5 运行整个工程。Windows 也可执行 `powershell -ExecutionPolicy Bypass -File tools/play_dev002.ps1 -FromSource`。独立玩家包的导出命令见开发报告。

原座舱、机体和声音技术样板仍可分别通过 `tools/run.ps1 -Prototype A -Mode Play`（或 B、C）启动。[DEV-001 样板报告](communication%20docs/reports/REPORT.md)
