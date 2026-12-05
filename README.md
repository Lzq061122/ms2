# Regz V2 · FT-01 宇宙训练场

下载 [Windows x64 游戏包](deliverables/FT01-Windows-x64.zip)，完整解压后双击 `Regz-FT01.exe`。检出本分支后也可双击 [Run-Regz-V2.cmd](Run-Regz-V2.cmd)。启动即坐在 FT-01 驾驶席内，正前方是圆形固定靶 SILT-2，右侧方形移动靶是 KITE-7。按 **H** 可随时查中文操作卡。

| 想做什么 | 操作 |
|---|---|
| 先试飞 | W/S 前后，A/D 左右，空格/Ctrl 升降。Tab 切换松杆自动减速或保持滑行，Shift 主动制动 |
| 转动机体 | 左右方向键偏航，PgUp/PgDn 俯仰，Q/E 滚转 |
| 四处看、瞄准、开火 | 按住右键看四周，松开回正。平时移动鼠标或 I/J/K/L 瞄准，左键单发。M 改变同一训练枪的辅助模式 |
| 选择移动靶 | Z 选左屏，2 打开航迹页，↓ 浏览至 KITE-7，Enter 指定；把枪指向方靶，看到其锁定提示后单击 |
| 使用设备 | Z/X/C 选左中右屏，1–4 调页，↑↓ 浏览，Enter 确认，退格返回。R 自动伸手切页；按住 F 点屏或中屏下实体键 |
| 查询与恢复 | 按住 V 暂借左屏，松开归还；按住 G 对准视线里的对象，稳定后松开指定。F8 开关这两项快捷操作 |
| 注入故障 | F5 左主喷、F6 右臂，F7 恢复这两处；F9 单独断开或接回移动靶数据。F3 切内外视角，F4 检视驾驶员 |
| 重新开始或退出 | Home 重开训练。H 打开操作卡后按 Q 退出 |

[开发报告、实机截图和有声录像](communication%20docs/DEV-002/REPORT.md) · [完整操作与设计依据](communication%20docs/DEV-002/DESIGN.md) · [正式派单](docs/design-v2/04_DISPATCH/V2-DEV-002-COCKPIT-AVIONICS-INTEGRATION.md)

## 从源代码运行

在 Godot 4.7.2 中导入 [game/project.godot](game/project.godot) 后按 F6 运行已打开的训练场景，或按 F5 运行整个工程。Windows 也可执行 `powershell -ExecutionPolicy Bypass -File tools/play_dev002.ps1 -FromSource`。独立玩家包的导出命令见开发报告。

原座舱、机体和声音技术样板仍可分别通过 `tools/run.ps1 -Prototype A -Mode Play`（或 B、C）启动。[DEV-001 样板报告](communication%20docs/reports/REPORT.md)
