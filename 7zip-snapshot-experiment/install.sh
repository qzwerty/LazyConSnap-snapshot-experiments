#!/bin/bash
set -euo pipefail
echo "[INFO] Updating package index..."
sudo apt-get update -y
echo "[INFO] Installing required packages..."
sudo apt-get install -y p7zip-full time
echo "[INFO] Installation complete."
echo "Now run ./prepare_7zip_input.sh to create the input file."
