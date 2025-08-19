#!/bin/bash
set -euo pipefail
KERNEL_VERSION="v6.1"
SRC_DIR=./workdir/linux-src
DEPTH_SHALLOW=1
while [[ $# -gt 0 ]]; do
  case $1 in
    --version) KERNEL_VERSION=$2; shift 2 ;;
    --dir) SRC_DIR=$2; shift 2 ;;
    --no-shallow) DEPTH_SHALLOW=0; shift 1 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
if [ -d "$SRC_DIR/.git" ]; then
  echo "[INFO] Kernel source already exists at $SRC_DIR"
else
  mkdir -p "$SRC_DIR"
  if [ $DEPTH_SHALLOW -eq 1 ]; then
    echo "[INFO] Cloning Linux kernel (shallow) version $KERNEL_VERSION ..."
    git clone --depth 1 --branch "$KERNEL_VERSION" https://github.com/torvalds/linux.git "$SRC_DIR"
  else
    echo "[INFO] Cloning full Linux kernel repo version $KERNEL_VERSION ..."
    git clone --branch "$KERNEL_VERSION" https://github.com/torvalds/linux.git "$SRC_DIR"
  fi
fi
pushd "$SRC_DIR" >/dev/null
echo "[INFO] Preparing default config..."
make defconfig >/dev/null
# Record baseline file list size
find . -type f | wc -l > ../file_count.txt
echo "[INFO] Source files count saved to workdir/file_count.txt"
popd >/dev/null
echo "[INFO] Preparation done."
