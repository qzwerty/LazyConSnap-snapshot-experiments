#!/bin/bash
set -euo pipefail
echo "[INFO] Updating package index..."
sudo apt-get update -y
echo "[INFO] Installing required packages (mplayer, time, wget)..."
sudo apt-get install -y mplayer time wget
echo "[INFO] Installation complete."
echo "Now run ./prepare_mplayer_input.sh to download/prepare media files."
