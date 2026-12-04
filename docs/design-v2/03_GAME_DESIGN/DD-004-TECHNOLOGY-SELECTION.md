# DD-004 · 技术栈选型预研（尚未批准）
负责人要求先确定游戏引擎、技术栈和建模工具，再进入机体资产详细设计。没有确认更换Godot。

## 初步结论
Godot 4.7系列能够支持首阶段驾驶与打靶，Jolt、IK、GLTF资产管线及大世界坐标可用。V1视觉体验不足不能归因于引擎本身。考虑V2写实座舱、人物和机械动画、可破坏装甲、电影化演出、未来全环境，优先验证UE5 + Blender，而非立即迁移。Unity 6也是可行备选，但本项目没有足够理由优先引入第三套引擎。比较为定性判断，未实测。
- UE5候选：C++负责飞控/组件/武器及可测试逻辑；Blueprint/Animation Blueprint、Control Rig、IK Rig用于展示与动作；Chaos用于刚体与局部破坏，Niagara用于特效，Sequencer用于演出，UMG/Widget Component用于座舱交互；Lumen/Nanite按实际性能及资产适用性启用。工程功能损伤仍需自研。Python仅用于编辑器自动化，不作为运行时语言。
- Blender为建模、拆甲、UV、骨骼与动画母资产；Python脚本负责导入、检查、批量处理；FBX作为UE骨骼动画候选交换格式，glTF/GLB作为Godot交换格式；可选Substance 3D Painter用于PBR贴图，免费起步使用Blender及Krita。Houdini、Maya等不列入首阶段必备。
- UE二进制uasset/umap、编辑器依赖、编译及着色器开销会降低Agent自动迭代效率；Git LFS和文件锁、可重复执行的Python导入脚本、文本化配置及C++代码、打包实机录像验证是候选缓解手段。未经授权的高达或第三方模型不得上传公共仓库或分发；引擎许可与IP许可分开。
- 先用同一具合法可用的机械样板资产（分甲、骨骼、相同基础动画、PBR贴图）、同等场景和相同目标PC在Godot Forward+与UE5做小型A/B验证；对比高质量持枪/飞行动作、座舱灯光及屏幕、局部破坏及真实功能故障、编译导入/自动迭代、打包帧时间与显存。记录硬件、渲染设置、实录及实际制作投入，优先玩家体验与可维护性；不以空场景跑分、功能勾选或单帧截图代替。无需敌AI，不需要完整母舰，先不迁移V1。具体目标硬件、版本、测试资产、资源预算未确认。

## 参考官方资料
- Godot 4.6 Jolt及IK更新：https://godotengine.org/article/godot-4-6-all-about-your-flow/
- Godot大世界：https://docs.godotengine.org/en/stable/tutorials/physics/large_world_coordinates.html
- Godot资产格式：https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html
- UE5 Control Rig：https://dev.epicgames.com/documentation/en-us/unreal-engine/rigging-with-control-rig-in-unreal-engine
- UE5 Chaos：https://dev.epicgames.com/documentation/en-us/unreal-engine/destruction-overview
- UE5 Lumen：https://dev.epicgames.com/documentation/en-us/unreal-engine/lumen-global-illumination-and-reflections-in-unreal-engine
- UE5编辑器Python：https://dev.epicgames.com/documentation/en-us/unreal-engine/scripting-the-unreal-editor-using-python
- UE5二进制资产：https://dev.epicgames.com/documentation/en-us/unreal-engine/using-perforce-as-source-control-for-unreal-engine
- Blender Studio Godot资产流程：https://studio.blender.org/blog/our-workflow-with-blender-and-godot/
当前仅记录选型建议；没有运行引擎基准，没有新建游戏工程、修改V1或发开发派单。

## 补充评估：降低渲染画质目标时的Godot优先方案（待确认）
负责人询问如果降低画质要求能否不用UE；这是条件性讨论，尚未确认降低哪一档画质或正式选定引擎。
- 若放弃照片级渲染，优先建议Godot 4.x稳定版 + Blender + GDScript + Python资产脚本，Forward+作为首选桌面渲染候选，Jolt作为物理候选，glTF/GLB作为交换格式。精确版本、目标硬件和性能预算在样板验证后锁定。仅对测出的性能瓶颈考虑GDExtension/C++，不默认引入第二运行时语言。
- 渲染预算可降低：高成本动态全局光照、实时反射、纹理分辨率、体积效果及碎片数量；模型比例、动作质量、驾驶交互、速度反馈、组件实际功能及可见局部破坏不因此降低。写实美术风格与照片级渲染质量区分。
- 采用Blender制作独立装甲、机械骨架、预切碎片与关键动作；Godot AnimationTree/SkeletonModifier3D结合关节约束和IK做实时姿态及瞄准；组件损伤控制脱落刚体、内部暴露及功能失效，不追求任意位置实时网格切割。座舱屏幕按实际性能选择SubViewport或其他显示实现；地图分区及母舰动画转场可避免完整开放宇宙的技术负担，未来跨环境范围不变。
- UE的动画制作及破坏工具优势仍存在。Godot先做一个机械臂/持枪动作、局部破坏、飞行及座舱的小样，实机录像及主观评审通过后再扩大；若出现可复现且无法在合理成本解决的引擎限制，再考虑UE对照验证。不要把旧版视觉质量问题等同引擎缺陷，也不宣称已经证明Godot可满足完整长期目标。
- 参考官方文档：https://docs.godotengine.org/en/stable/classes/class_skeletonmodifier3d.html 、https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html 、https://docs.godotengine.org/en/stable/tutorials/physics/large_world_coordinates.html 、https://docs.godotengine.org/en/stable/tutorials/physics/troubleshooting_physics_issues.html 。
当前仅更新备选方案，没有启动制作、迁移、删除或修改V1。