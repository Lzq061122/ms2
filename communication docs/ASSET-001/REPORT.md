# V2-ASSET-001 · RX-93 本地飞行样板

**RX-93 已接入并可在 Windows 驾驶。** 使用さんてん的 ν 高达 1.041s，来自作者发布的完整装备包。按照派单第 0 节，首选 TrashCG 遇到 Sketchfab 登录要求后，通过さんてん公开说明中的下载方式取得备选。随包条款允许免费非营利使用和修改。底层机设权利未确认，本版用途为个人本地娱乐与技术研究。[最新派单](https://github.com/Lzq061122/ms2/blob/af15e83/docs/design-v2/04_DISPATCH/V2-ASSET-001-RX93-MODEL-REPLACEMENT.md#0-最新负责人修正个人本地原型用途优先执行) · [作者发布说明](https://www.nicozon.net/watch/sm16269058) · [作者分发页](https://bowlroll.net/file/1098)

## 运行入口和证据

- 双击 [Regz-RX93.exe](../../.local/asset001/rx93-player/Regz-RX93.exe) 或解压 [Windows 试玩 ZIP](../../.local/asset001/Regz-RX93-Windows-x64.zip)。默认机体就是 RX-93，W 推进、鼠标随视转向、G 切独立枪口、右键观察、F3 切机外、H 查看操作卡。
- [连续实录与实际游戏声音](../../.local/asset001/rx93-final/RX93-flight.mp4) · [机外正面](../../.local/asset001/rx93-final/013.png) · [背部六枚浮游炮](../../.local/asset001/rx93-final/012.png) · [座舱与实际持械手](../../.local/asset001/rx93-final/001.png) · [退化工况原图](../../.local/asset001/rx93-final/017.png)。画面是同一个 Windows 试玩版本运行时的 1920×1080 原始采集，录像保留实际时间与当次双声道混音。
- [本轮实测读数](../../.local/asset001/rx93-final/checks.json) · [HUD 复算](../../.local/asset001/rx93-final/reticle.json) · [设备检查记录](../../.local/asset001/rx93-final-devices/device-checks.json) · [私下实物清点](../../.local/asset001/rx93-mounted-neutral/inventory.json)。证据、模型、派生资源和运行包均在本地。

## 运行结果

| 正常窗口输入 | 结果 |
| --- | --- |
| 单按 W 约 3.3 秒 | 沿起始航向前进约 29.0 m，速度约 16.5 m/s。侧向和高度偏移、机身转角在输出精度内为零。 |
| 常规鼠标、G 独立侧瞄、右键观察 | 常规鼠标使航向转约 16.9°。G 下同时推进时枪口转约 15.9°，指定航向变化小于 0.01°。右键改变观察方向，机身航向稳定。 |
| Tab 解耦、横移、Shift 主动制动 | 两个解耦滑行样本速度相同。D 横移使速度向量变化约 2.5 m/s，主动制动降至 0.9 m/s 以下。 |
| F3、射击与真实枪口准星 | 从座舱切到机外、右键环视再返回。可见步枪和持械手；固定靶 SILT-2、移动靶 KITE-7 都命中。健康、独立枪口及受损限位的实际准星均与发射方向一致。 |
| F、Y、三屏与故障 | F 实体触屏、提前松开取消、Y 查询/确认、失焦释放和失联检查通过。左主喷 18% 和右臂限位 7° 可触发、可恢复；故障期间实测仍能推进。中屏用 RX-93 实体网格生成的正反轮廓和部件遮罩，右屏步枪图来自同一把模型。 |

已核对三个 1080p 清晰度配置。交付保留正常窗口 1920×1080 的头镜、600×380 的独立仪表采样与现有画质。提高采样和 4 倍抗锯齿的原始图及帧间隔保存于 [本地画质试验](../../.local/asset001/rx93-evidence/display/sampling.json)，静止驾驶席的短时采样不用于推断整段飞行性能。

## 模型与运行参数

源包是参照 1/144 HGUC 拼装设计制作的非官方模型。完整装备 PMD 的源布局把六枚翼状浮游炮拆开放置，本轮把实际六枚排装到左背，并把盾牌装到左前臂、步枪装到右手。拆下参考布局中的重复武器和原有喷焰，保留来自源包的硬表面网格、头、肩臂、指、髋、膝和踝骨骼。进游戏使用小范围持械、抬枪、头镜跟转和随推进负荷变化的上肢姿态。双腿主要保持中立，浮游炮当前只呈收纳状态，原模型的部分护甲比例和近景表面细节仍承自 HGUC 参考。[挂点与物理说明](MAPPING.md)

程序用 14 个从实际模型喷口几何或原作者发光/喷射形变位置量出的出口。每个喷口施加一股有限推力，推进、制动、横移和转向所需的组合由这些出口预先求得。推力和摆角为试玩工程值，左右肩、小腿和脚底小喷口用简化的排气偏转，背包主喷会随推力方向转动实际喷口网格。碰撞采用 21 m 高、半径 2.85 m 的简化胶囊。大角度转向和装备接触没有完整碰撞模型，喷焰在部分角度贴近装甲，全姿态间隙仍待确认。

## 本地复建

从当前分支保留 `game` 副本在 `.local/asset001/rx93-project/game`，源码和下载文件仍在工作树原位置供后续继续调整。按此顺序复建。

1. 用 Blender 5.3 运行 [PMD 导入](../../tools/asset001_import_santen.py)。参数为含全备字样的源 PMD、MMD Tools checkout、和本地输出的 `imported.blend`。本轮 MMD Tools 4.5.14 固定到 `b0ba6ae12fcf4e827f679f2a858875f0a0a4905a`。[MMD Tools](https://github.com/MMD-Blender/blender_mmd_tools)
2. 运行 [模型和挂点准备](../../tools/asset001_prepare_santen.py)，参数为 `imported.blend` 和私有工程下的 `private_rx93` 文件夹。运行 [可用推力组合计算](../../tools/asset001_compute_mixtures.py) 并传入生成的 `profile.json`。然后用 [仪表分件图生成](../../tools/asset001_service_plate.py) 从 `prepared.blend` 生成 `private_rx93/service_plate.png` 与同目录步枪图。
3. 在私有副本的 Windows 导出预设中额外包含 `private_rx93/profile.json`，用 Godot 4.7.2 导入并导出嵌入项目数据的 Windows x64 包。用 [RX-93 正常窗口回归](../../tools/asset001_drive.py) 指向新导出的可执行文件。原工作树未放入第三方素材；普通 FT-01 构建入口与上一轮验收证据继续可用。

源 ZIP 的 SHA-256 为 `EC7F5558C313E1439ADC22AFA63773D3B5D87046D558E99FD629BE922AECA082`。压缩包内的作者说明原文保留在本地试玩包。可分发的适配代码、制作脚本及本文由本地 Git 交付。
