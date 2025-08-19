#!/bin/bash
set -euo pipefail
MEMCACHED_BIN="memcached"
MEMCACHED_PORT=11211
MEMCACHED_MEMORY_MB=256
THREADS=4
DURATION=60
QPS=50000
VALUE_SIZE=256
GET_RATIO=0.9 # remaining are sets
LOGDIR=./logs
TWEMPERF_PATH=./twemperf/src
EXTRA_TWEMPERF_ARGS=""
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
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
mkdir -p "$LOGDIR"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
MEM_LOG="$LOGDIR/memcached_${TIMESTAMP}.log"
LOAD_LOG="$LOGDIR/twemperf_${TIMESTAMP}.log"
# Start memcached
echo "[INFO] Starting memcached on port $MEMCACHED_PORT (memory=${MEMCACHED_MEMORY_MB}MB threads=${THREADS})"
$MEMCACHED_BIN -p $MEMCACHED_PORT -m $MEMCACHED_MEMORY_MB -t $THREADS -u $(whoami) -vv > "$MEM_LOG" 2>&1 &
MEM_PID=$!
sleep 2
if ! kill -0 $MEM_PID 2>/dev/null; then
  echo "[ERROR] memcached failed to start"; exit 1; fi
# Build workload distribution file for twemperf (simple ratio control)
KEYSPACE=100000
GETS=$(python3 -c "print(int(${QPS}*${GET_RATIO}))")
SETS=$(python3 -c "print(${QPS}-${GETS})")
echo "[INFO] Target QPS=$QPS (GET=${GETS}/s SET=${SETS}/s) duration=${DURATION}s"
# Twemperf doesn't directly take ratio flags; we approximate by running two instances if needed.
# Simpler: run a single twemperf with mixed trace generation using its 'mget' style; for now, use two processes.
TWEMPERF_BIN="$TWEMPERF_PATH/twemperf"
if [ ! -x "$TWEMPERF_BIN" ]; then
  echo "[ERROR] twemperf binary not found at $TWEMPERF_BIN. Run install.sh"; kill $MEM_PID; exit 1; fi
# Launch GET load
GET_LOG="$LOGDIR/twemperf_get_${TIMESTAMP}.log"
SET_LOG="$LOGDIR/twemperf_set_${TIMESTAMP}.log"
GET_RATE=$GETS
SET_RATE=$SETS
function run_twemperf() {
  local OP=$1
  local RATE=$2
  local OUT=$3
  if [ $RATE -le 0 ]; then return; fi
  /usr/bin/time -v $TWEMPERF_BIN --server=127.0.0.1:$MEMCACHED_PORT --time=${DURATION} --rate=${RATE} --value_size=${VALUE_SIZE} --pipeline=20 $EXTRA_TWEMPERF_ARGS $( [ "$OP" == "get" ] && echo --get || echo --set ) > "$OUT" 2>&1 &
}
run_twemperf get $GET_RATE "$GET_LOG"
run_twemperf set $SET_RATE "$SET_LOG"
# Monitor
echo "[INFO] Load running for ${DURATION}s..."
WAIT_SEC=$((DURATION+5))
while [ $WAIT_SEC -gt 0 ]; do sleep 5; WAIT_SEC=$((WAIT_SEC-5)); done
# Stop memcached
kill $MEM_PID 2>/dev/null || true
wait $MEM_PID 2>/dev/null || true
sync
# Summarize
python3 - <<EOF
import re,sys,glob,json
get_log='$GET_LOG';set_log='$SET_LOG'
summary={}
pattern=re.compile(r"Requests/sec:\s+(\d+)")
for name,path in [('get',get_log),('set',set_log)]:
  try:
    with open(path) as f:
      data=f.read()
    m=pattern.search(data)
    if m: summary[name]=int(m.group(1))
  except FileNotFoundError:
    pass
print('[INFO] Summary:', json.dumps(summary))
EOF
echo "[INFO] Logs saved under $LOGDIR"
