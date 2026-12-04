# 机体与座舱来源记录

## RX-93 调查

- 官方机设及模型产品资料确认名称、作品、外观和典型机械分件。展售及产品资料未提供可直接用于交互游戏的三维母资产及使用、改编、分发许可。[Gundam 官方 RX-93 资料](https://en.gundam.info/content/pgu-rx93/)
- 第三方公开模型由 JUSTGAME 发布，页面标有 CC Attribution。该页证据可以追溯发布者的标注，底层 RX-93 机设授权以及可维护骨骼未得到证明。该候选仅做在线元数据调查。[Sketchfab 候选](https://sketchfab.com/3d-models/rx-93-nu-gundam-9a25bd30a2f2425d9a118ca107da4dd0)
- 官方 GBO2 原版 ν 高达活动页确认团队和作品版本。只使用公开页面及预告作参考。[Bandai Namco 原版机体公开页面](https://www.bandainamcoent.com/news/3rd-anniversary-event-plus-nu-gundam-is-here)

## 纳入样板的模型

座舱、驾驶员、机体、试验步枪、靶、推进表现及飞行标尺为本工作区新制作内容。第三方商标、模型、贴图及动画文件未导入。Blender 母资产由 tools/build_cockpit.py 与 tools/build_mech.py 生成，分别保存在 assets/source，GLB 同步保存在 assets/processed 和 Godot 的 game/content。场区、星空和靶由 game/range.gd 和 game/orbit.gdshader 在运行时创建。
