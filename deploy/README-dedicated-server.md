# 专用服务器部署(最傻瓜:朋友打开 exe 就能玩)

> **推荐配合 Git 部署:** 见 [`README-git-deploy.md`](README-git-deploy.md)。以后改代码只需 `git push` + `bash deploy/update.sh`,不用手动 zip 上传。

这是为"把 exe 发给别人、别人无需任何配置就能联机"准备的方案。
原理:在你**带公网 IP 的云服务器**上跑一个**无头游戏服务器**,两个玩家都只是客户端,
直接连服务器公网 IP。**不再需要 frp**(可以把之前的 frps/frpc 全停掉)。

```
玩家A(客户端) ─┐
                 ├──直连──> 云服务器:7000/UDP (godot --headless --server,权威裁判)
玩家B(客户端) ─┘
```

- 服务器自己不下棋,只负责撮合两名玩家、校验落子、广播棋盘。
- 第一个连上的玩家执黑先手,第二个执白。

---

## 一、服务器端口放行(只配这一次)

云厂商安全组 + 服务器系统防火墙,放行 **入站 / IPv4 / 源 `0.0.0.0/0`**:

| 端口 | 协议 | 用途 |
| --- | --- | --- |
| 7000 | **UDP** | 游戏端口,玩家直接连这个(一定是 UDP) |

> 你之前为 frp 开的 7000/UDP 正好可以复用;7100/7500 是 frp 的,可留可删。

---

## 二、在云服务器上启动游戏服务器(Linux 示例)

最省事的办法:把项目源码 + Godot 可执行文件传上去,直接无头运行,**不需要导出模板**。

```bash
# 1) 装个图形/字体依赖(无头也建议装,避免个别环境报错;纯逻辑其实用不到渲染)
#    Debian/Ubuntu:
sudo apt update && sudo apt install -y libfontconfig1

# 2) 下载 Godot 4.7 Linux 版(标准版,不要 mono/.NET 版)
#    注意:桌面二进制在 godot-builds 仓库,不是 godotengine/godot 源码仓库!
#    也可在官网下载页选 "Linux - x86_64":https://godotengine.org/download/archive/4.7-stable/
wget https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_linux.x86_64.zip
unzip Godot_v4.7-stable_linux.x86_64.zip
chmod +x Godot_v4.7-stable_linux.x86_64

# 3) 把整个项目文件夹上传到服务器,例如 /root/gomoku
#    (用 scp / WinSCP / 宝塔面板上传都行,要包含 project.godot、main.gd 等)

# 4) 无头启动服务器(-- 后面的 --server 是传给游戏的参数)
./Godot_v4.7-stable_linux.x86_64 --headless --path /root/gomoku -- --server
```

看到日志:

```
[服务器] 已启动,监听端口 7000(UDP),等待两名玩家连接...
```

即成功。换端口:`-- --server --port=8000`(同时记得放行对应 UDP 端口)。

### 让它后台常驻(systemd)

```bash
sudo tee /etc/systemd/system/gomoku.service >/dev/null <<'EOF'
[Unit]
Description=Gomoku dedicated server
After=network.target

[Service]
WorkingDirectory=/root
ExecStart=/root/Godot_v4.7-stable_linux.x86_64 --headless --path /root/gomoku -- --server
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now gomoku
sudo systemctl status gomoku
journalctl -u gomoku -f      # 实时看服务器日志
```

> Windows 云服务器:把上面的可执行文件换成 `Godot_v4.7-stable_win64.exe`,
> 启动命令 `.\Godot_v4.7-stable_win64.exe --headless --path C:\gomoku -- --server`,
> 用 NSSM 或任务计划做常驻(参考 `README-frp-windows-server.md` 第 6 步的做法)。

---

## 三、把服务器 IP 写进客户端,导出发给朋友

1. 打开 `config/game_config.gd`,把默认服务器 IP 改成你的公网 IP:

```gdscript
const DEFAULT_SERVER_IP := "123.45.67.89"   # ← 改成你的云服务器公网 IP
```

   这样朋友打开游戏时,服务器 IP 已自动填好,点一下按钮就连。

2. 在 Godot 编辑器导出 Windows 客户端:
   - 菜单 `Project → Export`,首次会提示下载 **Export Templates**(点 Download 自动装)。
   - Add `Windows Desktop` 预设 → `Export Project` 导出 `五子棋.exe`。
   - 把这个 exe(以及同目录生成的 `.pck`,如果有)一起发给朋友。

3. 朋友拿到后:**双击 exe → 点"连接服务器开始游戏"** 即可,无需安装、无需配置。
   两个人都这么做,先连上的执黑、后连上的执白,自动开局。

---

## 四、本地先验证一下(不用上服务器也能测)

在你自己电脑上:

1. 用编辑器以服务器模式跑一个实例(命令行):

```powershell
# 在项目目录下,用 Godot 可执行文件:
& "C:\path\to\Godot_v4.7-stable_win64.exe" --headless --path . -- --server
```

2. 再开两个游戏窗口(编辑器里运行,或导出的 exe),IP 填 `127.0.0.1`,端口 `7000`,各点"连接服务器"。
   两个窗口就能对下,验证逻辑没问题后再部署到云服务器。

> 编辑器内也可:`Debug → Customize Run Instances` 设 3 个实例,给其中一个加 `--server` 参数当服务器,另两个当客户端。

---

## 常见问题

- **连不上**:确认服务器进程在跑(`systemctl status gomoku`)、安全组+系统防火墙都放行了 `7000/UDP`、客户端 IP 填的是服务器**公网 IP**。
- **能连上但卡在"等待对手"**:需要**两个**客户端都连上才会开局。
- **改了 `DEFAULT_SERVER_IP` 不生效**:要**重新导出** exe 才会带上新 IP。
- **要不要 frp 了**:这个方案不需要 frp,二选一即可。frp 是"让家里电脑当主机"的方案,专用服务器是"云服务器当裁判"的方案,后者对玩家更省事。
