#!/bin/bash
set -euo pipefail
# 统一极简模式入口：指定 workload + duration + scenario 转发到子目录 run_simple_experiment.sh
# 用法:
#   ./run_simple.sh <workload> --duration 120 [--scenario X] [--extra...]
# workload 列表: 7zip|mplayer|memcached|mysql|kernel|springboot|fio

if [ $# -lt 1 ]; then
  echo "Usage: $0 <workload> [--duration N] [--scenario name]"; exit 1
fi
WORKLOAD=$1; shift
ROOT_DIR=$(cd "$(dirname "$0")" && pwd)

case $WORKLOAD in
  7zip)
    exec "$ROOT_DIR/7zip-snapshot-experiment/run_simple_experiment.sh" "$@" ;;
  mplayer)
    exec "$ROOT_DIR/mplayer-snapshot-experiment/run_simple_experiment.sh" "$@" ;;
  memcached)
    exec "$ROOT_DIR/memcached-snapshot-experiment/run_simple_experiment.sh" "$@" ;;
  mysql)
    exec "$ROOT_DIR/mysql-oltp-snapshot-experiment/run_simple_experiment.sh" "$@" ;;
  kernel)
    exec "$ROOT_DIR/kernel-build-snapshot-experiment/run_simple_experiment.sh" "$@" ;;
  springboot)
    exec "$ROOT_DIR/springboot-snapshot-experiment/run_simple_experiment.sh" "$@" ;;
  fio)
    exec "$ROOT_DIR/fio-snapshot-experiment/run_simple_experiment.sh" "$@" ;;
  *) echo "[ERROR] Unknown workload: $WORKLOAD"; exit 1 ;;
 esac
