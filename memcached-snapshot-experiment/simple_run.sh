#!/bin/bash
set -euo pipefail
# 极简运行脚本：复用 simple_prepare 阶段 memcached，执行简单场景
# 用法：./simple_run.sh [write|read] [duration]
#   第1参数：场景 (write 或 read)，默认 write
#   第2参数：持续秒数，默认 180

SCENE=${1:-write}
DUR=${2:-180}
PORT_FILE=./logs/port_used
if [ ! -f "$PORT_FILE" ]; then
  echo "[WARN] 未找到 $PORT_FILE，默认使用 11211"; PORT=11211
else
  PORT=$(head -n1 "$PORT_FILE")
fi

case "$SCENE" in
  write) SCENARIO=write-heavy ;;
  read)  SCENARIO=read-heavy ;;
  *) echo "[ERROR] 场景必须是 write 或 read"; exit 1 ;;
 esac

echo "[INFO] 简单运行：scenario=$SCENARIO duration=${DUR}s port=$PORT"
./run_simple_experiment.sh --scenario "$SCENARIO" --duration "$DUR" --port "$PORT" --reuse-existing --no-port-fallback

echo "[INFO] 完成，日志目录：logs/"
