#!/bin/bash
# 停止 Tomcat 并清理工作目录
set -euo pipefail

WORKDIR="./workdir"
TOMCAT_DIR="/opt/tomcat/latest"
APP_NAME="demo-springboot-app"

echo "[INFO] Stopping Tomcat..."
$TOMCAT_DIR/bin/shutdown.sh || true
sleep 3

echo "[INFO] Cleaning deployed app..."
rm -rf "$TOMCAT_DIR/webapps/$APP_NAME.war" "$WORKDIR/$APP_NAME"
echo "[INFO] Done."
