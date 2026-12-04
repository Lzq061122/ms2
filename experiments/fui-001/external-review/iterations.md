# 美术改稿与技术修复

各图按时间由早到晚。每套的四格图依次为初稿、第一轮、第二轮、交付稿，保留整张画面的四边。看字形、线宽和分件材质时请点原尺寸图。四格图展示已有截图，末两格变化很小时如实保留。

## Godot · 整机轮廓、仪表读数与视线顺序

[纵向整机构图](../evidence/D/sketch-axial.png) · [横向维护台草图](../evidence/D/sketch-bench.png) · [临时字体的布局预演](../evidence/D/draft/pretype-layout.png)

![Godot 四轮原图顺序对照](images/iterations-Godot.jpg)

1. **初稿到第一轮。** 在[初稿](../evidence/D/draft/arm.png)看脚底与下方切层键的距离。制作时发现足端贴边、机体像产品照片，独立评审另指出上方细线穿过字样。制作者压低图框高度、给足端留边，并调整机体颜色和选区引线。[第一轮原图](../evidence/D/round-1/arm.png) · [对应源差异](../evidence/D/round-1/instrument.gd.diff)
2. **第一轮到第二轮。** 制作者观察到条形数表和重复矩形压过机体，右侧分件图读不出肩肘关系，满色遮住机械接缝。左侧改为弧形读数，右侧给肩、肘作引线；受限部件保留亮边、降低内部着色。[第二轮原图](../evidence/D/round-2/arm.png) · [排版变更](../evidence/D/round-2/instrument.gd.diff) · [材质变更](../evidence/D/round-2/highlight.gdshader.diff)
3. **第二轮到交付。** 依据复核放大底部装备、分开故障位置与影响文字、给趋势图补上 A–D 实际取样。看底部配件是否更易辨认、右侧图表是否与当前诊断相关。机体造型也在这段时间更新，整屏差异包含两种来源。[交付原图](../evidence/D/final/arm.png) · [最终源差异](../evidence/D/final/review-fixes.diff) · [制作者原记录](../evidence/D/REVIEW.md)

## Web · 告警与材质、正常单元的视觉权重

[两种构图并排草案](../evidence/Web/layout-studies.png)

![Web 四轮原图顺序对照](images/iterations-Web.jpg)

1. **初稿到第一轮。** 制作者在整机右臂发现颗粒状着色，看到 62 与百分号分离、主体旁的空白缺少指向。盲评也指出限制状态重复、六张设备卡争夺视线。用实际部件中心定位引线，以疏斜纹和轮廓叠色，使接缝仍清楚；数与单位按实际字宽摆放。源遮罩的色值误差另作技术修复。[初稿](../evidence/Web/draft-0.png) · [第一轮](../evidence/Web/round-1.png) · [源差异](../evidence/Web/round-1.patch)
2. **第一轮到第二轮及交付。** 六个等权卡片并入同一托架，让失联件单独凸显。右栏把主告警、后果和历史读数分层，正常控制键退到较弱的边线。两张最终工况图可以检验这套做法在正常单元和双故障间是否成立。第二轮后共享机体新增不对称背架，不能把全部变化归给页面排版。[第二轮](../evidence/Web/round-2.png) · [交付 B](../evidence/Web/limited.png) · [交付 C](../evidence/Web/failure.png) · [源差异](../evidence/Web/round-2.patch) · [制作者原记录](../routes/Web/production.md)

## Rive · 部件编号、警戒色和图面引线

[整机检修架草图](../evidence/A/console/inspection-rack.png) · [维护工作台草图](../evidence/A/console/service-bench.png)

![Rive 四轮原图顺序对照](images/iterations-Rive.jpg)

1. **初稿到第一轮。** 匿名评审指出题头 01 与左栏 04 对不上、选中条呈绿、受限的 62% 仍是白色。移除歧义编号，把对应的索引、读数、状态标题统一为琥珀色，并调暗过亮底片。对照左栏、机体右肩和右侧大数字，看三个位置能否读成同一故障。[初稿](../evidence/A/console/draft.png) · [第一轮](../evidence/A/console/round-1.png) · [源差异](../evidence/A/console/round-1.diff)
2. **第一轮到第二轮及交付。** 统一机体与局部件影调，将引线接到可见零件像素；双故障画面分别标出右臂 04 和背部 F04。终审仍指出右侧放大图的手端与肘部偏暗。后续为局部件增设分离背景。[第二轮](../evidence/A/console/round-2.png) · [交付 B](../evidence/A/console/final/B.png) · [交付 C](../evidence/A/console/final/C.png) · [源差异](../evidence/A/console/round-2.diff) · [制作者原记录](../routes/A/console/README.md)
3. **早期独立试片。** 专项站先验证单个手臂和数据绑定，范围小于整机。其局部呈现单独获评 3/5。[专项站初稿](../evidence/A/station-draft-B.png) · [改后结构与诊断](../evidence/A/station-B-structure.png) · [专项站回放](../evidence/A/station-replay.mp4)

## 程序与取证缺陷

| 实际缺陷 | 证明与处置 |
|---|---|
| 卸甲后空点仍可选中外壳 | 换层时使用对应的部件识别图，以同一像素复点。这个检查证明命中正确性。[Godot 修前](../evidence/D/round-2/frame-old-mask.png) · [修后](../evidence/D/final/frame.png) · [运行记录](../evidence/D/final/observations.json) |
| Web 切层偶发一帧缺机体 | 提前解码并复用九张图件；重新录制后逐帧检查。[修前](../evidence/Web/layer-flash-before.jpg) · [修后](../evidence/Web/film-detail-review.jpg) · [核验](../evidence/Web/capture.json) |
| Rive 更换故障对象时新零件缺标色 | 在副本将故障从 04 转给 02 后，读回顶栏、两枚单元的状态及像素变化。[替换工况画面](../evidence/A/console/variation/alternate-C.png) · [验证记录](../evidence/A/console/variation/results.json) |
| Rive 桌面采集抬亮底片 | 保留原始窗口录像；与原生截图及引擎回放做同点取色。[桌面取样](../evidence/A/console/final/color-check.json) · [引擎取样](../evidence/A/console/final/engine-replay-check.json) |

上述技术修复和验证计数单独归档。审美变化应从同工况画面、改稿理由及原评语判断。
