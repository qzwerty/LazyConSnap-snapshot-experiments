#!/bin/bash
set -euo pipefail

MEMCACHED_BIN="memcached"
MEMCACHED_PORT=11211          # 可省略: 若 logs/port_used 存在优先读取
MEMCACHED_MEMORY_MB=256
THREADS=4
DURATION=60
QPS=50000
VALUE_SIZE=256
GET_RATIO=0.9   # 剩余为 SET
LOGDIR=./logs
TWEMPERF_PATH=./twemperf/src
EXTRA_TWEMPERF_ARGS=""
REUSE_EXISTING=1              # 若端口已有实例默认复用，不重启
FORCE_FRESH=0                 # --fresh 强制启动新实例（会与预填充数据脱钩）

while [[ $# -gt 0 ]]; do
  case $1 in
    --port) MEMCACHED_PORT=$2; shift 2 ;;
    --mem) MEMCACHED_MEMORY_MB=$2; shift 2 ;;
    --threads) THREADS=$2; shift 2 ;;
    --duration) DURATION=$2; shift 2 ;;
    --qps) QPS=$2; shift 2 ;;
    --value) VALUE_SIZE=$2; shift 2 ;;
    --get-ratio) GET_RATIO=$2; shift 2 ;;
    --extra) EXTRA_TWEMPERF_ARGS=$2; shift 2 ;;
  --fresh) FORCE_FRESH=1; REUSE_EXISTING=0; shift ;;
  --no-reuse) REUSE_EXISTING=0; shift ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

mkdir -p "$LOGDIR"

# 若未显式传 --port 且存在 logs/port_used 则复用该端口值
if grep -qE '^[0-9]+$' "$LOGDIR/port_used" 2>/dev/null && [[ "$MEMCACHED_PORT" == 11211 ]]; then
  DETECT_PORT=$(head -n1 "$LOGDIR/port_used" 2>/dev/null || true)
  if [[ $DETECT_PORT =~ ^[0-9]+$ ]]; then
    MEMCACHED_PORT=$DETECT_PORT
    echo "[INFO] 端口自动对齐 logs/port_used -> $MEMCACHED_PORT"
  fi
fi

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
MEM_LOG="$LOGDIR/memcached_${TIMESTAMP}.log"

EXISTING_PID=""
if ss -ltn 2>/dev/null | grep -q ":$MEMCACHED_PORT "; then
  # 尝试找进程 PID (可能需要 lsof)
  EXISTING_PID=$(lsof -tiTCP:$MEMCACHED_PORT -sTCP:LISTEN 2>/dev/null | head -n1 || true)
  if [ -n "$EXISTING_PID" ]; then
    echo "[INFO] 检测到已有 memcached(pid=$EXISTING_PID) 监听 $MEMCACHED_PORT"
  else
    echo "[INFO] 检测到端口 $MEMCACHED_PORT 被占用 (未解析到PID)"
  fi
  if [ $REUSE_EXISTING -eq 1 ] && [ $FORCE_FRESH -eq 0 ]; then
    echo "[INFO] 复用模式: 不重启 memcached (保持预填充数据)"
    MEM_PID=""  # 不管理生命周期
  else
    if [ $FORCE_FRESH -eq 1 ]; then
      echo "[WARN] --fresh 指定，终止旧实例并启动新 memcached (将丢失内存数据)"
    else
      echo "[WARN] 未启用复用 (--no-reuse)，终止旧实例并启动新 memcached"
    fi
    if [ -n "$EXISTING_PID" ]; then
      kill "$EXISTING_PID" 2>/dev/null || true
      sleep 1
    fi
  fi
fi

