# 原生状态屏

双击 [Open.cmd](Open.cmd) 启动。本机自动找到 Steam 安装的 Godot。其他机器需要 Godot 4.7 和同版 Windows 导出模板，可设置环境变量 `REGZ_V2_GODOT`，或向 `run.ps1` 提供 `-Engine <exe>`。运行脚本把实验入口、原生源文件及共享图层复制到用户本机的独立运行目录。Windows 导出的独立程序不需要 Godot。主场景是 [Console.tscn](Console.tscn)。

| 操作 | 控制 |
| --- | --- |
| 跳过启动自检 | 点击画面，或按一个字母键 |
| 选择部件 | 点击正视机体、左下部位名、底部武装或单枚遥控单元 |
| 观察外装甲、结构、侧面、背面 | 点击主视图下的视图栏；F 切换装甲与结构 |
| 检查预定工况 | 点击底部 A–D，或按 1–4 |
| 每五秒依次切换工况 | 点击 AUTO，或按空格 |
| 转到战术页再返回状态页 | 点击右上页签，或按 Tab |
| 切换到可点击的真实三维测试屏 | F3 |
| 重新启动自检 | 点击 SELF TEST，或按 Home |

```powershell
.\Open.cmd
.\run.ps1 -Export
.\run.ps1 -Export -Verify -Destination 'E:\temp\ft01-native'
.\run.ps1 -Stress -Verify -Destination 'E:\temp\ft01-stress'
```

`-Verify` 在运行窗口发送按键与点击，保存窗口实拍及 observations.json，并检查模拟工况和选择结果。`-Movie <绝对路径.avi>` 配合 `-Verify` 从引擎逐帧连续输出视频，默认 30 帧/秒。该录制帧率与另一次实时运行的吞吐测量分别记录。`-Stress` 在相同界面启用字体、诊断位置、告警边线及新测试标记四项局部变更。默认运行目录为 `%LOCALAPPDATA%\Regz-FUI-001\Native`。
