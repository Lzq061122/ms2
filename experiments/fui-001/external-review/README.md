# FT-01 中央状态屏 · 外部视觉审查包

本包供视觉评审比较三个可运行作品。冻结作品来自 `e067731afa`。中央状态屏的设计尺寸为 **1280 × 1024**。以下单图链接均打开完整原尺寸画面；并排图和改稿联系表是阅读索引。下载归档解压后，从 `external-review/README.md` 开始即可离线审查。

## 同工况比较

左起为 Godot、Web、Rive。三套均选中右臂。A 为全系统正常，B 为右臂输出受限到 62%，C 为右臂停摆且背部 04 号单元单独失联。先看三屏里故障首先出现在哪里，再对照机体定位、局部放大、百分数和第二处告警。

[正常 A 并排](images/comparison-A.jpg) · [受限 B 并排](images/comparison-B.jpg) · [失效 C 并排](images/comparison-C.jpg) · [480 / 720 像素倾斜屏幕原测试图](../evidence/comparison/)

![双故障并排，依次为 Godot、Web、Rive](images/comparison-C.jpg)

## 正常、故障、结构和部件诊断原图

| 画面 | Godot | Web | Rive |
|---|---|---|---|
| 正常 A · 右臂 100% | [完整原图](../evidence/D/final/ready.png) | [完整原图](../evidence/Web/normal.png) | [完整原图](../evidence/A/console/final/A.png) |
| 受限 B · 右臂 62% | [完整原图](../evidence/D/final/arm.png) | [完整原图](../evidence/Web/limited.png) | [完整原图](../evidence/A/console/final/B.png) |
| 失效 C · 右臂 0% 与 04 单元失联 | [完整原图](../evidence/D/final/C-airframe.png) | [完整原图](../evidence/Web/failure.png) | [完整原图](../evidence/A/console/final/C.png) |
| 卸甲结构层 | [B 工况](../evidence/D/final/frame.png) | [C 工况](../evidence/Web/structure.png) | [B 工况](../evidence/A/console/final/structure.png) |
| 选中部件、查看局部诊断 | [04 单元失联](../evidence/D/final/C-fin04.png) | [右臂停摆与历史曲线](../evidence/Web/diagnosis.png) | [04 单元失联](../evidence/A/console/final/fin04.png) |
| 恢复 D | [完整原图](../evidence/D/final/D.png) | [完整原图](../evidence/Web/restored.png) | [完整原图](../evidence/A/console/final/D.png) |

## 连续操作视频

| 作品 | 原文件 | 采集条件及看点 |
|---|---|---|
| Godot | [连续操作 MP4](../evidence/D/final/interaction.mp4) | 21.83 秒，655 帧。Windows 导出程序通过 Godot 的固定时间步录像连续输出 30 帧/秒。可对照[在倾斜三维屏上选中零件](../evidence/D/final/mapped.png)。 |
| Web | [连续操作 MP4](../evidence/Web/interaction.mp4) | 27.64 秒，691 帧。隔离的浏览器以 25 帧/秒录下操作、自检、选取、切层与恢复。 |
| Rive | [核色后的引擎回放 MP4](../evidence/A/console/final/engine-replay.mp4) · [实际窗口操作 MP4](../evidence/A/console/final/interaction.mp4) | 美术和动效看前者，18 秒，540 帧。同一官方渲染实例连续接收十次指针事件。后者记录 15 次窗口输入，21.30 秒；灰绿底在桌面采集链路中明显偏亮，每秒 20 帧的编码中含保时重复帧。[两种录像的取色核对](../evidence/A/console/final/color-check.json) |

## 初稿、改稿与审查记录

- [三套作品逐轮原图、构图草案、改稿理由及源差异](iterations.md)。文中分别指出哪些美术问题由制作者发现、哪些来自盲评；程序修复另表。
- [盲评逐字往来，包括原提示、评分回报及三次终评](assessor-verbatim.md) · [实际送评图、校准、打开时间与文件指纹](blind-index.md) · [评分尺度及对照结论](../evidence/blind-review.md)。
- [Blender 母版六类视图与历史造型](model.md) · [各工具具体操作、来源与耗时](operations.md)。
- 实验原文：[REPORT.md](../REPORT.md) · [WORKFLOW.md](../WORKFLOW.md) · [reference-analysis.md](../reference-analysis.md)。

盲评由一名独立评审 Agent 完成。该评审对三套整机的最终画面均给出 4/5；报告中 3.8、3.6、3.5 是按六项指标加权的综合分。专业原图仅在原实验本地用于校准。可公开的匿名候选图保留了当时送评的版本。冻结机体为项目原创 FT-01，RX-93 ν 高达还原度未验收。

[离线证据包 ZIP（在线下载）](https://raw.githubusercontent.com/Lzq061122/ms2/refs/heads/codex/art-fui-001/experiments/fui-001/external-review/V2-ART-001-review.zip) · [包内文件校验清单](SHA256SUMS.txt)
