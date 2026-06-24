# Git 部署工作流(推荐)

以后改代码不用再手动 zip 上传,用 Git 一条命令更新服务器。

## 目录结构(代码已拆分)

```
test-lianji-boardgame/
├── main.gd                 # 客户端 UI 入口
├── board.gd                # 棋盘绘制
├── net.gd                  # 底层网络(Autoload)
├── config/game_config.gd   # 默认服务器 IP 等配置
├── game/
│   ├── gomoku_const.gd     # 常量(黑/白/棋盘大小)
│   └── gomoku_state.gd     # 纯棋局逻辑(胜负判定)
├── network/
│   └── game_session.gd     # 联机会话 + RPC(Autoload)
├── server/
│   ├── dedicated_server.gd # 专用服务器入口(无 UI)
│   └── server_main.tscn
├── utils/cmdline.gd          # 命令行参数解析
└── deploy/
    ├── setup-server.sh       # 服务器首次一键部署
    └── update.sh             # 日常 git pull + 重启
```

- **改服务器逻辑**:主要改 `network/game_session.gd`、`server/dedicated_server.gd`
- **改客户端界面**:改 `main.gd`
- **改规则/棋盘**:改 `game/` 目录

---

## 一、本地:把项目推到 Git 仓库

### 1. 初始化 Git(本地只做一次)

在项目根目录:

```powershell
git init
git add .
git commit -m "init gomoku project"
```

### 2. 创建远程仓库并推送

在 GitHub / Gitee / GitLab 新建一个**私有或公开**仓库,然后:

```powershell
git remote add origin https://github.com/你的用户名/test-lianji-boardgame.git
git branch -M main
git push -u origin main
```

> 私有仓库需要在服务器上配置 SSH Key 或 Personal Access Token,见下文。

---

## 二、云服务器:首次部署(一条脚本)

SSH 登录云服务器后:

```bash
export GIT_REPO="https://github.com/你的用户名/test-lianji-boardgame.git"
# 如果用 Gitee:
# export GIT_REPO="https://gitee.com/你的用户名/test-lianji-boardgame.git"

cd /tmp
git clone "$GIT_REPO" gomoku-tmp   # 先临时 clone 拿到 deploy 脚本
bash gomoku-tmp/deploy/setup-server.sh
```

脚本会自动:

1. 安装 git/unzip
2. 下载 Godot 到 `/opt/godot/`
3. 把项目 clone 到 `/opt/gomoku`
4. 注册 systemd 服务 `gomoku` 并启动

完成后服务器就在跑,日志:

```bash
journalctl -u gomoku -f
```

---

## 三、日常开发:本地改完 → 服务器更新

### 本地(Windows)

```powershell
git add .
git commit -m "fix: xxx"
git push
```

### 服务器(Linux)

```bash
bash /opt/gomoku/deploy/update.sh
```

就两步:`git push` + `update.sh`,不用再 zip、scp、手动 chmod。

---

## 四、私有仓库鉴权(服务器端)

### 方式 A:HTTPS + Token(简单)

1. GitHub 生成 Personal Access Token
2. 服务器 clone 时用:
   `https://<token>@github.com/你的用户名/test-lianji-boardgame.git`

### 方式 B:SSH Key(推荐)

```bash
ssh-keygen -t ed25519 -C "gomoku-server"
cat ~/.ssh/id_ed25519.pub   # 复制到 GitHub/Gitee 的 Deploy Keys
git clone git@github.com:你的用户名/test-lianji-boardgame.git /opt/gomoku
```

---

## 五、常用运维命令

```bash
# 看实时日志
journalctl -u gomoku -f

# 重启
sudo systemctl restart gomoku

# 停止
sudo systemctl stop gomoku

# 看状态
sudo systemctl status gomoku
```

---

## 六、和旧方案对比

| 旧方式 | Git 方式 |
| --- | --- |
| 本地改代码 → zip → 上传 → 解压 → chmod → 手动启动 | 本地 `git push` → 服务器 `bash deploy/update.sh` |
| 服务器逻辑混在 main.gd | 独立 `server/` + `network/game_session.gd` |
| 容易漏文件 | 仓库即完整项目 |
