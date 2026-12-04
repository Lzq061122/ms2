# B · Penpot 到 Godot 的接口实验

现场在 Windows 及 WSL Ubuntu 均未找到 Penpot 自托管实例、Docker 或 Podman；回环地址 9001 没有服务。安装官方 @penpot/mcp 2.15.4 后，默认 Corepack 选用 pnpm 11，依赖构建脚本被忽略，启动中止。改用包内 common 和 server 自带 npm 构建命令，编译成功，正式服务在 127.0.0.1:4401 响应握手，列出了创建编辑代码和导出接口。此恢复步骤只涉及临时目录。

实际向该服务提交创建矩形并将宽度 100 改为 62 的编辑请求。桥返回 **No Penpot plugin instances are currently connected**。本次没有带用户身份的设计文件连接，云端接口还向匿名网络请求返回了 HTTP 403。决定停止这一路线，未把账号注册或一套新的数据库、缓存、浏览器及多容器宿主列入本次依赖。自托管在其他环境中可行；本机未验证。桥注册成功不能证明设计、导出或游戏集成成功。

重现：先依据官方说明启动本地插件桥，在同机运行 `python routes/B/probe.py`；连接空白测试文件时，脚本只会写名为 `FUI-001 local scratch` 的测试文档。本次实测无文件可写，实际响应见 probe.txt。无完成候选，Web 组单独计分。软件来源及工作方式见 [官方 MCP 指南](https://help.penpot.app/mcp/) 和 [官方部署说明](https://penpot.app/blog/deploy-penpot-with-docker/)。未分发 Penpot 或它的依赖。