if [ -z "${MEM_PID:-}" ]; then
  if [ $FORCE_FRESH -eq 1 ] || [ $REUSE_EXISTING -eq 0 ] || ! ss -ltn 2>/dev/null | grep -q ":$MEMCACHED_PORT "; then
    echo "[INFO] 启动 memcached (port=$MEMCACHED_PORT memory=${MEMCACHED_MEMORY_MB}MB threads=${THREADS})"
    $MEMCACHED_BIN -p $MEMCACHED_PORT -m $MEMCACHED_MEMORY_MB -t $THREADS -u "$(whoami)" -v > "$MEM_LOG" 2>&1 &
    MEM_PID=$!
    sleep 2
    if ! kill -0 $MEM_PID 2>/dev/null; then
      echo "[ERROR] memcached failed to start"
      exit 1
    fi
    echo "$MEMCACHED_PORT" > "$LOGDIR/port_used"
  else
    # 复用已有实例，写入端口文件确保对齐
    echo "$MEMCACHED_PORT" > "$LOGDIR/port_used"
  fi
fi

TWEMPERF_BIN="$TWEMPERF_PATH/twemperf"
if [ ! -x "$TWEMPERF_BIN" ]; then
  echo "[ERROR] twemperf binary not found at $TWEMPERF_BIN. Run install.sh"
  kill $MEM_PID 2>/dev/null || true
  exit 1
fi

# 计算 GET / SET 速率（四舍五入）
GETS=$(awk -v q="$QPS" -v r="$GET_RATIO" 'BEGIN{printf "%d", int(q*r+0.5)}')
SETS=$((QPS-GETS))

echo "[INFO] Target QPS=$QPS (GET=${GETS}/s SET=${SETS}/s) duration=${DURATION}s value_size=${VALUE_SIZE}"

GET_LOG="$LOGDIR/twemperf_get_${TIMESTAMP}.log"
SET_LOG="$LOGDIR/twemperf_set_${TIMESTAMP}.log"

run_twemperf () {
  local OP=$1 RATE=$2 OUT=$3
  [ "$RATE" -le 0 ] && return 0
  # twemperf 假定 --get 或 --set
  (/usr/bin/time -v "$TWEMPERF_BIN" \
      --server=127.0.0.1:$MEMCACHED_PORT \
      --time="$DURATION" \
      --rate="$RATE" \
      --value_size="$VALUE_SIZE" \
      --pipeline=20 \
      $EXTRA_TWEMPERF_ARGS \
      $( [ "$OP" = "get" ] && echo --get || echo --set ) ) >"$OUT" 2>&1 &
  echo $!
}

PID_GET=$(run_twemperf get "$GETS" "$GET_LOG" || true)
PID_SET=$(run_twemperf set "$SETS" "$SET_LOG" || true)

echo "[INFO] Load running (reuse_existing=$REUSE_EXISTING fresh=$FORCE_FRESH port=$MEMCACHED_PORT)..."
START=$(date +%s)

# 等待子进程结束（最长不超过 DURATION+10）
TIMEOUT=$((DURATION+10))
while true; do
  NOW=$(date +%s)
  ELAP=$((NOW-START))
  ALL_DONE=1
  for P in $PID_GET $PID_SET; do
    [ -z "${P:-}" ] && continue
    if kill -0 "$P" 2>/dev/null; then
      ALL_DONE=0
    fi
  done
  if [ $ALL_DONE -eq 1 ] || [ $ELAP -ge $TIMEOUT ]; then
    break
  fi
  sleep 2
done

# 清理仍存活的 twemperf
for P in $PID_GET $PID_SET; do
  if [ -n "${P:-}" ] && kill -0 "$P" 2>/dev/null; then
    kill "$P" 2>/dev/null || true
  fi
done

# 停 memcached (仅当本脚本启动)
if [ -n "${MEM_PID:-}" ]; then
  kill $MEM_PID 2>/dev/null || true
  wait $MEM_PID 2>/dev/null || true
fi

sync

# 摘要提取（兼容旧版输出）
summary_line () {
  local FILE=$1 TYPE=$2
  [ ! -f "$FILE" ] && return
  local rps
  rps=$(grep -Eo 'Requests/sec:[[:space:]]+[0-9]+' "$FILE" | awk '{print $2}' | tail -1)
  [ -n "$rps" ] && echo "$TYPE=$rps"
}

SUM_GET=$(summary_line "$GET_LOG" GET || true)
SUM_SET=$(summary_line "$SET_LOG" SET || true)

echo "[INFO] Summary: $SUM_GET $SUM_SET"
echo "[INFO] Logs: $LOGDIR"