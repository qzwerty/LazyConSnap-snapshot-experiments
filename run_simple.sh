#!/bin/bash
set -euo pipefail
# 统一极简模式入口：
# - 按时长: 指定 --duration N 转发到 run_simple_experiment.sh
# - 按迭代: 指定 --iterations N 转发到 run_simple_iterations.sh （若该 workload 支持）
# 用法示例:
#   ./run_simple.sh 7zip --duration 120 --scenario decompress
#   ./run_simple.sh fio  --iterations 80 --scenario write-heavy
# 不能同时提供 --duration 与 --iterations（二选一）。
# workload 列表: 7zip|mplayer|memcached|mysql|kernel|springboot|fio

if [ $# -lt 1 ]; then
  echo "Usage: $0 <workload> (--duration N | --iterations N) [--scenario name]"; exit 1
fi
WORKLOAD=$1; shift
ROOT_DIR=$(cd "$(dirname "$0")" && pwd)

DURATION_FLAG=0
ITER_FLAG=0
for arg in "$@"; do
  case $arg in
    --duration) DURATION_FLAG=1 ;;
    --iterations) ITER_FLAG=1 ;;
  esac
done

if [ $DURATION_FLAG -eq 1 ] && [ $ITER_FLAG -eq 1 ]; then
  echo "[ERROR] Cannot use --duration and --iterations together."; exit 1
fi
if [ $DURATION_FLAG -eq 0 ] && [ $ITER_FLAG -eq 0 ]; then
  echo "[ERROR] Must specify one of --duration or --iterations."; exit 1
fi

USE_ITER=0
[ $ITER_FLAG -eq 1 ] && USE_ITER=1

case $WORKLOAD in
  7zip)
    if [ $USE_ITER -eq 1 ]; then
      exec "$ROOT_DIR/7zip-snapshot-experiment/run_simple_iterations.sh" "$@"
    else
      exec "$ROOT_DIR/7zip-snapshot-experiment/run_simple_experiment.sh" "$@"
    fi ;;
  mplayer)
    if [ $USE_ITER -eq 1 ]; then
      exec "$ROOT_DIR/mplayer-snapshot-experiment/run_simple_iterations.sh" "$@"
    else
      exec "$ROOT_DIR/mplayer-snapshot-experiment/run_simple_experiment.sh" "$@"
    fi ;;
  memcached)
    if [ $USE_ITER -eq 1 ]; then
      exec "$ROOT_DIR/memcached-snapshot-experiment/run_simple_iterations.sh" "$@"
    else
      exec "$ROOT_DIR/memcached-snapshot-experiment/run_simple_experiment.sh" "$@"
    fi ;;
  mysql)
    if [ $USE_ITER -eq 1 ]; then
      echo "[ERROR] mysql workload does not support iteration mode yet."; exit 1
    else
      exec "$ROOT_DIR/mysql-oltp-snapshot-experiment/run_simple_experiment.sh" "$@"
    fi ;;
  kernel)
    if [ $USE_ITER -eq 1 ]; then
      echo "[ERROR] kernel workload does not support iteration mode yet."; exit 1
    else
      exec "$ROOT_DIR/kernel-build-snapshot-experiment/run_simple_experiment.sh" "$@"
    fi ;;
  springboot)
    if [ $USE_ITER -eq 1 ]; then
      exec "$ROOT_DIR/springboot-snapshot-experiment/run_simple_iterations.sh" "$@"
    else
      exec "$ROOT_DIR/springboot-snapshot-experiment/run_simple_experiment.sh" "$@"
    fi ;;
  fio)
    if [ $USE_ITER -eq 1 ]; then
      exec "$ROOT_DIR/fio-snapshot-experiment/run_simple_iterations.sh" "$@"
    else
      exec "$ROOT_DIR/fio-snapshot-experiment/run_simple_experiment.sh" "$@"
    fi ;;
  *) echo "[ERROR] Unknown workload: $WORKLOAD"; exit 1 ;;
esac
