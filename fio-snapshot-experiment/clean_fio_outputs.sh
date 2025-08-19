#!/bin/bash
# 清理 fio 测试文件
WORKDIR="./workdir"
FILE_NAME="fio_test_file"

echo "[INFO] Cleaning fio test file..."
rm -f "$WORKDIR/$FILE_NAME"
echo "[INFO] Done."
