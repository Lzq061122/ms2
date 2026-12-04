# 视觉参考资料库

此目录用于 Regz V2 的驾驶舱、HUD、MFD、雷达、工程界面与视觉设计参考。参考资料不等同于可发行游戏资产。

## 佐山善則 GUNDAM DISPLAY DESIGN ARTWORKS

- 来源：负责人提供的 ZIP。
- 原始压缩包：佐山善則 GUNDAM DISPLAY DESIGN ARTWORKS.zip
- 文件：166 张 JPG（保留原文件名）。
- ZIP SHA-256：da266fc0d133df23792ff8b00c6977e4415b0292e35ea7002e1ae7b6cb81bb1f
- 本地解压路径：`references/GUNDAM_DISPLAY_DESIGN_ARTWORKS/`
- 用途：高达驾驶舱仪表、机体状态图、HUD 与专业 FUI 的视觉参考。
- 状态：原图由负责人提供，需本地解压；公开仓库未收录整本画集。复制、复用及发行授权尚未核实。

## 本地 Agent 操作

从仓库根目录运行以下 PowerShell（将 ZIP 路径替换成实际路径）：

```powershell
Expand-Archive -LiteralPath "C:\path\佐山善則 GUNDAM DISPLAY DESIGN ARTWORKS.zip" -DestinationPath "references/GUNDAM_DISPLAY_DESIGN_ARTWORKS"
(Get-ChildItem "references/GUNDAM_DISPLAY_DESIGN_ARTWORKS" -File -Filter "*.jpg").Count
```

预期为 166 张 JPG。按原文件名引用图稿，保留来源及页码/图号（如可核对）。本地 Agent 应直接读取原图进行视觉研究，而非仅凭此索引猜测。未经适当授权不要将画集原图提交公开仓库、加入游戏发行包或作为可复用游戏纹理。

