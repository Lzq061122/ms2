# Rive 本地数据绑定试片

Windows x64，官方 Rive CLI 1.12.0 技术预览。运行 `rive .` 打开可编辑预览。`rive . --data=output=62 --advance=1 --screenshot=limited.png` 可独立重现试片。在 scene.rml 中编辑色条，运行 `rive inspect . --summary` 检查形状、状态机与数据绑定。安装使用 [官方 Windows 入口](https://rive.app/downloads)。

首次目视发现底板遮住读数。调整两个 Shape 的绘制顺序后，从 100 改为 62 时，橙条由完整宽度缩短至约 62%，背景和刻度保留。实拍对照在 ../../evidence/A。首次与复验均看过像素，两个最终帧的纯橙像素为 4,576 与 2,839。

本机 `rive whoami` 返回 Not logged in。验证和渲染成功，`rive . --publish` 本地签名导出要求登录，原始终端结果在 ../../evidence/A/probe.txt。未取得可装入 Godot 的 .riv。没有账户支出或上传。完整交互对照另见 ../Web。官方将本地 CLI 预览与签名发布分为两个步骤。[Rive 导出说明](https://github.com/rive-app/rive-docs/blob/main/cli/getting-started.mdx)

## 可操作的右臂检修站

双击 Run.cmd。它调用 Python 3、Pillow 和 Rive CLI，用共享工况、字体、分件图和截取的故障遮罩在 .preview 组装实际可运行的 1280×1024 工程。本机用 Pillow 生成刻度与局部叠色，不调用图像生成服务。Rive 官方二进制单独安装，未写入仓库。

在 Rive 窗口里点 A、B、C、D，可以看到输出改变。点左方的 Fixture 字样切换自动循环。点击 ARM DETAIL、ARMOR、STRUCTURE 或光学窗口可改变观察层。B 显示右臂 62% 与限制原因，C 显示右臂 0%、Fin4 的独立故障和结构图内的右臂区域。D 恢复。图层、数值、告警、状态机、图像和字体均在 station/scene.rml、station/control.luau 中可编辑。

首次整机运行的画面能切层和改数字，绘制脚本中的刻度、色条和按钮指针没有显现（station-draft-B.png）。随后把标尺独立制成可重建的光学标尺层，把色条和选中游标改成原生 Rive 形状绑定；station-B-structure.png 可见 62% 色条、位置指针和新刻度。下一轮将结构高亮改从结构层自身的精确分件 ID 提取，加入 C 的额外故障及循环操作提示。两个数据回读在 ../../evidence/A/*-bindings.json。

录制命令为 python replay.py --rive <rive.exe路径> --ffmpeg <ffmpeg.exe路径>。同一个 Rive 运行实例连续接收九个指针事件和步进，记录 142 次引擎出帧，以 12 fps 编码成 11.83 秒的 station-replay.mp4。这里记录的是固定时间步引擎回放，不是桌面实录耗时。截图和视频均由 Rive 本身输出。

此 Run.cmd 对应右臂专项站，范围是局部诊断与数据绑定。官方提供本地可播放工作流；需要登录才能取得运行时 .riv。局部试片独立评价。Rive 官方对照资料未列出官方 Godot 运行时，取得签名文件以后仍需另验目标引擎的加载与输入。[官方运行时对照](https://rive.app/rive-vs-spine)


## 完整整机状态屏

双击 [Console.cmd](Console.cmd) 进入整机检修架。可从真实正面或拆甲结构图拾取部位，切换四组工况，在战术页选择六枚背挂单元，并返回查看故障。完整入口独立于上方的 Run.cmd 专项站。[操作与源文件](console/README.md) · [工况 C](../../evidence/A/console/final/C.png) · [引擎原色回放](../../evidence/A/console/final/engine-replay.mp4) · [桌面输入录像](../../evidence/A/console/final/interaction.mp4)
