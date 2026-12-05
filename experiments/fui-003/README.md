# Regz · 第三轮航电驾驶台

![同一驾驶座位上的三块实时仪表](evidence/seat/split-fault.png)

**试玩**。Windows 双击 [Start.cmd](Start.cmd)。本机已导出可直接运行的 `.local/Windows/SignalDeck.exe`。从 Git 获取源码时，启动器会导入图件并启动本目录内的独立 Godot 4.7.2 工程；可将环境变量 `REGZ_V2_GODOT` 指向自己的 Godot 可执行文件。编辑器入口是 [project.godot](prototype/project.godot)。窗口名 Signal Deck 指这次三屏实验台。

|先看什么|入口|
|---|---|
|同一驾驶任务怎样完成|[试验操作连续实录，有设备声音](evidence/flight.mp4) · [普通操作连续实录](evidence/direct.mp4) · [逐任务对照与计数](evidence/TASKS.md)|
|原型的视觉与交互|[1440 像素驾驶视角](evidence/seat/) · [720 与 480 宽的真实窗口](evidence/size/) · [两种构图、三种交互构想及取舍](concepts/OPTIONS.md)|
|为什么不同屏幕给出这些信息|[任务与状态图](avionics/DESIGN.md) · [数据、有效性及投影约定](avionics/CONTRACT.md) · [机体字段](avionics/fixture.schema.json) · [信标字段](avionics/signals.schema.json)|
|如何复查改稿和结论|[报告](REPORT.md) · [隔离评审与改稿图](evidence/REVIEW.md) · [复验与偏差记录](WORKFLOW.md) · [本地技法训练记录](research/README.md)|

## 一分钟试玩

1. 开场已在向前移动。中屏显示 30% 推进指令、96% 能量、88% 推进剂和 43°C。按左右方向键转向，W/S 加减推进，H 打开或收起操作卡。
2. 按 **7** 加载双故障。**按住 V**，左屏临时显示右臂输出和 04 链路两份独立遥测。看清后松手，左屏回到之前的内容。在 V 按住期间仍可转向。按 **5 / 6 / 7 / 8** 可依次看正常、右臂 62%、右臂 0% 且 04 离线、恢复。
3. 朝向训练信标 KITE-7，**按住 G** 看名字，等短线填满再松手。确认后，菱形标记、战术页和装备页引用同一 ID。按 **L** 只中断 KITE 的数据，再等约 2.5 秒。另一个训练信标仍在线。按画面提示转到航迹页，选在线行并回车。再次按 L 恢复来信，刚改选的对象会保留。
4. **Z / X / C** 分别把键盘操作交给左、中、右屏。**1 / 2 / 3** 在该屏调入系统、航迹、装备。上下键换行，回车进入部件或指定信标，退格回总览。按住 **F** 可点屏上的页键和数据行。**Tab** 放大当前屏，便于小窗口阅读，**Esc** 撤销当前临时操作。
5. **F5** 单独开关两种试验快捷操作，普通点选和逐件详情随时可用。**F6** 单独切换深色机体图与浅底刻度总览。**U** 模拟两个信标同时停发或恢复。

## 固定来源与范围

由[本轮 main 派单](https://github.com/Lzq061122/ms2/blob/4c5d333ef65258469ed96f85856ab11d9f7fe281/docs/design-v2/04_DISPATCH/V2-ART-003-AVIONICS-DESIGN-AND-INTERACTION.md)建立独立实验。四组工况、原创 FT-01 分件渲染、分件颜色与 Barlow 字体取自[冻结的第一轮共享资产和 Blender 源](https://github.com/Lzq061122/ms2/tree/13d36a03a7d74ca034dd13d36877ae271568b66e/experiments/fui-001/shared)，字体许可随 [art](prototype/art/) 交付。[第二轮冻结作品](https://github.com/Lzq061122/ms2/tree/8ea6849fa4c8ca45279666c7916832a7dce94ee8/experiments/fui-002)用于校准。全轮只在 experiments/fui-003 下写入。训练信标、舱壳、外景、仪表布局、分层着色和设备短音为实验原创。用于练习书页的可编辑重建单独留在本机，见[研究入口](research/README.md)。

这是一座等效三屏测试台。三屏在同一 Godot 窗口中有独立变换、命中、页面和焦点。外景是手工规则绘制的全景层。正式机头相机、RX-93 专属性、真实座舱照明和正式游戏控制整合没有在本轮验证。

## 复现

从本目录执行。运行原型只需 Godot。重建图层需要 Python、Pillow 和 NumPy。Windows 实机输入脚本使用 Python 标准库，录像编码另需 imageio-ffmpeg。每次采集写入新的空目录。试验使用真正的 Windows 游戏窗口；失焦专项会激活并最小化测试窗口一次或数次。

~~~powershell
$engine = 'E:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$env:REGZ_V2_GODOT = $engine
python prototype/tools/workshop.py
Start-Process $engine -ArgumentList '--headless --path prototype --import' -WindowStyle Hidden -Wait
New-Item -Force -ItemType Directory .local/Windows | Out-Null
Start-Process $engine -ArgumentList '--headless --path prototype --export-release "Windows Desktop" ../.local/Windows/SignalDeck.exe' -WindowStyle Hidden -Wait
$exe = '.local/Windows/SignalDeck.exe'
$proof = Join-Path $env:TEMP ('regz-003-' + [guid]::NewGuid().ToString('N'))
python prototype/tools/fly.py "$proof/assisted" --exe $exe
python prototype/tools/fly.py "$proof/direct" --exe $exe --direct
python prototype/tools/fly.py "$proof/focus" --exe $exe --focus-only
python prototype/tools/fly.py "$proof/480" --exe $exe --width 480 --sizes-only
python prototype/tools/fly.py "$proof/720" --exe $exe --width 720 --sizes-only
python prototype/tools/fly.py "$proof/film" --exe $exe --width 1280 --movie
python prototype/tools/fly.py "$proof/directfilm" --exe $exe --width 1280 --movie --direct
python prototype/tools/film.py "$proof/film" evidence/flight.mp4
python prototype/tools/film.py "$proof/directfilm" evidence/direct.mp4
python prototype/tools/package_evidence.py --assisted "$proof/assisted" --direct "$proof/direct" --480 "$proof/480" --720 "$proof/720" --film "$proof/film" --directfilm "$proof/directfilm" --focus "$proof/focus" --exe $exe
~~~

安装对应版本的 Windows 导出模板后可打包。如只需跑编辑器工程，可省去导出步骤，在上述采集命令中省去 --exe 及其参数。原型试作的两个固定源提交为[初稿](https://github.com/Lzq061122/ms2/tree/c4af85a76aed35589d632d5416e7575b2dc2c6ab/experiments/fui-003)和[第一次改稿](https://github.com/Lzq061122/ms2/tree/feeabeac4faf92970c84551c9c7492eae97d8707/experiments/fui-003)。


