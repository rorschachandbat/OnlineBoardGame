# 用 frp 中转跨公网联机(租最便宜 VPS,代码不改)

适合两个玩家都没有公网 IP / 在不同城市的情况。游戏逻辑完全不变(仍是主机权威),
VPS 只负责把"客户端 → VPS"的流量转发给主机,所以一台最低配 VPS 就够。

> 关键点:Godot 的 `ENetMultiplayerPeer` 是 **UDP** 协议,frp 必须用 `type = "udp"`。
> 本目录的 `frps.toml` / `frpc.toml` 已经配好,照着填值即可。
>
> 本文以 **Linux 服务器**为例;如果你的云服务器是 **Windows 系统**,请改看 [`README-frp-windows-server.md`](README-frp-windows-server.md)。

---

## 0. 准备一台 VPS

- 阿里云/腾讯云**轻量应用服务器**,或任意带**公网 IP**的云主机,最低配即可(约 ¥10–30/月)。
- 系统选 Linux(下面以 Ubuntu/Debian 为例)。
- 在云厂商控制台的**安全组/防火墙**放行以下规则。
  全部是 **入站(Inbound)** 方向、**IPv4**、源地址 `0.0.0.0/0`(允许任意来源);出站默认放行不用配。

  | 端口 | 协议 | 方向 | IP 版本 | 源地址 | 用途 |
  | --- | --- | --- | --- | --- | --- |
  | 7100 | TCP | 入站 | IPv4 | 0.0.0.0/0 | frp 控制端口 |
  | 7000 | **UDP** | 入站 | IPv4 | 0.0.0.0/0 | 游戏转发端口 ← 一定选 UDP |
  | 7500 | TCP | 入站 | IPv4 | 0.0.0.0/0 | 可选,frp Web 面板 |

  > 为什么是入站:frpc 和客户端都是"主动连到 VPS",VPS 是被连的一方。
  > 为什么是 IPv4:玩家和 frpc 连的都是 VPS 的公网 IPv4。安全靠 frp 的 token 鉴权,所以源地址放开没问题。

---

## 1. 在 VPS 上装并启动 frps(服务端)

```bash
# 下载最新版 frp(到 https://github.com/fatedier/frp/releases 找对应 linux_amd64 包)
wget https://github.com/fatedier/frp/releases/download/vX.Y.Z/frp_X.Y.Z_linux_amd64.tar.gz
tar -zxvf frp_X.Y.Z_linux_amd64.tar.gz
cd frp_X.Y.Z_linux_amd64

# 用本项目 deploy/frps.toml 覆盖默认配置(记得改 token 和面板密码)
# 然后启动:
./frps -c ./frps.toml
```

看到 `frps started successfully` 即成功。想让它后台常驻,可做成 systemd 服务:

```bash
sudo tee /etc/systemd/system/frps.service >/dev/null <<'EOF'
[Unit]
Description=frp server
After=network.target

[Service]
ExecStart=/root/frp/frps -c /root/frp/frps.toml
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now frps
sudo systemctl status frps
```

---

## 2. 在主机玩家电脑上跑 frpc(客户端)

1. 同样去 frp releases 下载 **Windows** 版(`frp_X.Y.Z_windows_amd64.zip`),解压。
2. 把本项目 `deploy/frpc.toml` 复制进去,改三处:
   - `serverAddr` = 你的 VPS 公网 IP
   - `auth.token` = 与 frps.toml 完全一致
   - `localPort` / `remotePort` = 7000(与游戏端口一致)
3. 先在 Godot 里运行游戏、点 **"创建房间"**(此时本机已在 7000 监听)。
4. 再在 frp 目录用 PowerShell 启动 frpc:

```powershell
.\frpc.exe -c .\frpc.toml
```

   看到 `start proxy success` 即成功。

---

## 3. 客户端玩家连接

对方在游戏 **"加入房间"** 里:

- 主机 IP 填:**VPS 的公网 IP**
- 端口填:**7000**(也就是 frpc.toml 里的 `remotePort`)

点"加入房间"即可对战。

---

## 启动顺序小结(很重要)

1. VPS 上 `frps` 常驻运行。
2. 主机:先在游戏点"创建房间" → 再启动 `frpc`。
3. 客户端:游戏里填 `VPS公网IP:7000` 加入。

> 若主机重开了房间(重新 create_server),frpc 一般会自动重连;
> 如果连不上,把 frpc 重启一次即可。

---

## 常见问题

- **连不上 / 一直转圈**:90% 是 frp 用了 `tcp` 而不是 `udp`,或 VPS 安全组没放行 `7000/UDP`。
- **token mismatch**:frps 和 frpc 的 `auth.token` 没写成一样。
- **想换端口**:游戏菜单端口、`frpc.toml` 的 localPort/remotePort、VPS 安全组三处保持一致即可。
- **延迟**:回合制五子棋对延迟不敏感,选个离你们近的 VPS 机房就行。
