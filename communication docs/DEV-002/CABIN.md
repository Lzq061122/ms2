# FT-01 线性驾驶席与压力服

在训练场内正视可见三块仪表、仪表承载壳和两手握球。绕看可见座椅后方保护框、侧舱边、脚舱与两个踏板。独立镜位使用同一份导入网格，屏幕熄灭以便查看装配。在整合训练入口，航电提供真正的显示和点击，主相机提供光照、外景和 HUD。[驾驶眼点](../../assets/dev002/cabin/evidence/eye.png) · [侧视](../../assets/dev002/cabin/evidence/side.png) · [俯视](../../assets/dev002/cabin/evidence/top.png) · [正视](../../assets/dev002/cabin/evidence/front.png)

## 结构依据、原创资产与实验尺寸

本机打开《GUNDAM DISPLAY DESIGN ARTWORKS》image_122.jpg 和 image_124.jpg。印刷 120 页左上 ν 线稿可见前伸踏板、座垫与靠背、头侧护翼、两侧活动臂，以及让膝部伸入的屏幕后方空间。印刷 122 页描绘 Ξ，其页面底部展示主屏与两块侧屏的空间关系。这两页未给出可直接采用的臂长、屏距或各控制轴映射。原图保留在 `E:/BaiduDownload/佐山善則 GUNDAM DISPLAY DESIGN ARTWORKS/`。另核对作品年代和两份负责人修正记录；未取得可精确测量的 1988 年 ν 座舱电影帧与正版三维母资产。[Sunrise 作品资料](https://www.sunrise-inc.co.jp/work/detail.php?cid=57) · [CI-022 原始操作反馈](https://github.com/Lzq061122/MS/blob/618acea629832285855721cd4f390fe2528ec9d6/docs/design-v2/01_CREATIVE_INTENT/CI-022-PROTOTYPE-COCKPIT-FEEDBACK.md) · [CI-023 美术与审查要求](https://github.com/Lzq061122/MS/blob/ad1c86395f831a8621cea9f35ed0f67169926190/docs/design-v2/01_CREATIVE_INTENT/CI-023-ART-DIRECTION-CAPABILITY.md)

座椅、服装、头盔、骨骼、杆座、脚踏与舱框均为本项目原创。三维源及其导出没有使用画集贴图、外部模型、动作库或扩散生成像素。线性座椅原理用于 FT-01 工程代理；具体布置仍待正式机体与玩家试玩确认。[Blender 母版](../../assets/dev002/cabin/linear_seat.blend) · [制作脚本](../../tools/dev002_cabin_build.py) · [Godot 导出网格](../../game/integration/cabin/linear_seat.glb)

局部坐标以米计，右为 +X，上为 +Y，前为 −Z。中立眼点为 (0, 1.450, 0.260)，在驾驶员头盔内。中屏中心为 (0, 1.095, −0.445)，面宽 × 高为 398 × 236 毫米。侧屏中心为 (±0.366, 1.045, −0.370)，322 × 205 毫米，两侧分别向内 22°。中屏面上仰 13°，侧屏上仰 15°。中立眼点距中央屏中心 0.789 米，距侧屏中心 0.834 米。三屏后方为三段折边仪表壳，下部连向前脚舱和线性座椅小车，上部留给环绕外景。

默认眼点下俯 18°。62° 垂直视场下，不带偏转的机体前轴按透视关系投影在画面高度约 23%，中立双手在下沿。检查照片以 1280 × 720 抓取。双手和屏框保留可见层 2，头盔单用可见层 4。舱内灯同时要能被相机看见并照到这两层。独立检查光与训练场光不同，两者应分别评价。

## 控制件、骨骼和接触

压力服有 45 根骨骼，蒙皮是一层能受多根骨骼共同牵动的网格。实测导入后有 612 个渲染顶点带有两根以上有效骨骼权重，主要分布在胸腹、手指、肘和膝附近。蒙皮连续通过弯折区域；头盔和器材保持刚性。神态、面部和高质量布料挤压尚未制作。肘、膝朝人体可弯折的方向求解，肩和胯做起点，腕和踝追随设备。[人体与设备脚本](../../game/integration/cabin/cabin.gd)

| 输入或物理状态 | 可见反馈 | 独立检查 |
|---|---|---|
| 平移 X/Y/Z | 左球杆偏摆、升降和前后位移，手跟随球面；右杆保持原位。 | 混合平移时左球中心移约 62 毫米，右球位移为零。 |
| 俯仰、偏航、滚转 | 右球杆独立运动，滚转另以两踏板差动示意。 | 右侧样本左球静止。正滚转只压右脚，负滚转只压左脚，零输入收回。 |
| 手动制动 | 两脚共同下压，踏板绕后支点倾斜。 | 两支点同向位移约 16 毫米。靴底选定网格顶点在防滑凸筋顶面以下约 1.50 毫米，表现为软底压合。 |
| 自动反推、解耦滑行 | 身体只随实际局部加速度反向小幅受力。没有手动命令时两杆和双脚保持中立。 | 向前加速 18 米/秒² 后躯干后移 9.90 毫米；以 19 米/秒² 减速后前移 10.45 毫米。驾驶员主动触屏本身不附加躯干前倾。 |
| 触屏或按实体键 | 靠近目标的一手松开，抬腕绕出球柄，伸直食指，接触后收指并回握。另一手仍受独立控制。 | 目标接触约在 0.43 秒，停留到约 0.53 秒，0.99 秒回握。失焦/松开高级模式可取消未发生的接触。取消时从当前进度收回。 |

三块屏分别测中心及四角附近（距边缘 1%），另测中央面板实体键。15 个屏点均发出一次接触事件并回握。除程序计算的指尖，还对 GLB 实际食指末端顶点按导入骨骼权重计算变形后的位置，15 点中最大距目标 **1.93 毫米**。另在六种有实际加速度、双杆同时操作的组合样本中，各屏上角也均能发出一次接触并回握，食指网格顶点的最大偏差仍为 1.93 毫米。取消用例无事件，离舱八米的请求被拒绝。这个检查针对采样点与靴底局部，整手各指、袖套、装甲之间的连续软接触与全行程碰撞仍需实看。脚踏根据滚转和手动制动联动，未建立独立脚力轴、肌肉或承重仿真。[原始测量](../../assets/dev002/cabin/evidence/measurements.json) · [握持](../../assets/dev002/cabin/evidence/hands.png) · [触屏](../../assets/dev002/cabin/evidence/contact.png)

[脚踏中立](../../assets/dev002/cabin/evidence/pedals.png) · [只压左脚](../../assets/dev002/cabin/evidence/pedal-left.png) · [只压右脚](../../assets/dev002/cabin/evidence/pedal-right.png) · [双脚制动](../../assets/dev002/cabin/evidence/pedal-brake.png) · [归中](../../assets/dev002/cabin/evidence/pedal-return.png)

[连续 11 秒动作检查](../../assets/dev002/cabin/evidence/seat-motion.mp4) 是 Godot 实际渲染的 330 帧，由固定步长脚本依次给平移、姿态、自动减速、主动制动和左右手触屏输入。按正常时长 30 帧/秒播放，独立检查片无声音；完整实际游戏操作与音轨见本轮综合报告。静态关节位置、脚本接触误差和帧率均不能代替人对握持、发力与运动自然度的评价。

## 图像修订

1. 旧样板两杆共用平移量，触屏伴随明显全身低头。本次把左杆、右杆、自动飞控和身体受力分成独立来源；把屏面放进两手实际可达范围。首次试片回握成功，但远侧手指嵌进球面、侧拍光线过平，脚踏横杆遮住鞋底。修订指节包覆、灯的可见层和近景机位，引入真实网格位置复测。[初版手部](../../assets/dev002/cabin/evidence/hands_before.png) · [修订手部](../../assets/dev002/cabin/evidence/hands.png)
2. 第一轮整合审查指出三屏悬空、仪表下面透出星球，驾驶眼位看不见双手。增加相连的仪表壳、脚舱、两侧低舱边和后框，降低横梁，改从脚舱内测拍踏板。眼点留在原位，下调中立视线，复看双手、中屏设备板与外景空间。单独观察仍可绕看。前方空间、颜色和佩戴感以整合入口复查为准。[早稿眼位](../../assets/dev002/cabin/evidence/eye_before.png) · [修订眼位](../../assets/dev002/cabin/evidence/eye.png)

第二轮实际训练窗口复看了 1920 × 1080 的 001、006–013 帧。001 中两只手套和球顶进入下缘，三面屏下方能看到连续面板。SILT-2 锁定中心约为 (1003, 278)，在画面上方约 26% 高度，仍有上方空间。006 和 010 可认出后框与座椅边界，008 可分别认出两靴及踏板。011–013 可见一手离杆至面板，显示页随操作改变。两球下半部和腕部在默认眼位仍受屏缘及画面裁切，侧舱边末端投影像窄尖片，头盔和衣料的折面与接缝仍偏简化。这些保留为人物美术及默认构图的试玩意见。独立踏板照片还作了像素复核：与中立相比，左脚、右脚、双脚分别有画面变化；最后归中图与中立图 RGB 完全一致。

## 复现与接口

仓库根目录，PowerShell。Blender 5.3、Godot 4.7.2；探针使用 OpenGL 兼容渲染器及 RTX 5070 Ti。普通检查会重写对应照片和 measurements.json。无窗口几何检查把第二行 Godot 参数改为 `--headless --path game --script "$PWD/tools/dev002_cabin_probe.gd"`。

```powershell
. ./tools/environment.ps1
$regzTools=Get-RegzTools
& $regzTools.Blender -b --python-exit-code 1 --python tools/dev002_cabin_build.py
Start-RegzGodot $regzTools.Godot @('--headless','--path','game','--import') -Wait -Hidden
Start-RegzGodot $regzTools.Godot @('--path','game','--resolution','1280x720','--rendering-method','gl_compatibility','--script',"$PWD/tools/dev002_cabin_probe.gd") -Wait -Hidden
```

正常入口实例化 Cabin 并添加到场景后，get_eye_pose() 返回眼镜头，get_screen_pose(i) / get_screen_size(i) 依左中右顺序返回工作面，get_button_pose() / get_button_size() 返回中央屏下实体键。drive_pose(translation, rotation_command, local_acceleration, brake, delta) 每帧更新身体与设备。touch(舱内点) 接受可达且空闲的手势，接触时发一次无参数 contacted；cancel_touch() 取消待执行动作。inspection_pose() 提供 side/hands/pedals/front/top/eye 镜位；diagnostics() 提供双杆、双踏板、身体位移和接触状态。清零控制恢复后可独立复验。[完整检查入口](../../tools/dev002_cabin_probe.gd)
