# CI-019 · 渲染预算降低，驾驶观感与动画优先
来源：负责人本轮原话：“觉得GBO2就行，而且GBO2的画质可能都有点高了吧，其实光影都可以尽量地搞简陋一点，我现在单纯是好奇，能不能实现我前面说的驾驶舱内非常好的观感，包括复杂的驾驶员动画，还有机体动画要流畅运转，这一套戈多能做到吗”

## 已明确
- 渲染画质可参考GBO2或更低，光影可大幅简化。更新CI-005/018对写实表现的渲染预算要求；不自动改变原作机设、模型比例、驾驶舱内容及交互要求。
- 驾驶舱内优良观感、复杂驾驶员动作以及流畅机体动作仍是重点。
- 询问Godot能否满足上述要求，尚未明确正式锁定引擎。

## 外部建议（待确认）
- 优先Godot 4.x稳定版+Blender；通过实际小样验证，而非仅从引擎功能推断最终品质。原版项目不直接继承。
- Blender制作人体及机械独立骨骼、关键姿态与动作、手部握持细节；Godot AnimationTree混合基础动画，SkeletonModifier3D及兼容版本的IK/关节约束用于实时接触和姿态修正。物理状态、动画及驾驶设备需同步，避免多套系统覆盖同一骨骼。机械部件保持刚性，关节活动范围按模型约束。
- 座舱以实体结构、合理尺度/构图、可读屏幕、基础照明和自发光为重点。SubViewport可用于交互仪表；控制刷新率与分辨率，避免每屏重复渲染完整3D外景。基础模式驾驶员自动执行操作，高级模式可手动操作，按需设计动作优先级及可中断机制。
- 样板建议：一张座椅、双摇杆、脚踏、一个实体按钮与仪表屏；测试驾驶员握持、伸手操作、复位、加速姿态及持续飞行；外部模型测试加速→制动→横移→举枪→恢复，验证喷口、手臂、枪口和物理同步。验收以正常速度连续实机录像及试玩为准，不能仅依截图、自动测试或引擎功能存在。具体预算、资产、帧率目标及渲染器尚未确定。
- 官方资料： https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html ; https://docs.godotengine.org/en/stable/classes/class_skeletonmodifier3d.html ; https://docs.godotengine.org/en/stable/classes/class_subviewport.html ; https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html 。
当前仅记录设计与选型讨论，未做实机验证，未启动开发，不修改V1。