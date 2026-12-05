# 原图、制作方法与使用依据

## 直接观察的原图

负责人提供的《GUNDAM DISPLAY DESIGN ARTWORKS》位于本机 `E:/BaiduDownload/佐山善則 GUNDAM DISPLAY DESIGN ARTWORKS/`。本轮重新打开四张 1358 × 1920 的 JPG。独立校准取 124 的 (228,255)–(1100,966)、146 的 (176,753)–(1219,1451)。坐标原点在原图左上。完整图和这些裁区只在本地研究。

| 原图与区域 | 实际看见的画法 | 在本轮的取舍 |
|---|---|---|
| image_122.jpg，书页 120，左上 ν 驾驶席 | 座椅、操作器和前屏之间留有实在的空隙。前屏斜面与座椅扶手透视方向一致，少数深色接缝就交代了薄件的厚度。 | 整机与局部采用同一组关节坐标。资料没有给出 ν 中央屏精确像素宽度。 |
| image_124.jpg，书页 122，主屏和两张副屏 | 外侧对称的环不是孤立圆盘。环的某些扇区被斜边键位咬掉，主屏中空，两侧色块和向下收窄的外轮廓共同定形。 | 深色第二稿把输出刻度放在连续扇段上。评审实际看不到弧线和机体间的必要联系，最终撤掉大弧。参考图最暗的细线在小尺寸较难读。 |
| image_125.jpg，书页 123，中间自检与末帧 | 成列的斜带横越整机，停在最终自检页时视觉密度下降，外围分件仍能对回中央机体。 | 选择关节时依次显出肩部两个环节和肘部，再停留在完整图。静帧不提供原作动画的时长。 |
| image_146.jpg，书页 144，中部主屏 | 胸肩的数字嵌入装甲边缘，膝部和下挂长甲有各自轮廓；外围折框沿着腿部收拢。层次来自实际遮挡和长短形体的对照。 | 先做分件和遮挡，再把引线落到可见部件。密集叠字会遮住轴端，数字移到轮廓外。此页是阿利泽乌斯，不是 ν 内部设定。 |

