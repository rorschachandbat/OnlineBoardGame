#!/usr/bin/env bash
# 云服务器日常更新: git pull + 重启游戏服务。
# 用法(在项目目录或任意位置):
#   bash deploy/update.sh
# 或指定目录:
#   INSTALL_DIR=/opt/gomoku bash deploy/update.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${INSTALL_DIR:-$(cd "$SCRIPT_DIR/.." && pwd)}"
SERVICE_NAME="${SERVICE_NAME:-gomoku}"

echo "==> 更新代码: $INSTALL_DIR"
git -C "$INSTALL_DIR" pull --ff-only

echo "==> 重启服务: $SERVICE_NAME"
if systemctl is-active --quiet "$SERVICE_NAME"; then
	sudo systemctl restart "$SERVICE_NAME"
	sudo systemctl status "$SERVICE_NAME" --no-pager || true
else
	echo "未检测到 systemd 服务 $SERVICE_NAME,跳过重启。"
	echo "手动启动:"
	echo "  cd $INSTALL_DIR"
	echo "  ./Godot_v4.7-stable_linux.x86_64 --headless --path . -- --server"
fi

echo "更新完成。"
