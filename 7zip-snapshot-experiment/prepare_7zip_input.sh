#!/bin/bash
set -euo pipefail
SIZE_MB=2048
WORKDIR="./workdir"
while [[ $# -gt 0 ]]; do
  case $1 in
    --size) SIZE_MB=$2; shift 2 ;;
    --workdir) WORKDIR=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
mkdir -p "$WORKDIR"
DATA_FILE="$WORKDIR/bigfile.img"
if [ -f "$DATA_FILE" ]; then
  echo "[INFO] File already exists: $DATA_FILE"
else
  echo "[INFO] Generating test file of size ${SIZE_MB}MB at $DATA_FILE"
  dd if=/dev/urandom of="$DATA_FILE" bs=1M count=$SIZE_MB status=progress
  echo "[INFO] Done."
fi
