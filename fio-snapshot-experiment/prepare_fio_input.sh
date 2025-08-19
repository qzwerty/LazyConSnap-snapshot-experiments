#!/bin/bash
# 生成 fio 测试文件
set -euo pipefail

WORKDIR="./workdir"
FILE_SIZE=1024   # MB
FILE_NAME="fio_test_file"

while [[ $# -gt 0 ]]; do
  case $1 in
    --size) FILE_SIZE=$2; shift 2 ;;
    --workdir) WORKDIR=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

mkdir -p "$WORKDIR"
TEST_FILE="$WORKDIR/$FILE_NAME"

if [ -f "$TEST_FILE" ]; then
  echo "[INFO] Test file already exists: $TEST_FILE"
else
  echo "[INFO] Generating test file of size ${FILE_SIZE}MB at $TEST_FILE"
  dd if=/dev/zero of="$TEST_FILE" bs=1M count=$FILE_SIZE status=progress
  echo "[INFO] Done."
fi
