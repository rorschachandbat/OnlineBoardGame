#!/usr/bin/env bash
# 云服务器首次部署脚本(Linux)。
# 用法:
#   export GIT_REPO="https://github.com/你的用户名/test-lianji-boardgame.git"
#   bash deploy/setup-server.sh
#
# 完成后日常更新只需: bash deploy/update.sh

set -euo pipefail

GIT_REPO="${GIT_REPO:-}"
INSTALL_DIR="${INSTALL_DIR:-/opt/gomoku}"
GODOT_BIN="${GODOT_BIN:-/opt/godot/Godot_v4.7-stable_linux.x86_64}"
GAME_PORT="${GAME_PORT:-7000}"
SERVICE_NAME="${SERVICE_NAME:-gomoku}"

if [[ -z "$GIT_REPO" ]]; then
	echo "请先设置 Git 仓库地址,例如:"
	echo '  export GIT_REPO="https://github.com/你的用户名/test-lianji-boardgame.git"'
	exit 1
fi

echo "==> 安装依赖(git/unzip)..."
if command -v apt-get >/dev/null 2>&1; then
	sudo apt-get update -y
	sudo apt-get install -y git unzip curl
fi

echo "==> 下载 Godot 4.7 Linux 版..."
sudo mkdir -p /opt/godot
if [[ ! -x "$GODOT_BIN" ]]; then
	cd /tmp
	curl -L -o godot.zip \
		"https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_linux.x86_64.zip"
	unzip -o godot.zip
	sudo mv Godot_v4.7-stable_linux.x86_64 "$GODOT_BIN"
	sudo chmod +x "$GODOT_BIN"
	rm -f godot.zip
fi

echo "==> 克隆/更新项目到 $INSTALL_DIR ..."
sudo mkdir -p "$(dirname "$INSTALL_DIR")"
if [[ -d "$INSTALL_DIR/.git" ]]; then
	sudo git -C "$INSTALL_DIR" pull --ff-only
else
	sudo git clone "$GIT_REPO" "$INSTALL_DIR"
fi

echo "==> 注册 systemd 服务..."
sudo tee "/etc/systemd/system/${SERVICE_NAME}.service" >/dev/null <<EOF
[Unit]
Description=Gomoku dedicated server
After=network.target

[Service]
WorkingDirectory=${INSTALL_DIR}
ExecStart=${GODOT_BIN} --headless --path ${INSTALL_DIR} -- --server --port=${GAME_PORT}
Restart=on-failure
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now "$SERVICE_NAME"
sudo systemctl status "$SERVICE_NAME" --no-pager || true

echo ""
echo "部署完成!"
echo "  项目目录: $INSTALL_DIR"
echo "  服务名:   $SERVICE_NAME"
echo "  端口:     $GAME_PORT/UDP (请在云安全组放行)"
echo ""
echo "常用命令:"
echo "  查看日志: journalctl -u $SERVICE_NAME -f"
echo "  重启服务: sudo systemctl restart $SERVICE_NAME"
echo "  更新代码: bash $INSTALL_DIR/deploy/update.sh"
