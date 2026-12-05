# 机械图件与母版

[整机、正投影细线、开放机架与右臂分解](link-architecture.png) · [正常、受限、停摆](arm-states.png) · [轴承插画](rolling-contact.png) · [四种原创装备外形与六个独立单元](field-equipment.png)

[OP3.blend](OP3.blend) 保留制造商的 21 个外观关节网格及额外拆出的壳体。文件中关节名对应上游 xacro，`id` 对应颜色通道，`origin_pose` 保存试验姿态。整机不对称站姿用同一骨架的关节变换得到。拆壳通过真实网格的共边连通关系找独立实体，保留可见内部件。单纯删掉整个躯干会把连接关系一起删除，已保留[该版对照](../evidence/mechanical-revisions.jpg)。正投影不套三角网；外轮廓保形，暗部和实际遮挡形成内部细线。中央正视细线仍偏淡。

`master.py` 设定正面、四分之三、开壳、整臂和分解视角。横向正投影由视线方向和正交相机定义。右臂局部区分肩俯仰连件、肩侧摆连件、肘连件；零件色表示整臂模拟输出。数据不能定位到某一台电机。右臂的三件简图与进一步拆成六个可见实体的图可分别编辑。[三件](plates/exploded.svg) · [六件](plates/links-detail.svg) · [每张图的坐标与选中点](plates/registration.json)

[bearing-study.blend](bearing-study.blend) 是原创通用滚动轴承剖面。切开的座圈、滚动体、保持架、端盖与花键套分别建模。后移端盖与轴，观察被遮住的滚珠；棕色端面表示切面。该图由外壳线稿与局部金属渲染组合。原球体与滚道比例服务于插画，本轮未做力学、配合公差或运动验证。用 `bearing.py` 修改截面、实体和视角；`studio_light.py` 保留材质和布光；`finishes.py` 按零件分别放回金属层。分层 SVG 的精细度以真实渲染为上限。[纯形体通道](passes/bearing-open-form.png) · [独立灯光通道](passes/bearing-open-beauty.png) · [合成后可编辑图](rolling-contact.svg)

[冻结件装备板](equipment.png) 对照九个工况对象。另做[外形试片](props/)检验自主轮廓设计，以折面厚度、局部包边和连续受光方向画出四种独立虚构物件。六个远端单元沿各自的安装方向实例化，独立标号，04 失联时褪色、断线并加叉。该试片与终稿所用冻结件分别留存，避免更换外设影响整机对照。图层里 `data-part` 可直接选择零件面。装备不对应官方 ν 型号。

`passes/` 保留未着色的形体和每个部件的唯一颜色，两者使用同一相机；`plates/` 保留可编辑矢量路径，`frozen/` 保留上轮控制模型与图件。画集、版权不清的模型均未收入。[来源及许可](../research/sources.md)
