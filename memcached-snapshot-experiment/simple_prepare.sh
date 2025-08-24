#!/bin/bash
set -euo pipefail
# 极简准备脚本：启动 memcached(若未运行) 并预填充默认数据集。
# 用法：./simple_prepare.sh [keys size]
#   keys: (可选) 预填充 key 数量，默认 50000
#   size: (可选) 每个 value 字节大小，默认 512

KEYS=${1:-50000}
SIZE=${2:-512}
PORT=11211
MEM_MB=256
LOGDIR=./logs
PIDFILE="$LOGDIR/memcached_simple.pid"
mkdir -p "$LOGDIR"

echo "[INFO] 简单准备：keys=$KEYS size=$SIZE port=$PORT"

if ! command -v memcached >/dev/null 2>&1; then
  echo "[ERROR] 未安装 memcached (sudo apt-get install -y memcached)"; exit 1
fi

# 判断端口是否有监听
if ss -ltn 2>/dev/null | grep -q ":$PORT "; then
  echo "[INFO] 端口 $PORT 已有 memcached，直接预填充"
else
  # 选择用户
  RUN_USER="nobody"
  if ! id nobody &>/dev/null; then
    RUN_USER="$(whoami)"
  fi
  echo "[INFO] 启动 memcached user=$RUN_USER mem=${MEM_MB}MB port=$PORT"
  memcached -p "$PORT" -m "$MEM_MB" -u "$RUN_USER" -d -P "$PIDFILE"
  sleep 1
  if ! ss -ltn 2>/dev/null | grep -q ":$PORT "; then
    echo "[ERROR] memcached 启动失败，检查日志或权限"; exit 1
  fi
fi

echo "$PORT" > "$LOGDIR/port_used"

./prepare_memcached_input.sh --port "$PORT" --keys "$KEYS" --size "$SIZE"

echo "[INFO] 预填充完成，可执行 ./simple_run.sh"
