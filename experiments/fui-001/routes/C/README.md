# C · Cavalry 到 Godot 的接口实验

从 [官方 Windows 下载页](https://cavalry.studio/en/download/) 取得 MSI。首次单连接下载在 90 秒中断，随后按服务器支持的字节范围重取完整文件，Windows 签名核验通过。安装包版本 2.8.1，签名发布者 Scene Group Limited，文件长度 158474240，SHA-256 为 `B79D08290B6F1320154B9FEC46CEE1B4BBA81A9670AF636611F4C53E8057420A`。

Windows Installer 行政解包返回 0。包内有 Cavalry.exe、CavalryPlayer.exe，未找到 cavalry-cli.exe。启动 Cavalry.exe，实际打开 **Welcome to Cavalry**；唯一进入账户的按钮为 **Sign in with Canva**，另有使用数据选项和 Web Proxy。未进行登录，未进入合成编辑器。安装包和欢迎页截图保留本机，公开提交只收录观察记录与复测入口。截图在实验工作树的 `.local/fui-cavalry-capture.png`。

运行 `./probe.ps1 -Cavalry <Cavalry.exe 的路径>` 可核对本机安装并打开入口。此环境不能验收创建、修改、状态绑定、导出或 Godot 移植，未列为候选。已有登录会话或其他版本的情况需要重新测。官方也说明了首次启动的身份要求。[首次登录说明](https://cavalry.studio/docs/getting-started/sign-in/)

