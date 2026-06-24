# 联机五子棋(Godot 4.7)

支持两种联机方式,棋局一律由"服务器(server)"权威裁判,先就位的玩家执黑先手、第二个执白。

- **专用服务器模式(推荐,最傻瓜)**:在带公网 IP 的云服务器上跑无头服务器,两个玩家都只是客户端、直接连服务器公网 IP。把服务器 IP 写进 exe 后,朋友打开就能玩,无需任何配置。部署见 [`deploy/README-dedicated-server.md`](deploy/README-dedicated-server.md)。
- **局域网主机模式(无服务器时)**:同一局域网内一人点"创建局域网房间"当主机兼玩家(执黑),另一人填主机内网 IP 连接。

## 玩法

- 轮流在棋盘交叉点落子,先连成 **5 子**(横/竖/斜)者获胜。
- 任意一方点击「重新开始」可重开一局;点击「退出」断开连接回到菜单。

## 文件结构

| 文件 | 作用 |
| --- | --- |
| `project.godot` | 项目配置:主场景、`Net` 自动加载、窗口尺寸 |
| `main.tscn` | 主场景,挂载 `main.gd` |
| `main.gd` | 客户端 UI 入口(菜单/棋盘/按钮) |
| `board.gd` | 棋盘绘制(网格/棋子/最后一手)与点击转坐标(`class_name Board`) |
| `net.gd` | 网络单例(Autoload `Net`):创建主机 / 加入 / 连接信号 |
| `network/game_session.gd` | 联机会话 + RPC 权威逻辑(Autoload `GameSession`) |
| `server/dedicated_server.gd` | 专用服务器入口(无 UI,`--server` 模式) |
| `game/gomoku_state.gd` | 纯棋局状态与胜负判定 |
| `config/game_config.gd` | 默认服务器 IP 等部署配置 |
| `deploy/` | 部署文档与脚本(`setup-server.sh` / `update.sh`) |

## 联机原理

使用 Godot 内置高层联机 API `ENetMultiplayerPeer`(UDP):

- 服务器(peer id = 1)是**权威端**,负责给玩家分配棋色、校验落子、广播棋盘。
- 任何一方落子都先把请求发给服务器,服务器校验「是否轮到它、目标格是否为空」后,再用 `sync_move` 广播给双方,确保两端棋盘完全一致(防作弊、防不同步)。
- 专用服务器模式下服务器不参与下棋;局域网主机模式下主机既是服务器也是黑棋玩家。
- 命令行参数 `--server`(可加 `--port=7000`)启动无头服务器。

## 如何运行

**专用服务器(推荐):** 见 [`deploy/README-dedicated-server.md`](deploy/README-dedicated-server.md)。**日常更新推荐 Git:** 见 [`deploy/README-git-deploy.md`](deploy/README-git-deploy.md)。简述:

1. 云服务器首次:`export GIT_REPO=你的仓库 && bash deploy/setup-server.sh`
2. 本地改完:`git push`
3. 服务器更新:`bash /opt/gomoku/deploy/update.sh`
4. 在 `config/game_config.gd` 把 `DEFAULT_SERVER_IP` 改成服务器公网 IP,导出 exe 发给朋友。

**局域网/本地测试:**

1. 用 Godot 4.7 打开项目,F5 运行。
2. 一台点「创建局域网房间」当主机(执黑),另一台填主机内网 IP、点「连接服务器开始游戏」。
3. 同机测试:`Debug → Customize Run Instances` 设 2 个实例,客户端 IP 填 `127.0.0.1`。

## 跨公网联机怎么选

- ✅ **有云服务器**:用**专用服务器模式**最省事,玩家零配置。见 [`deploy/README-dedicated-server.md`](deploy/README-dedicated-server.md)。
- ✅ **同一局域网/同一 WiFi**:用局域网主机模式,填内网 IP 即可。
- 🟡 **没服务器又想跨公网**:用 **Tailscale / ZeroTier** 等虚拟局域网,或 **frp 中转**(让家里电脑当主机):见 [`deploy/README-frp.md`](deploy/README-frp.md) / [`deploy/README-frp-windows-server.md`](deploy/README-frp-windows-server.md)。
- 🔥 注意防火墙:服务器/主机所在机器需放行游戏端口(默认 `7000/UDP`)。

## 自定义

- 棋盘大小:`board.gd` 与 `main.gd` 中的 `GRID`(默认 15)。
- 棋格像素:`board.gd` 中的 `CELL`。
- 默认端口:`net.gd` 中的 `DEFAULT_PORT`。
