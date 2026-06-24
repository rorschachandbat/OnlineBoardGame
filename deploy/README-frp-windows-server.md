# 在【Windows 云服务器】上部署 frp 中转(跨公网联机)

适用于云服务器是 **Windows Server / Windows** 系统的情况。游戏代码完全不用改,
Windows VPS 只负责把"客户端 → VPS"的 UDP 流量转发给主机。

> 关键点:Godot 的 `ENetMultiplayerPeer` 走 **UDP**,frp 的 proxy 必须是 `type = "udp"`。
> 本目录的 `frps.toml` / `frpc.toml` 已配好,照着填值即可。

---

## 0. 在云控制台放行端口(最容易漏的一步)

Windows 服务器同时有"云厂商安全组"和"系统自带防火墙",**两层都要放行**:

云厂商控制台(阿里云/腾讯云的安全组)放行下列规则。
全部是 **入站(Inbound)** 方向、**IPv4**、源地址 `0.0.0.0/0`(允许任意来源);出站默认放行不用配。

| 端口 | 协议 | 方向 | IP 版本 | 源地址 | 用途 |
| --- | --- | --- | --- | --- | --- |
| 7100 | TCP | 入站 | IPv4 | 0.0.0.0/0 | frp 控制端口(frpc 连 frps) |
| 7000 | **UDP** | 入站 | IPv4 | 0.0.0.0/0 | 游戏转发端口(客户端连这个) ← 一定选 UDP |
| 7500 | TCP | 入站 | IPv4 | 0.0.0.0/0 | 可选,frp Web 管理面板 |
| 3389 | TCP | 入站 | IPv4 | 0.0.0.0/0 | 远程桌面(通常默认已开,用来连服务器) |

> 为什么是入站:frpc 和客户端都是"主动连到 VPS",VPS 是被连的一方。
> 为什么是 IPv4:玩家和 frpc 连的都是 VPS 的公网 IPv4。安全靠 frp 的 token 鉴权,所以源地址放开没问题。

---

## 1. 远程登录 Windows 服务器

本机按 `Win + R` 输入 `mstsc`,填服务器公网 IP,用云厂商给的管理员账号密码连入远程桌面。

---

## 2. 下载 frp(Windows 版)

在服务器的浏览器打开 frp 发布页:
https://github.com/fatedier/frp/releases

下载 **`frp_X.Y.Z_windows_amd64.zip`**,解压到固定目录,例如 `C:\frp\`。

> 服务器上访问 GitHub 慢的话,可以先在本机下载好,再通过远程桌面把文件复制粘贴过去。

---

## 3. 放置并修改服务端配置

把本项目 `deploy/frps.toml` 复制到 `C:\frp\frps.toml`,用记事本打开改两处:

- `auth.token`:改成你自己的随机字符串(主机端 frpc 要填一致的值)
- `webServer.password`:面板密码(若不用面板可删掉 webServer 那几行)

---

## 4. 配置 Windows 防火墙(系统层)

以**管理员身份**打开 PowerShell,执行(放行入站端口):

```powershell
New-NetFirewallRule -DisplayName "frp-control-7100" -Direction Inbound -Protocol TCP -LocalPort 7100 -Action Allow
New-NetFirewallRule -DisplayName "frp-game-7000-udp" -Direction Inbound -Protocol UDP -LocalPort 7000 -Action Allow
New-NetFirewallRule -DisplayName "frp-dashboard-7500" -Direction Inbound -Protocol TCP -LocalPort 7500 -Action Allow
```

---

## 5. 先手动跑一次,确认能起来

管理员 PowerShell 进入目录运行:

```powershell
cd C:\frp
.\frps.exe -c .\frps.toml
```

看到 `frps started successfully` 就说明正常。可以浏览器访问
`http://VPS公网IP:7500`(账号 admin / 你设的密码)看面板。

确认无误后按 `Ctrl + C` 停掉,下一步做成开机自启的服务。

---

## 6. 让 frps 开机自启、后台常驻(任选一种)

### 方式 A:用 NSSM 注册成 Windows 服务(推荐,最稳)

1. 下载 NSSM:https://nssm.cc/download ,解压取 `win64\nssm.exe`,放到 `C:\frp\`。
2. 管理员 PowerShell 执行:

```powershell
cd C:\frp
.\nssm.exe install frps "C:\frp\frps.exe" "-c" "C:\frp\frps.toml"
.\nssm.exe set frps AppDirectory "C:\frp"
.\nssm.exe set frps Start SERVICE_AUTO_START
.\nssm.exe start frps
```

管理服务:

```powershell
.\nssm.exe status frps     # 查看状态
.\nssm.exe restart frps    # 重启
.\nssm.exe stop frps       # 停止
.\nssm.exe remove frps confirm   # 卸载服务
```

### 方式 B:用任务计划程序(不想装 NSSM 时)

```powershell
$action  = New-ScheduledTaskAction -Execute "C:\frp\frps.exe" -Argument "-c C:\frp\frps.toml" -WorkingDirectory "C:\frp"
$trigger = New-ScheduledTaskTrigger -AtStartup
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
Register-ScheduledTask -TaskName "frps" -Action $action -Trigger $trigger -Principal $principal
Start-ScheduledTask -TaskName "frps"
```

> 任务计划方式不会有可见窗口,在后台运行。查看是否运行:任务管理器里找 `frps.exe` 进程。

---

## 7. 主机玩家端(frpc)

这一步和服务器是不是 Windows 无关,照常做即可(详见 `deploy/README-frp.md` 第 2 步):

1. 主机电脑下载 frp Windows 版,复制本项目 `deploy/frpc.toml`,改:
   - `serverAddr` = 你的 **Windows VPS 公网 IP**
   - `auth.token` = 与服务器 frps.toml 一致
   - 端口保持 7000
2. 先在 Godot 里点 **"创建房间"**,再运行:

```powershell
.\frpc.exe -c .\frpc.toml
```

看到 `start proxy success` 即成功。

---

## 8. 客户端玩家连接

对方在游戏 **"加入房间"** 里填:

- 主机 IP = **Windows VPS 的公网 IP**
- 端口 = **7000**

---

## 启动顺序小结

1. Windows 服务器上 `frps`(服务/任务计划)开机自启常驻。
2. 主机:先在游戏点"创建房间" → 再启动 `frpc.exe`。
3. 客户端:游戏里填 `VPS公网IP:7000` 加入。

---

## 常见问题

- **连不上**:先查两层防火墙(云安全组 + Windows 防火墙)是否都放行了 `7000/UDP`,以及 frp 是否用的 `udp` 而不是 `tcp`。
- **token mismatch**:frps 和 frpc 的 `auth.token` 不一致。
- **服务起不来**:用 `.\frps.exe -c .\frps.toml` 手动跑一次看报错;NSSM 服务的日志可在 `nssm edit frps` 的 I/O 选项里配置输出到文件。
- **服务器重启后失效**:确认用的是 NSSM 服务(SERVICE_AUTO_START)或任务计划(AtStartup),而不是手动开的窗口。
