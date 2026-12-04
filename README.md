# Regz V2 技术样板

这是正式派单 V2-DEV-001 的本地样板工作区。三个入口共用一套 Godot 工程。B 使用原创临时测试机，ν 高达是后续正式样板机。

双击 [Run-Regz-V2.cmd](Run-Regz-V2.cmd)，或在 Godot 4.7.2 导入 [game/project.godot](game/project.godot) 并按 F5 运行项目。默认进入 A。

| 键位 | 操作 |
|---|---|
| 1 / 2 / 3 | A 座舱、B 飞行靶场、C 声音样板 |
| W A S D、Space / Ctrl、Q / E | 平移、升降、转向 |
| Shift / C | 制动、切换自动反推与自由滑行 |
| R | 驾驶员自动伸手按键并返回握杆 |
| 长按 F + 单击 | 座舱手动操作中央仪表下方的页面切换区 |
| V / I | A 的接触视角 / 脚踏视角。V 在 B 切换外部机位，在 C 切换舱内外 |
| 鼠标移动 / 右键 / 左键 | 机外偏转瞄准 / 举枪 / 发射，长按左键可连续发射 |
| H / Esc | 控制说明 / 退出 |

可复现运行、环境与素材加工见 [制作规范](communication%20docs/design/PIPELINE.md)。对照 [需求索引](communication%20docs/design/REQUIREMENTS.md) 和 [开发报告](communication%20docs/reports/REPORT.md) 查看任务边界与实机证据。

[交付文档、实机录像与修改对照](communication%20docs/README.md)。
