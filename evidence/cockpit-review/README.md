# 座舱修订对照

`A-before.png` 和 `A-revised.png` 自上而下对应 60 FPS 实机录像第 30、110、157 帧，依次显示静止握持、推进下握持、按下确认键。两版使用同一段驱动参数。`A-touch-and-pedals.png` 提取修订版的触屏侧视及踏板视角。此组检查使用 Godot 4.7.2 的 Vulkan Mobile 渲染，主屏采用独立训练背景，正式录像使用游戏机头摄像机信号。

`A-arm-clearance.png` 左侧是发现手臂路径过于靠近右杆时的画面，右侧是绕开杆身后的对应侧视。`cockpit-before.log`、`cockpit-delivery.log` 和 `cockpit-clear.log` 分别对应初版、调整握持和舱内照明以后、调整手臂路径以后。`contact-sweep.log` 对应 108 组无渲染几何检查，包含近似袖套与杆身的距离。握点、手指和踏板数据均来自几何目标与实际解算姿态。复核记录以 [原型说明](../../prototypes/A.md) 为入口。
