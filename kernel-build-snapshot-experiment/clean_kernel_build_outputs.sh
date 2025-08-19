#!/bin/bash
LOGDIR=./logs
SRC_DIR=./workdir/linux-src
CLEAN_SRC=0
while [[ $# -gt 0 ]]; do
  case $1 in
    --deep) CLEAN_SRC=1; shift 1 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
echo "[INFO] Cleaning logs..."
rm -rf "$LOGDIR"
mkdir -p "$LOGDIR"
if [ $CLEAN_SRC -eq 1 ]; then
  echo "[INFO] Removing source directory $SRC_DIR"
  rm -rf "$SRC_DIR"
fi
echo "[INFO] Done."
