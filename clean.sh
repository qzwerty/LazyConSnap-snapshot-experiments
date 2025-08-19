#!/bin/bash
set -euo pipefail
# 统一清理接口：根据 workload 调用对应 clean 脚本
# 用法: ./clean.sh <workload> [--deep]

if [ $# -lt 1 ]; then
  echo "Usage: $0 <workload> [--deep]"; exit 1
fi
WORKLOAD=$1; shift || true
ROOT_DIR=$(cd "$(dirname "$0")" && pwd)

case $WORKLOAD in
  7zip)
    exec "$ROOT_DIR/7zip-snapshot-experiment/clean_7zip_outputs.sh" "$@" ;;
  mplayer)
    exec "$ROOT_DIR/mplayer-snapshot-experiment/clean_mplayer_outputs.sh" "$@" ;;
  memcached)
    exec "$ROOT_DIR/memcached-snapshot-experiment/clean_memcached_outputs.sh" "$@" ;;
  mysql)
    exec "$ROOT_DIR/mysql-oltp-snapshot-experiment/clean_mysql_oltp_outputs.sh" "$@" ;;
  kernel)
    exec "$ROOT_DIR/kernel-build-snapshot-experiment/clean_kernel_build_outputs.sh" "$@" ;;
  springboot)
    exec "$ROOT_DIR/springboot-snapshot-experiment/clean_experiment.sh" "$@" ;;
  fio)
    exec "$ROOT_DIR/fio-snapshot-experiment/clean_fio_outputs.sh" "$@" ;;
  *) echo "[ERROR] Unknown workload: $WORKLOAD"; exit 1 ;;
 esac
