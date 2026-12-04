# FT-01 系统显示器

双击 **Run.cmd**，系统默认浏览器将打开本地作品。需要 Python 3 和现代 Chromium 浏览器；观察时使用 Python 3.14、Chromium 158。启动程序在回环地址选择空闲端口，关闭控制台即可停止。共享图像、字体和工况从 experiments/fui-001/shared 读取。

**离线单文件**可直接双击 `.local/FT-01.html`。在干净检出中运行 `python pack.py` 即可生成（只用标准库）。也可以把所需输出路径传给 pack.py。单文件含全部字体、图形和两页交互，离线打开 C 工况、结构层和两处故障着色已实测。

## 操作

- 自检等待约 2.25 秒，或按 Esc、点击 Skip 跳过。右下 Self-test 可以再次启动。
- 点正视图上的装甲、任一机背单元，或右上 INDEX，通过图像与名称两种方式选择。点下方的武装或单元也会打开该件诊断。
- 右侧百分数读取选中部件。右臂附局部机械图，横线记录最近五秒的真实模拟输出采样。次要警报列出其他处的故障。
- Armor 和 Structure 切换外装与实验结构。故障色使用对应区域与当前结构层透明边界合成。
- A–D 或键盘 1–4 切换工况，Auto cycle 每 3.8 秒换一次。B 右臂 62%，C 同时断开右臂与第 4 枚远端单元，D 恢复。
- 顶部两页可双向返回。战术页的六个点是统一合成工况的相对位置展示。点其中一个，回到该件状态。URL 加 `?perspective` 打开与 Godot 试验台同机位的投影观察。

## 可编辑源与证据

`panel.js` 负责矢量绘制、选区、图层、自检与数据。机械图片与故障识别图独立。`panel.css` 定义字体、字号和信号色，`optics.js` 计算测试机位到平面屏的透视投影。`layout-studies.svg` 保留两种构图。该作品独立运行于浏览器。

`observe.mjs` 给 ego-browser 的 Page 提供实拍、部件命中与工况复验。视频另用 record.py 建立独占的 Edge 上下文，避免静态观察改变录制尺寸。安装 Python 包 playwright、opencv-python、Pillow，运行 python -m playwright install ffmpeg 后，执行 python record.py --ffmpeg <ffmpeg.exe>。程序打开正常本地入口、操作页面、录制、验证画幅和图件像素并生成时间索引联系表。用 `python stress.py 18726` 可以单独观察修改字体、诊断区位置、告警线和新增 CAL 标记后的结果。两个运行入口都不需要安装前端包。截图、修改差异、诊断裁图、操作录像和测试原始读数见 ../../evidence/Web。
