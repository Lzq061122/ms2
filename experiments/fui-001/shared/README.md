# 共用图件与模拟工况

母版为 inspection.blend。用 Blender 打开可按部位集合逐件编辑，隐藏蒙皮后可看到试验模型实际建有的关节、撑杆与横轴。build_plates.py 调用本仓 tools/build_mech.py 的建模函数，在合并刚体之前保留各零件。三个候选使用同一组正交相机、材质、字体及 PNG。图件 front、frame、front_id、frame_id 以相同的 720×840 像素坐标输出。正面带小角度便于区别前后遮挡；08 肩标在画面左侧，对应机体自身右侧。front_id 和 frame_id 的颜色与 regions.json 对应，分别代表外装与去甲后的实际可见表面。arm 独立放大右侧总成。rifle 为试验机已有虚构道具。shield、launcher、fin 为给本实验制作的无比例外观符号；六个远端单元各自绑定 fin1—fin6，共用可替换的外形，在母版背部以六个可独立选择的集合装配。无真实武器控制或性能参数。

模型及补充外形源来自本地项目原创建模函数和本实验脚本，使用依据见仓库 assets/manifests/models.md。未取得足以公开分发 ν 高达衍生母资产的授权，ν 高达还原度未验收。画集及官方截图均不随成果分发。结构视图仅呈现试验件已有结构，不对应官方内部设计。

字体 Barlow Regular 与 Barlow Condensed SemiBold 由 Jeremy Tribby 等按 SIL Open Font License 1.1 发布。原版字体及两份许可保留在 fonts/。来源为 [Google Fonts Barlow](https://github.com/google/fonts/tree/main/ofl/barlow) 和 [Barlow Condensed](https://github.com/google/fonts/tree/main/ofl/barlowcondensed)。

fixture.json 为完整四个时刻的模拟快照，以机体自身为左右。energy 与 propellant 是百分比，temp 为摄氏温度，部位 value 为模拟可用输出百分比，effect 是受影响的功能说明。B 的右臂为 62%；C 的右臂及独立的第 4 个单元离线；D 与 A 的数值相同，表示在台架上复位。schema.json 为 JSON Schema 2020-12。三个候选均从这份数据读取各部件的故障及其影响。


## 直接改 Blender 母版再出图

用 Blender 打开 inspection.blend，选中集合中的某个零件，改几何或材质并另存。新零件的自定义属性 region 定义所属部件，structural 决定它是否保留在去甲页。多个物体共用一种材质时，只给目标物体复制一份材质再改色，即可局部换色。下例从修改后的文件导出全部材质图、结构图和命中图。输出位置是此脚本旁的 art/。使用实验副本时可以保留交付版图件。

```powershell
& $blender -b 'E:/your-edit/inspection.blend' --python-exit-code 1 --python shared/render_plates.py
python shared/finish_plates.py
```

实测在独立副本中给右肩的 Canted top plate 复制材质并改橙色，从保存过的母版重新加载出图。整机有 3609 个像素的颜色变化大于 8/255，结构图按此阈值无变化，两张正面命中图逐像素相同。装甲边缘有 8 个明显变化像素超出硬边色图，这 8 个像素距硬边色图轮廓均为 1 像素，符合展示图抗锯齿的边缘过渡。打开、修改、保存、重载和整组渲染约 2.24 秒。[修改前后](../evidence/master-edit.jpg) · [像素对照](../evidence/master-edit.json)
