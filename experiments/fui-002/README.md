# Regz · 中央显示屏美术实验 002

**先看同一故障的两张成稿。** 右臂输出为零，04 号远端单元失去连接。浅色图用于定位故障；深色图检验机械原理插画能达到的质感。

![两套作品，左为诊断页，右为独立机构原理页](evidence/final-pair-C.jpg)

| 审查对象 | 原图与证据 |
|---|---|
| 两个主要工况 | 右臂受限至 62%：[浅色 B](composition/final/atlas-B.png) · [深色 B](composition/final/bearing-B.png)。右臂停摆且 04 失联：[浅色 C](composition/final/atlas-C.png) · [深色 C](composition/final/bearing-C.png) |
| 美术是否改善 | [冻结作品与本轮 C](evidence/frozen-to-final-C.jpg) · [B](evidence/frozen-to-final-B.jpg) · [更换整机与版式的四图对照](evidence/controls.jpg) · [两条路线的改稿](evidence/iterations-B.jpg) |
| 单独审查机械图形 | [原创滚动轴承剖面](mechanical/rolling-contact.png) · [OP3 整机和右臂图板](mechanical/link-architecture.png) · [虚构装备外形试片](mechanical/field-equipment.png) · [同一区域的渲染细节](evidence/detail-crops.jpg) |
| 图形语言与动态 | [两套符号的独立试片](graphics/README.md) · [Godot 实际操作 MP4](evidence/native/interaction.mp4) · [720 宽](evidence/native/720/02-C-overview.png) · [480 宽](evidence/native/480/02-C-overview.png) |
| 判断、盲评与失败 | [五项结论和能力边界](REPORT.md) · [匿名图和指纹](evidence/review/index.md) · [完整提示](evidence/review/prompts.md) · [第三位评审的跨模型复核](evidence/review/eye-c-final.md) · [投入与工具记录](evidence/worklog.md) |
| 源与授权 | [机械母版和可编辑图件](mechanical/README.md) · [整屏 SVG](composition/final/) · [动态层映射](composition/LAYERS.md) · [来源与许可](research/sources.md) · [制作流程和偏差处理](WORKFLOW.md) |

本工作树从 `main@b93c5293983d0f98a731496505f234360122d625` 建立。使用制造商的 ROBOTIS OP3 作为替代母资产；正式 RX-93 形体与内部构造仍待验收。全部画面使用建模、矢量路径、常规灯光与非生成式合成。研究参考原图留在仓库外。

## 运行独立小样

打开 `dynamic/project.godot` 并运行，或在本目录执行下列命令。已在 Windows、Godot 4.7.2、OpenGL Compatibility 检查。场景只需本目录下已交付的图集与 JSON。

~~~powershell
$engine = 'E:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
& $engine --path dynamic
~~~

键盘 **1 / 2 / 3 / 4** 对应正常、右臂 62%、右臂停摆且 04 失联、恢复。点击页脚右端也可依次切换。点击右臂实心像素进入关节详情，三件按顺序显现；点击右列某号可单独查看链路。顶部页签切换总览、去壳和关节详情，**F** 切去壳，**Esc** 返回总览。**4** 恢复正常读数并清除选择。

## 修改与重渲染

使用 Python 3.14、Blender 5.3 和随附 Barlow 字体。在普通 SVG 编辑器里可直接选零件路径或文字。若要修改生成规则，从下列对应脚本重出文件即可。过程稿的源代码和原图也随包保留。

~~~powershell
python -m pip install -r requirements.txt
$blender = 'E:/SteamLibrary/steamapps/common/Blender/blender.exe'
& $blender -b mechanical/OP3.blend --python-exit-code 1 --python mechanical/master.py
& $blender -b mechanical/bearing-study.blend --python-exit-code 1 --python mechanical/bearing.py
& $blender -b mechanical/bearing-study.blend --python-exit-code 1 --python mechanical/studio_light.py
python mechanical/engrave.py
python mechanical/boards.py
python mechanical/finishes.py
python mechanical/prop_studies.py
python graphics/instruments.py
python composition/roughs.py
python composition/screens.py
python composition/editions.py
python composition/finals.py
python dynamic/bake.py
~~~

如需从制造商原件重新组装，下载 research/sources.md 所列的固定版，设置 `OP3_DESCRIPTION` 为解压后的 `op3_description` 目录，运行 `python mechanical/split_source.py`，再给 `master.py` 的 Blender 调用追加 `-- --assemble`。轴承从零建模的入口为 `blender -b --python mechanical/bearing.py -- --create`。上述操作写入当前实验工作树。修改 OP3 的姿态规则请编辑 master.py，重渲染时会使用保存的试验姿态。

## 重做控制图与实机证据

在包含冻结作品提交的 Git 仓库中，`control_run.py` 把旧 Godot 工程提取到临时目录，替换观察脚本锁定 B 工况和显示时钟，两次从同一原场景出图。保持旧分支只读。

~~~powershell
$env:GODOT = $engine
python composition/control_run.py
$proof = Join-Path $env:TEMP ('regz-art-proof-' + [guid]::NewGuid().ToString('N'))
python dynamic/windows_capture.py 1280 (Join-Path $proof accepted1280)
python dynamic/windows_capture.py 720 (Join-Path $proof accepted720) --record
python dynamic/windows_capture.py 480 (Join-Path $proof accepted480)
python evidence/package.py $proof
~~~

录制取真实窗口输入后的 Godot 视口帧，按采集时间编码。附带的 MP4 没有音轨，本次小样为视觉诊断界面。整屏 SVG、Blender 母版和 PNG 可以独立审查，无需运行游戏或登录第三方制作服务。
