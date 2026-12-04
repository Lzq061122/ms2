# Blender 母版与机械表现

[inspection.blend 母版](../shared/inspection.blend) · [建模、分件与许可说明](../shared/README.md) · [相机、可见物体和分件输出脚本](../shared/render_plates.py)

| 审查视图 | 可打开的原图 | 观察重点 |
|---|---|---|
| 正视、侧视、背视 | [正视](../shared/art/front.png) · [侧视](../shared/art/side.png) · [背视](../shared/art/back.png) | 三视图均为原有的 720 × 840 正交渲染。正视带轻微观察角，机体自身的右手位于图左。 |
| 卸去外装甲 | [结构图](../shared/art/frame.png) | 与正面同机位，可对照肩、前臂、膝部露出的轴、支撑件和剩余几何。这是 FT-01 原创试验结构。 |
| 线框 | [母版实际网格线框，720 × 840](images/master-wireframe.png) | 原实验没有单存这张检查图。审查整理时直接打开冻结 .blend，用已有相机和 Blender 线框视口截取可见网格，随后退出。细密黑线也包含后方面和相互遮挡的部件。[拍摄脚本](capture-wireframe.py) |
| 分色分件 | [有甲部件图](../shared/art/front_id.png) · [卸甲部件图](../shared/art/frame_id.png) · [颜色对应名称](../shared/art/regions.json) | 这是点选所用的实际分件渲染。14 个可见区域包括躯体区域及六枚可分别点选的背部单元。 |
| 独立机械件 | [右臂总成](../shared/art/arm.png) · [步枪](../shared/art/rifle.png) · [发射器](../shared/art/launcher.png) · [盾](../shared/art/shield.png) · [背部单元外形](../shared/art/fin.png) | 保留原文件的透明区域、裁切和尺寸。六枚单元在机背各有位置与编号，独立装备图标复用同一外形。 |

## 机械造型如何变化

三张均取自上一轮制作时实际留存的预览，时间为原会话保存预览的本地时间。沿肩甲外沿、膝部和背包比较，而后再回到三套仪表观察共享模型对整屏的影响。

| 02:51 · 首版 | 02:54 · 甲片、关节和脚部细节 | 02:56 · 加入不对称背架 |
|---|---|---|
| ![最初的轮廓](images/archived-model-1.jpg) | ![肩膝的造型改动](images/archived-model-2.jpg) | ![六枚背部单元](images/archived-model-3.jpg) |

[原实验机械改稿对照](../evidence/asset-iterations.jpg) · [可编辑局部换色实测](../evidence/master-edit.jpg) · [改色检查记录](../evidence/master-edit.json)。后者验证能否只改右肩材质，与上述造型迭代分开理解。

线框截图拍摄前后，母版 SHA-256 均为 `05c743ba965d6d95089ab9253a5627ad91966582706e21def385615d9cf0d9cd`，与该文件在冻结提交中的 Git LFS 内容指纹一致。审查包中新制的联系表只对存档图做等比例缩放、拼排和题注。
