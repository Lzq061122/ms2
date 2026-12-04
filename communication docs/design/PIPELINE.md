# 制作与验证

工作区根为本份独立 Git 仓库。Game 工程以米为场景单位，+Y 向上，−Z 朝前。资产采用 Blender 母文件、GLB 交换和 Godot 导入。声音由本地源样本及加工脚本生成，游戏入口可以直接使用纳入仓库的加工文件。

## 环境

| 工具 | 已验证版本或路径 |
|---|---|
| Godot Steam | 4.7.2.stable.steam.ed1daf0bf。默认 Mobile Vulkan，兼容渲染可由脚本指定 |
| Jolt | Godot 内置三维物理解算，60 次更新每秒 |
| Blender | 5.3.0 release，02f0899d78e3，自带 bpy |
| Python | 3.14.7，音频加工依赖见 tools/requirements-audio.txt |
| FFmpeg / ffprobe | 9.0.2 essentials build |
| Git / Git LFS | 2.55.0.windows.3 / 3.7.1，LFS 管理 Blender 二进制 |
| 实机 | Windows 11 专业版 10.0.26300，Intel Core Ultra 7 270K Plus，NVIDIA RTX 5070 Ti，Vulkan 1.4.357 |

可在 PATH 中提供程序，或通过 REGZ_V2_GODOT、REGZ_V2_BLENDER、REGZ_V2_PYTHON、REGZ_V2_FFMPEG、REGZ_V2_FFPROBE、REGZ_V2_GIT 指定可执行文件。脚本还可发现本机既有软件。命令在 PowerShell 和项目根目录运行。

## 生成与启动

```powershell
pwsh -NoProfile -File tools/environment.ps1 -Print
python -m pip install -r tools/requirements-audio.txt
pwsh -NoProfile -File tools/build.ps1
pwsh -NoProfile -File tools/run.ps1 -Mode Import -Take final
pwsh -NoProfile -File tools/run.ps1 -Mode Play -Prototype A
```

Blender 脚本将母文件保存到 assets/source，GLB 写入 assets/processed 和游戏实际加载的 game/content。模型改动同时提交 Blender 母资产、生成器及导出结果。检查固定的部件与骨骼名、GLB 单位、动画和喷口及握把标记。音频重做先检查 assets/manifests/audio.md 的版本和权利，再生成 game/content/audio；推进、转向、举枪及触发事件的状态以运行时为准。项目只引用清单记录的资产。

## 持续回放与验收

```powershell
pwsh -NoProfile -File tools/run.ps1 -Mode Record -Prototype All -Take final
python tests/verify_replays.py evidence/final
pwsh -NoProfile -File tools/run.ps1 -Mode RealTime -Prototype All -Take final
python tests/verify_replays.py evidence/final --mode realtime
pwsh -NoProfile -File tools/run.ps1 -Mode Replay -Prototype All -Take headless
python tests/verify_replays.py evidence/headless --mode replay
godot --path game --script "$PWD/tests/interactive_controls.gd"
```

- Record 使用普通场景、输入映射和物理更新。引擎以固定 60 帧推进，逐帧记录显卡输出及实际声音混音，FFmpeg 转成可播放 MP4。视频正常播放速度等于游戏模拟速度。真实运行帧时间由 RealTime 单独采集。
- Replay 不渲染，只验证状态和事件链。RealTime 使用窗口及正常计时，另取 Master 总线音轨。Record 的 PNG 在指定动作帧取自实际视口。
- A 检查正常握持、真实按键和手动点击的接触、抬臂回位与加速偏移。B 检查隐去自动反推时的惯性、喷口反推、横移、转向和实际枪口射线。C 核对不同视角混音与开火事件同步。对齐、峰值和帧时间属于技术证据。体验验收需看连续画面和审听。
- 保存首轮与回归的日志和录像到 evidence 下具名目录。Git 默认不跟踪运行证据和导入缓存。`git lfs ls-files` 可检查受 LFS 管理的母资产。
