#!/bin/bash
set -euo pipefail
# 统一 prepare 接口：根据实验对象调用子目录 prepare 脚本
# 用法示例:
#   ./prepare.sh 7zip [args...]
#   ./prepare.sh mysql

if [ $# -lt 1 ]; then
  echo "Usage: $0 <workload> [extra-args...]"; exit 1
fi
WORKLOAD=$1; shift || true
ROOT_DIR=$(cd "$(dirname "$0")" && pwd)

case $WORKLOAD in
  7zip)
    exec "$ROOT_DIR/7zip-snapshot-experiment/prepare_7zip_input.sh" "$@" ;;
  mplayer)
    exec "$ROOT_DIR/mplayer-snapshot-experiment/prepare_mplayer_input.sh" "$@" ;;
  memcached)
    exec "$ROOT_DIR/memcached-snapshot-experiment/prepare_memcached_input.sh" "$@" ;;
  mysql)
    exec "$ROOT_DIR/mysql-oltp-snapshot-experiment/prepare_mysql_oltp.sh" "$@" ;;
  kernel)
    exec "$ROOT_DIR/kernel-build-snapshot-experiment/prepare_kernel_source.sh" "$@" ;;
  springboot)
    exec "$ROOT_DIR/springboot-snapshot-experiment/prepare_app.sh" "$@" ;;
  fio)
    exec "$ROOT_DIR/fio-snapshot-experiment/prepare_fio_input.sh" "$@" ;;
  *) echo "[ERROR] Unknown workload: $WORKLOAD"; exit 1 ;;
 esac
