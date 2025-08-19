#!/bin/bash
set -euo pipefail
echo "[INFO] Updating package index..."
sudo apt-get update -y
echo "[INFO] Installing build dependencies (gcc, make, bc, flex, bison, openssl, elfutils, etc.)..."
sudo apt-get install -y build-essential bc flex bison libssl-dev libelf-dev libncurses5-dev git ccache time
# Optional: enable ccache for faster rebuild experiments
if command -v ccache >/dev/null 2>&1; then
  echo "export PATH=/usr/lib/ccache:\$PATH" > env_ccache.sh
  echo "[INFO] Created env_ccache.sh to prepend ccache path (source it before build)."
fi
echo "[INFO] Installation complete. Run ./prepare_kernel_source.sh to fetch source."
