# Rive 整机状态屏

在 Windows 上双击 [Console.cmd](../Console.cmd)。启动器从共享母件与工况数据生成 `.console-preview`，随后打开 Rive 自己的本地窗口。需要 Python 3、Pillow 和 Rive CLI 1.12.0。本机复现使用已安装的免费 CLI，无需联网登录。窗口以 1280 × 1024 为设计尺寸。[官方安装入口](https://rive.app/downloads)

## 操作

- 开机自检约 2.4 秒，点击任意位置跳过。底部 RESTART 重新自检。A 全正常，B 右臂输出限制为 62%，C 右臂与第四枚背挂单元同时失效，D 恢复。点击 CYCLE 后每四秒换一组，手动选择立即退出循环。
- 左侧选择八个机体部位，下排选择三件装备、六枚背挂单元。中央正面和结构照可直接点十四个可见部件。卸甲处在结构照中为空时不能命中外壳。侧照和背照用于观察，仍可点索引选件。
- 右侧展示当前部件、状态原因、百分比和三项机体读数。TACTICAL 可点六个节点或右侧六行查看，STATUS 返回整机，所选单元和工况保留。

## 源文件与复建

[prepare.py](prepare.py) 组装原生 Rive 画板、文字、状态机和绑定，最终可打开的工程由 `scene.rml`、`control.luau`、字体和分层图组成。刻度、壳层、图像遮罩和登记到可见像素的引线由 [lenses.py](lenses.py) 生成。尺寸与部件索引在 [layout.py](layout.py)，指针、计时、数据联动和雷达扫描在 [control.luau](control.luau)。本工程没有扩散生成或生成式修图步骤。

从 routes/A 目录执行以下命令。修改源文件后重新运行入口；在生成目录内的直接修改会被下一次组装覆盖。可将该目录复制到另一位置作独立 RML 编辑。

```powershell
python console/prepare.py
rive inspect .console-preview --summary
python console/verify.py
python console/variations.py
python console/desktop.py --ffmpeg C:/path/to/ffmpeg.exe
python console/replay.py --ffmpeg C:/path/to/ffmpeg.exe
```

原生检查得到 2,016 个画板对象、207 项绑定、62 个图像资产、110 个视图模型字段及零项问题。官方引擎在同一实例接收 73 次指针事件，72 次属性回读符合预期。从独立空目录重建并执行验证实测 4.267 秒。默认工况 A 另经独立目录重建，画面逐像素相同。[结构清单](../../../evidence/A/console/final/inspect.json) · [回读](../../../evidence/A/console/final/runtime.json) · [局部修改试验](../../../evidence/A/console/variation/results.json)

换工况数据需重新组装。生成器遍历 fixture，为实际出现非正常状态的部件加入相应的故障遮罩和绑定。临时将第四枚故障移至第二枚，顶部标题切成 FIN 02，下排第二枚转 FAIL、第四枚恢复 OK，整机相应像素同向变化。另一组局部改稿同时调字号、诊断栏、告警外框及识别标记，机体中央对照区域逐像素保持一致。所有压力试验均在隔离临时目录执行。[临时故障画面](../../../evidence/A/console/variation/alternate-C.png) · [局部编辑画面](../../../evidence/A/console/variation/edit/B.png)

## 两种构图与两轮改稿

选择检修架构图，并列全身、局部、武装和六个单元。另一构图把右臂横剖置于视觉中心，整机缩在侧边，同时定位两处故障时要额外扫视。[检修架](../../../evidence/A/console/inspection-rack.png) · [检修台](../../../evidence/A/console/service-bench.png)

首稿的工程序号和右臂通道号容易混淆，右臂橙色、选中行绿色、受限读数仍白色。第一轮明确部位名，把状态标题、选中数字、索引和故障落点统一到受限琥珀色／失效红色，同时调暗光学板。第二轮统一检修板与分件的摄影色调，把引线接到实际可见的部件像素，在同屏故障处显式标 F04，调整小件与文字的留白。两份文本差异按相邻轮次保存，包含 RML 生成器、脚本和光学分层源文件。[初稿](../../../evidence/A/console/draft.png) · [第一轮](../../../evidence/A/console/round-1.png) · [第二轮](../../../evidence/A/console/round-2.png) · [第一轮源差异](../../../evidence/A/console/round-1.diff) · [第二轮源差异](../../../evidence/A/console/round-2.diff)

## 画面、录像与速度

[工况 B](../../../evidence/A/console/final/B.png) 可读出右臂 62% 及症状，[工况 C](../../../evidence/A/console/final/C.png) 可同时读出右臂和 F04 故障。[结构](../../../evidence/A/console/final/structure.png) · [侧视](../../../evidence/A/console/final/side.png) · [背视](../../../evidence/A/console/final/back.png) · [战术](../../../evidence/A/console/final/tactical.png)

- [实际桌面操作](../../../evidence/A/console/final/interaction.mp4) 记录本机可见 Rive 窗口，15 次 Windows 鼠标按下／释放操作。1280 × 1024、20 fps、426 帧，实时时长 21.30 秒。桌面读取实际取得 130 帧，其余 296 帧延用上一帧以保留输入时刻。此采集路径抬亮并截断了部分色阶；第 6 秒检修板取样为 RGB 247/254/247，引擎源为 157/173/157。[操作时刻](../../../evidence/A/console/final/desktop.json) · [取色记录](../../../evidence/A/console/final/color-check.json)
- [引擎原色连续回放](../../../evidence/A/console/final/engine-replay.mp4) 由同一个官方 Rive 引擎连续前进，接收十次指针事件，每秒模拟 60 步、取 30 帧，计 540 帧、18 秒。用于评估美术与自检／切页动态。已对编码画面与原生 PNG 多点核色。另一个窗口截图路径得到的[独立桌面截图](../../../evidence/A/console/final/desktop-entry.jpg)在相同检修板处为 156/173/157。[引擎录像取色](../../../evidence/A/console/final/engine-replay-check.json)
- Windows 11、Core Ultra 7 270K Plus、RTX 5070 Ti、125% 桌面缩放下，窗口客户区 1600 × 1315，画板占 1600 × 1280。Rive 自报数值在 B、战术、D 三次采样分别为 316、301、310 fps，每帧约 3.2、3.3、3.2 ms，内存约 283 MB。样本只描述对应窗口瞬间，无法推算游戏中持续帧耗。[窗口仪表截图](../../../evidence/A/console/final/live-stats.png)

匿名画面评价从 3/5 提升至 4/5。检修底片、机体和部位指针对齐，480 像素透视对照中仍能辨出两处故障。部件的剖面材质、武装小图的细部和缩小后的次级指标仍限制成品质感。本地工作流适合有可编辑图层、强数据驱动的美术验证。本次登录前的官方 CLI 能本地播放，签名 .riv 发布需要账号，正式 Godot 加载和输入仍缺少已验证路径。