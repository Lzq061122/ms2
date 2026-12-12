# DEV-003 资产来源与本机复建

## 输入

| 内容 | 使用位置与处理 | 范围 |
|---|---|---|
| FLIGHT-003 交付 `a4fe7cc6d51f9ebac33f465bdf62189493ca6c32`，构建 `fca3821d90774bc083962a48569053f4aeff4924` | 读取 `E:/Agent/regz2/.local/flight003/project` 的贴图、服务图、配平、导出配置与训练资源。加载后覆盖版本控制内的脚本与场景。原始目录保持原状。 | 本机 |
| さんてん，RX-93 νガンダム 1.041s | 原有个人模型工程 `E:/Agent/regz2-asset-001/.local/asset001/rx93-santen-source/imported.blend`。只读取已有文件。沿用原有模型处理脚本，新增选项保留六组根骨和上下翼的绑定，并保留原有收纳火箭筒。用新输出目录保存副本。 | 本机。作者说明见包内 `licenses/Santen-RX93-Original-Readme.txt`，以 CP932 打开。说明涉及免费非营利和改造，未取得底层机设的公开发布授权。 |
| 舰体、舰内与人员 | `tools/dev003_deck.py` 生成 Blender 可编辑源文件与 Godot 导入模型。舰名来自派单，机库位置、舰体比例、走廊、服装与人物是本次原创临时设计。人物头盔和肢体分件，走位与待机由游戏控制。座舱内复用原有驾驶员骨架、手套及操作装置，按人员和服装切换材质。 | 生成脚本可随源码提交，成品与机设合成画面留本机。 |
| 训练场与座舱 | 继承仓库中的场景、线性座椅、驾驶员与头镜投影。四片护板、衬板、活动部件、轨道和显示牌通过 Godot 构建。 | 工程代码 |
| 声音、字体及运行时 | 沿用仓库 [Kenney 科幻音源记录](../../assets/manifests/audio.md) 和声场混音，新增七组机械、脚步、航行及训练提示音。Barlow Condensed、系统中文字体以及 Godot 4.8。 | 包内附原通知和许可。未采集或分发动画、其他游戏的音轨。 |

## 复建

本机环境为 Windows、Godot 4.8 stable 与同版本 Windows x86_64 导出模板、Blender 5.3.1、Python 3.14、NumPy、SciPy、imageio-ffmpeg。路径默认采用本机 Steam 安装目录。仓库单独检出不含上述个人资产，直接运行 `game/project.godot` 会回到原训练入口。要查看本次作品，请打开生成目录内的 `project/project.godot`。

在本分支根目录运行以下 PowerShell。为保护已交付文件，选一个新输出目录。各次实跑用独立目录记录，只有重启测试复用上一轮的存档目录。

```powershell
$env:PYTHONUTF8 = "1"
$dest = "E:/Agent/regz2/.local/dev003/rebuild-example"
python tools/dev003_build.py $dest --rig --art --export
python tools/dev003_drive.py $dest campaign --exe --film --test campaign --profile run01
python tools/dev003_drive.py $dest restart --exe --film --test restart --profile run01
python tools/dev003_drive.py $dest regression --exe --test regress --profile controls
python tools/dev003_drive.py $dest early --exe --test early --profile early-return
python tools/dev003_drive.py $dest contact --exe --test contact --profile impact
python tools/dev003_drive.py $dest failure --exe --test failure --profile failure-case
python tools/dev002_film.py "$dest/campaign" "$dest/Campaign.mp4"
python tools/dev002_film.py "$dest/restart" "$dest/Restart.mp4"
```

导出前先导入资源并逐个检查新脚本。构建工具验证配平文件与基线逐字节一致。重新导出的可执行文件可能包含不同的打包元数据。使用 `Windows/BUILD.json` 对应当次源代码、可执行文件、模型、场景及配平文件。复建时若检出报告提交，源代码标识会是当前检出版本。

实跑需要可用的 Windows 前台桌面，过程中不要交叉使用键盘鼠标。脚本通过窗口键鼠事件操作，状态记录只读。带 `--film` 时游戏通过渲染后的视口和立体声总线录制，编码脚本按真实时间戳输出视频。普通启动器不启用录像、测试输入或测试存档。

## 产物

- `Windows/启动出击.cmd`、`Regz-Sortie.exe`、操作说明、许可和构建记录。
- `carrier.blend` 为母舰与人员分件。运行时的灯光、镜头、机械臂和廊桥代码在 `game/integration/sortie/deck.gd`。
- `sortie-rig.blend` 为机体及装备绑定。导入用文件在 `project/private_rx93/`。原始贴图请保留在本机原始模型文件夹。
- `campaign`、`restart` 等目录含按键事件、各帧间隔、抽样状态、场景原图和对应的 JSON 快照。带录像的目录还含画面序列和混音原始音轨。这些材料与试玩包均留在本机。
