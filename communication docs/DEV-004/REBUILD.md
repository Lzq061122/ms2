# DEV-004 本地资产与复建

## 交付基础

开发分支 codex/dev-004-combat-strike 来自 DEV-003 的 8e08ab8745052890dedceddcdf1949bf2291bc8b。正式游戏构建固定为 009cd333e05fa1b1649c031f7eed62eba565cc31。测试时在单独的 Windows 桌面启动普通窗口，使用窗口键盘鼠标消息和游戏自己的只读记录功能。测试和报告脚本可使用交付分支最新版。

输入目录为 E:/Agent/regz2/.local/dev003/delivery。构建脚本校验旧版 model.glb、profile.json 和 deck.glb 与原 BUILD.json 相符。新输出在 E:/Agent/regz2/.local/dev004/delivery。直接用 Godot 打开该目录 project/project.godot。只检出公共源码并运行 game/project.godot 缺少私有模型，会进入历史训练场。

- 玩家和载舰。复用 DEV-003 提供的个人模型、贴图、装备绑定、载舰和舱内场景。原始作者さんてん，模型 1.041s，出处和个人改造限制见 [DEV-003 记录](../DEV-003/REBUILD.md) 与包内 Windows/licenses/Santen-RX93-Original-Readme.txt，日文 CP932。延用既有本地使用范围。未获取商业或公开分发许可。玩家本地文件、导入结果、录像、截图、编辑母文件和 Windows 包都不随远端提交。
- 敌方资产。tools/dev004_fleet.py 用 Blender 原创搭建，保存为 fleet.blend，文件内为便于编辑将巡洋舰移到一侧。导入游戏前分开导出 Escort.glb 和 Cruiser.glb。分件节点提供肩、肘、膝、武器发射口、四座双联炮及喷口，游戏实时驱动。没有采用外部敌机造型文件。舰内源文件 carrier.blend 和机体源文件 sortie-rig.blend 复制自旧交付，使用原有贴图目录。
- 声音。复用 [Kenney 音源](../../assets/manifests/audio.md) 和 DEV-003 混音，tools/dev004_audio.py 生成近战、拔刀、敌方开火、碎甲和破坏声。没有引入影视或商业游戏素材。保留 Godot 和字体通知。
- 环境。此机 Godot 4.8 stable、同版 Windows x86_64 导出模板、Blender 5.3.1、Python 3.14、NumPy、SciPy、imageio-ffmpeg 和 psutil。Godot 和 Blender 路径在 tools/dev004_build.py 中。新输出目录不要指向旧包。

## 重建和实跑

在分支根目录使用 PowerShell，先选一个空输出目录。录制时系统保留游戏导出的原始画面序列与立体声总线。主流程和重启必须共用 pilot 目录。其他试验分开使用应用数据目录。

```powershell
$env:PYTHONUTF8='1'
$env:REGZ_DESKTOP='1'
$dst='E:/Agent/regz2/.local/dev004/rebuild'
python tools/dev004_build.py $dst --art --export
python tools/dev004_desktop.py tools/dev004_package.py $dst package launcher
python tools/dev004_desktop.py tools/dev004_drive.py $dst campaign campaign --profile pilot --exe --film
python tools/dev004_desktop.py tools/dev004_drive.py $dst restart restart --profile pilot --exe --film
python tools/dev004_desktop.py tools/dev004_drive.py $dst melee melee --profile close-in --exe --film
python tools/dev004_desktop.py tools/dev004_drive.py $dst loss loss --profile loss-profile --exe
python tools/dev004_desktop.py tools/dev004_drive.py $dst systems systems --profile systems-profile --exe
python tools/dev004_desktop.py tools/dev004_drive.py $dst idle idle --profile idle-profile --exe
$save='Godot/app_userdata/Regz V2 - Carrier Sortie/sortie_03_0.json'
New-Item -ItemType Directory -Path (Split-Path "$dst/old-profile/$save") -Force
Copy-Item -LiteralPath "E:/Agent/regz2/.local/dev003/delivery/run01/$save" -Destination "$dst/old-profile/$save"
python tools/dev004_desktop.py tools/dev004_drive.py $dst training training --profile old-profile --exe
python tools/dev002_film.py "$dst/campaign" "$dst/Campaign.mp4"
python tools/dev002_film.py "$dst/restart" "$dst/Restart.mp4"
python tools/dev002_film.py "$dst/melee" "$dst/Melee.mp4"
python tools/dev004_results.py $dst
```

本次另有 systems-long 与 idle-repeat 两个复验目录。上述命令中的 systems 和 idle 使用复验后的测试驱动，已延长失能观察并识别护卫弹尽撤退。复建不需要重现早期的测试超时。Windows/BUILD.json 对应导出的源提交、可执行文件和模型文件。不同时间重建的导出包可能因元数据变化得到不同校验值。scale-check.log 记录导入尺寸与关键挂点。每个实跑目录保留 game.log、events.jsonl、states.jsonl、frames-us.csv、shots.json、匹配编号的全分辨率截图和状态文件。结果脚本从这些材料重算统计，再检查完成、读档、击毁、分组协同射击、军刀接触和失败等条件。窗口输入和游戏行为有时间差，移动敌机每场路径可能不同，不能要求命中次数或耗时完全相同。