在《Oblivion》美术指导 GMUNK 的制作资料中，Light Table 的手法是把角色需要检查的地图、装置和环境分到有实际用途的显示面。看原尺寸静帧，红色斜纹服从地图边界，底下的地貌仍看得见；左右两条窄栏使用完全不同的符号。Bubbleship 镜头中，曲面玻璃的边框确定大弧走向，浅线保留了中央地面和远方岩体，在亮天空上则易丢。借用这一先后关系，把故障色留给发生故障的对象，实体金属靠工作室灯光和部件色处理。[设计团队与方法](https://gmunk.com/Oblivion-GFX) · [Light Table 实际帧](https://freight.cargo.site/t/original/i/692c1d609429b35346f4c6d1b0fa6a56d2b1c4232907c8edc03df609c7e864f4/01_OBLVN_Light_Table_UI_02.jpg) · [Bubbleship 实际帧](https://freight.cargo.site/t/original/i/ac8a5a2473fb537731bc8049215e9713568128ab4e0e4999701f89231569cf2d/02_OBLVN_Bubbleship_UI_04.jpg)

《Star Citizen》官方着陆教程的驾驶舱图中，左屏机影、中央方位和右屏通信各自占有独立的实体屏面。红框和箭头属于教程。可借鉴固定位置和主从关系，不能把教程红框当成游戏告警。独立评审使用这张商业游戏图校准。[教程](https://support.robertsspaceindustries.com/hc/en-us/articles/360020925254-How-to-Land-Your-Ship) · [官方截图](https://support.robertsspaceindustries.com/hc/article_attachments/32719679810583)

收尾对照还打开了《Elite Dangerous》官方手册 PDF 第 6 页，印刷页 10–11。底部扫描器居中，左右各一张不同对象的舰体投影，圆弧包住相应投影。上半屏留给外景；琥珀色用于多类信息，玩家须靠位置和形状辨别。Garmin DA40/40F 参考手册 PDF 第 46 页的图 3-4 把四缸温度放在共用坐标上，左右油量则各自用表；指示对象不同，图形的比较方式随之改变。Siemens 的工业显示例把罐体与液位拆成两层。这里的油箱轮廓与液位、温标与读数、链路标记与通断状态依此分别制作。游戏和航空手册的补充检查发生在校准之后，未计入初始盲评。[Frontier 手册](https://hosting.zaonce.net/elite/website/assets/ELITE-DANGEROUS-GAME-MANUAL.pdf#page=6) · [Garmin 原图](https://static.garmin.com/pumac/G1000%3ADiamondPhase6_CockpitReferenceGuide.pdf#page=46) · [Siemens 工业显示说明](https://mybuilding.siemens.com/d025938170736/help/engineeringhelp/en-US/14117855499.html)

另一条方法来自 Territory Studio 对《火星救援》的制作说明：先让屏幕服务具体故事动作，再根据不同设施的组织和设备资料形成各自的图形语言。本次把驱动诊断和机构原理分开送审，正好检验了两者混在同一张主图时的解释风险。[制作团队案例](https://territorystudio.com/project/the-martian/)

以上商业资料只用于观察和本地校准。公开审查包保留原文链接和盲评图指纹。此次没有找到可核实来源的既有生成概念稿，未以新生成图补齐这一比较项。

## 母资产与公开范围

- JUSTGAME 和 Ryanwill679/TrashCG 两个 RX-93 条目的公开 API 标为可下载、CC Attribution。后者说明为 Blender 建模及绑定、Substance Painter 贴图。仅凭上传者的模型许可，无法核实底层机设及公开改编权，也不能确认分件符合 1988 年动画版本。FCGplace 的另一条明确标为 ka ver，API 显示不可下载。以上模型均未纳入成果。[JUSTGAME](https://sketchfab.com/3d-models/rx-93-nu-gundam-9a25bd30a2f2425d9a118ca107da4dd0) · [Ryanwill679](https://sketchfab.com/3d-models/rx-93-nu-gundam-85c329a2565043c58999afd43506c9a9) · [Ver.Ka 条目](https://sketchfab.com/3d-models/nu-gundam-rx-93-ka-ver-689d60aaa43140c7b8f240acea8a1fa7)
- 采用制造商 ROBOTIS 自行发布的 OP3 工程网格和关节位姿，固定提交 `0780e54c2064a42089b0cf970d716ae44fec9233`。根许可证与 op3_description 包声明均为 Apache 2.0。保留完整许可证；本实验改动了姿态、壳体拆分、相机、材质和绘图。实际网格展示机架、关节机壳、叉耳与开孔，不含 ν 装甲或装备。样机的外设和故障百分比为 ART-001 模拟数据。[上游固定源](https://github.com/ROBOTIS-GIT/ROBOTIS-OP3-Common/tree/0780e54c2064a42089b0cf970d716ae44fec9233/op3_description) · [许可副本](../mechanical/LICENSE-ROBOTIS.txt)
- FT-01 比较母版、图件、测试工况和 Barlow 字体来自冻结作品 `e067731afa3f86b60c211f6a65be23134fb99cc2`；前三项的使用依据见该作品的共享说明，字体随附两份 SIL OFL 文本。上一轮审查原图取固定证据提交 `13d36a03a7d74ca034dd13d36877ae271568b66e`。[冻结共享说明](https://github.com/Lzq061122/ms2/tree/e067731afa3f86b60c211f6a65be23134fb99cc2/experiments/fui-001/shared) · [外部审查入口](https://github.com/Lzq061122/ms2/tree/13d36a03a7d74ca034dd13d36877ae271568b66e/experiments/fui-001/external-review) · [字体许可证](../graphics/fonts/)
- 轴承剖面和手绘装备外形是本轮原创。前者用于机械插画，后者是虚构外观图件；与 OP3 实际零件、ν 设定的关系在图板中分别标明。没有将任何官方图、画集或第三方截图作为作品图层。
