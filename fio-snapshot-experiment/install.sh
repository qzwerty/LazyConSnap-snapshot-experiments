#!/bin/bash
# 安装 fio
set -euo pipefail

echo "[INFO] Updating package index..."
sudo apt-get update -y

echo "[INFO] Installing fio..."
sudo apt-get install -y fio

echo "[INFO] Installation complete."
