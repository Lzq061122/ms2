# RX-93 机械绑定检查记录

[可编辑工程](../../assets/source/rx93-rig/RX-93.blend) · [模型作者说明](../../assets/source/rx93-rig/作者说明.txt) · [生成脚本](../../tools/rx93_mechanical_rig.py) · [验证脚本](../../tests/verify_rx93_mechanical_rig.py)

在 Blender 5.3.1 里重新打开交付文件，关闭外部脚本自动执行后完成以下检查。打开工程可直接编辑，操作方法见[操作说明](../../assets/source/rx93-rig/README.md)。

[六姿总览](../../assets/source/rx93-rig/preview/six-poses.png) · [实际编辑窗口](../../assets/source/rx93-rig/preview/controls.png) · [逐项读数](RESULTS.json)

| 帧 | 画面 | 核对结果 |
| --- | --- | --- |
| 1 | [自然站立](../../assets/source/rx93-rig/preview/pose-01.png) | 两脚着地，右手随装备，肩甲、盾牌和六枚浮游炮已分开 |
| 2 | [下蹲](../../assets/source/rx93-rig/preview/pose-02.png) | 两膝各弯约 78°，双脚着地，前裙甲、侧裙甲和小腿后盖联动 |
| 3 | [举枪](../../assets/source/rx93-rig/preview/pose-03.png) | 右臂跟随手部目标，右手各指节和手持件之间未测到穿面 |
| 4 | [左腿抬起](../../assets/source/rx93-rig/preview/pose-04.png) | 左膝约 99°，右脚着地，左脚底离地约 2.84 个模型单位 |
| 5 | [躯干转动](../../assets/source/rx93-rig/preview/pose-05.png) | 胸部相对骨盆转过 30° 以上，双脚落地 |
| 6 | [宇宙飞行](../../assets/source/rx93-rig/preview/pose-06.png) | 全身前倾、两腿分别弯曲，喷口偏转，外侧一枚浮游炮移出并折翼 |

[右手内侧](../../assets/source/rx93-rig/preview/hand-inside.png) · [右手外侧](../../assets/source/rx93-rig/preview/hand-outside.png) · [背包与推进器](../../assets/source/rx93-rig/preview/backpack.png) · [下蹲膝部](../../assets/source/rx93-rig/preview/knee.png)

## 源文件与修正

使用原项目 flight002a/source/imported.blend，和 asset001/rx93-santen-source/imported.blend 的文件内容一致。原件保持不变。源网格有 47,041 个顶点和 33,004 个三角面。重开后比对了顶点、面顶点次序、表面法线、贴图坐标、面材质编号、27 个材质槽的基础色与有效连接、17 张内嵌贴图的原始文件内容和 27 组形态数据。

两手拇指原有 36 个面跨越不同关节。按相接的刚性零件重新分配后，全部三角面各自由单一骨骼驱动。六帧逐一检查网格的 71,731 条边，最大的长度变化约 0.0000043 个模型单位。作者的腿盖原来靠顶点移动开合，本工程由原始开合数据拟合转轴。空纹理输入、中性的材质修正及装甲活动边界见[操作说明](../../assets/source/rx93-rig/README.md)。

## 操控与接触检查

分别移动四个末端目标，改变肘膝弯曲方向，尝试超出可达距离，切换到逐节转动并测试限位。逐个测试 28 个指节、两个脚掌、4 个背包喷口、6 枚浮游炮和 12 片折翼，另测整机平移和保持双脚落地时下移骨盆。数值汇总里的角度使用度，位置和长度使用 Blender 原模型单位。“procedural” 内肩甲、裙甲和后盖记录转角，其余为网格顶点的最大位移。

初次配装发现了手指与道具、盾牌与肩甲、盾牌与浮游炮、浮游炮之间的穿面。调整挂点、指节和间距后，六个定格中这些部位的三角面相交数都为零。左手拇指与其余手指、抬腿时裙甲与大腿的交叠也已修正。右手手指贴近握把，最近顶点距离约为 0.002 至 0.008 个模型单位。未模拟手指压力或真实接触力。

原有腰部甲片、关节套接和收纳卡座仍有局部相交。源件收起的喷射特效在部分近景可见很小的青色亮点，保留了原始特效几何和贴图。姿态测试没有检查所有关节角度的连续组合。


## 复查与重建

打开已绑定的工程即可检查六个定格。完整的源件对照测试需要本机另有さんてん 1.041s 全装备版导入工程和对应的原始资料。源件的文件校验值见 [RESULTS.json](RESULTS.json) 的 `source_sha256`，交付文件对应 `file_sha256`。原始导入工程及原始素材包未包含在本次提交中。

若已有匹配的源件，在仓库根目录用 PowerShell 运行下面的命令。将工作目录下的 `.local/flight002a/source` 改为实际的源件目录。生成器会在该目录及子目录中读取名称含“武器”和“BR”的两份 VPD 姿态文件以及 `read me v2.txt`。两个脚本都使用 Blender 自带的 Python。

```powershell
$blender = 'blender.exe'
$source = '.local/flight002a/source/imported.blend'
$check = '.local/rx93-rig-check'
New-Item -ItemType Directory -Force -Path $check | Out-Null
$rig = "$check/RX-93.blend"
Copy-Item -LiteralPath 'assets/source/rx93-rig/RX-93.blend' -Destination $rig
& $blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P tests/verify_rx93_mechanical_rig.py -- $source $rig
if ($LASTEXITCODE -ne 0) { throw 'Rig verification failed' }

$rebuild = '.local/rx93-rig-rebuild'
& $blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P tools/rx93_mechanical_rig.py -- $source $rebuild
if ($LASTEXITCODE -ne 0) { throw 'Rig generation failed' }
& $blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P tests/verify_rx93_mechanical_rig.py -- $source "$rebuild/RX-93.blend"
if ($LASTEXITCODE -ne 0) { throw 'Rebuilt rig verification failed' }
& $blender -b --factory-startup --disable-autoexec "$rebuild/RX-93.blend" -o '//preview/pose-##' -f 1,2,3,4,5,6
```
