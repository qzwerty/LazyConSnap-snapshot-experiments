#!/bin/bash
# 启动应用并生成负载
set -euo pipefail

WORKDIR="./workdir"
APP_NAME="demo-springboot-app"
APP_DIR="$WORKDIR/$APP_NAME"
LOGDIR="./logs"
JAVA_HEAP_MB=512
DURATION=60
ALLOC_MB_PER_CALL=4
ALLOC_CALL_QPS=10
COMPUTE_N=60000
MODE="mix" # alloc | compute | mix
PORT=0
AB_CONC=20
AB_TOTAL=1000
EXTRA_JAVA_OPTS=""

while [[ $# -gt 0 ]]; do
    case $1 in
        --heap) JAVA_HEAP_MB=$2; shift 2 ;;
        --duration) DURATION=$2; shift 2 ;;
        --alloc-mb) ALLOC_MB_PER_CALL=$2; shift 2 ;;
        --alloc-qps) ALLOC_CALL_QPS=$2; shift 2 ;;
        --compute-n) COMPUTE_N=$2; shift 2 ;;
        --mode) MODE=$2; shift 2 ;;
        --port) PORT=$2; shift 2 ;;
        --ab-conc) AB_CONC=$2; shift 2 ;;
        --ab-total) AB_TOTAL=$2; shift 2 ;;
        --java-opts) EXTRA_JAVA_OPTS=$2; shift 2 ;;
        *) echo "Unknown option $1"; exit 1 ;;
    esac
done

mkdir -p "$LOGDIR"
cd "$APP_DIR"
echo "[INFO] Building Spring Boot app..."
mvn -q -DskipTests package
JAR=$(ls target/${APP_NAME}-*.jar | head -n1)
if [ ! -f "$JAR" ]; then echo "[ERROR] Jar not found"; exit 1; fi

if [ "$PORT" -eq 0 ]; then PORT=$(( 8000 + RANDOM % 1000 )); fi
JAVA_CMD=(java -Xms${JAVA_HEAP_MB}m -Xmx${JAVA_HEAP_MB}m -XX:+UseG1GC $EXTRA_JAVA_OPTS -jar "$JAR" --server.port=$PORT)
echo "[INFO] Starting app on port $PORT heap=${JAVA_HEAP_MB}m mode=$MODE duration=${DURATION}s" | tee "$LOGDIR/run.log"
"${JAVA_CMD[@]}" > "$LOGDIR/app_stdout.log" 2>&1 &
APP_PID=$!
sleep 5
if ! kill -0 $APP_PID 2>/dev/null; then echo "[ERROR] App failed to start"; exit 1; fi

END_TIME=$(( $(date +%s) + DURATION ))
echo "[INFO] Generating workload..." | tee -a "$LOGDIR/run.log"

function do_alloc_calls(){
    curl -s "http://127.0.0.1:${PORT}/alloc?mb=${ALLOC_MB_PER_CALL}&fill=true" > /dev/null || true
}
function do_compute_calls(){
    curl -s "http://127.0.0.1:${PORT}/compute?n=${COMPUTE_N}" > /dev/null || true
}

AB_LOG="$LOGDIR/ab_summary.log"
ab -n $AB_TOTAL -c $AB_CONC "http://127.0.0.1:${PORT}/compute?n=${COMPUTE_N}" > "$AB_LOG" 2>&1 || true &

while [ $(date +%s) -lt $END_TIME ]; do
    case $MODE in
        alloc) do_alloc_calls ;;
        compute) do_compute_calls ;;
        mix) do_alloc_calls; do_compute_calls ;;
    esac
    sleep $(python3 -c "print(1.0/max(1,$ALLOC_CALL_QPS))")
done

curl -s "http://127.0.0.1:${PORT}/cacheSize" | tee "$LOGDIR/cache_size_final.txt" || true
echo "[INFO] Stopping app..." | tee -a "$LOGDIR/run.log"
kill $APP_PID 2>/dev/null || true
wait $APP_PID 2>/dev/null || true
echo "[INFO] Done. Logs in $LOGDIR" | tee -a "$LOGDIR/run.log"
