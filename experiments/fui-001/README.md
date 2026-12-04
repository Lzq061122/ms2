# FT-01 · 中央机体状态屏实验

双击 **[Start.cmd](Start.cmd)** 运行 Godot 版。本地已有导出程序时优先打开该程序；修改源码后用 routes/D/Open.cmd 启动当前代码。可用鼠标操作。启动自检可跳过；点底部 **B** 看右臂输出降到 **62%**，点 **C** 看右臂与 **04** 号单元同时离线，点 **D** 恢复。点机体、装备或索引查看单件，切换装甲和结构，点击上方 STATUS / TACTICAL 来回换页。D 版按 **F3** 可切到三维测试台并在倾斜屏幕上直接点击。

| 可运行作品 | 从新检出运行 | 本机现成品与实录 |
|---|---|---|
| D · Godot 原生仪表 | [routes/D/Open.cmd](routes/D/Open.cmd)，或打开项目的 Console.tscn。脚本会准备只含必要资源的独立项目。 | 本地 [FlightTest01.exe](.local/Windows/FlightTest01.exe) 已含资源，免装引擎；[连续实录](evidence/D/final/interaction.mp4) |
| Web · 浏览器仪表 | [routes/Web/Run.cmd](routes/Web/Run.cmd)，需 Python 和桌面浏览器。运行 `python routes/Web/pack.py` 可生成可双击的离线文件。 | 本地 [FT-01.html](routes/Web/.local/FT-01.html)；[连续实录](evidence/Web/interaction.mp4) |
| A · Rive 原生状态屏 | [routes/A/Console.cmd](routes/A/Console.cmd)，需 Rive CLI 1.12.0、Python 与 Pillow；本地预览可直接操作。 | 使用整机检修页、17 项选择、故障、自检和简化战术页；[可编辑工程](routes/A/console/)；[连续引擎回放](evidence/A/console/final/engine-replay.mp4) · [真实窗口操作（采集偏亮）](evidence/A/console/final/interaction.mp4)。 |
| A · Rive 右臂检修试片 | [routes/A/Run.cmd](routes/A/Run.cmd)，Python + Pillow、Rive CLI 1.12.0。首次需要安装官方 CLI。 | 本机直接打开此 cmd，自己点选工况、右臂及整机视图；[引擎指针回放](evidence/A/station-replay.mp4) |

B 和 C 的实际入口检查、阻断与复测方式在 [Penpot](routes/B/README.md) 和 [Cavalry](routes/C/README.md)。两组没有状态屏作品。

## 重建与阅读

以下命令从本文件所在目录运行。普通试玩直接使用仓库内图件，不需要 Blender。Windows 原生开发环境为 Godot 4.7.2 与同版 Windows x64 导出模板。可用 `REGZ_V2_GODOT` 指向 Godot 可执行文件。以下示例使用本机 Steam 安装位置。

```powershell
& 'E:/SteamLibrary/steamapps/common/Blender/blender.exe' --background --python-exit-code 1 --python shared/build_plates.py
python shared/finish_plates.py
python shared/check.py
powershell -ExecutionPolicy Bypass -File routes/D/run.ps1 -Export -Verify -Destination "$env:TEMP/ft01-verify"
python routes/Web/pack.py
python shared/compare.py
```

从完整 ms2 检出执行素材重建，脚本复用仓库根目录 tools/build_mech.py。Blender 5.3.0、Python 3.14、Pillow 12.3 与 NumPy 2.5.2 在本机验证。只做运行时不需要 NumPy。采用 Git LFS 的母版文件需在检出后取回；脚本也可重新生成。FFmpeg 用于录像编码。独立导出和签名商业工具留本机，Git 中保留可公开的源码、图件、许可和实测证据。

[参考分析](reference-analysis.md) · [工况、可编辑模型与许可](shared/README.md) · [并排终稿](evidence/comparison/side-by-side.jpg) · [机械图件改稿](evidence/asset-iterations.jpg) · [独立盲评记录](evidence/blind-review.md) · [评估报告](REPORT.md) · [制作方法](WORKFLOW.md)

