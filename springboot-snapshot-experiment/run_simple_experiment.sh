#!/bin/bash
# 简化版本：仅以 --duration 控制运行时间，内部自适应产生稳定脏页写入（分配+修改）且不无限增长。
set -euo pipefail
WORKDIR="./workdir"
APP_NAME="demo-springboot-app"
APP_DIR="$WORKDIR/$APP_NAME"
# Use an absolute logs path so redirects still work after we cd into the app directory
ROOT_DIR="$(pwd)"
LOGDIR="$ROOT_DIR/logs"
SCENARIO="mix" # alloc|compute|mix
DURATION=120
JAVA_HEAP_MB=512
PORT=0

while [[ $# -gt 0 ]]; do
  case $1 in
  --duration) DURATION=$2; shift 2 ;;
  --scenario) SCENARIO=$2; shift 2 ;;
    --heap) JAVA_HEAP_MB=$2; shift 2 ;; # 仅在需要对比时可调, 默认即可
    --port) PORT=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

mkdir -p "$LOGDIR"
cd "$APP_DIR"
if [ ! -f pom.xml ]; then echo "[ERROR] App not prepared. Run ./prepare_app.sh"; exit 1; fi
mvn -q -DskipTests package
JAR=$(ls target/${APP_NAME}-*.jar | head -n1)
[ -f "$JAR" ] || { echo "[ERROR] Jar not built"; exit 1; }
if [ "$PORT" -eq 0 ]; then PORT=$(( 8100 + RANDOM % 500 )); fi
JAVA_CMD=(java -Xms${JAVA_HEAP_MB}m -Xmx${JAVA_HEAP_MB}m -XX:+UseG1GC -jar "$JAR" --server.port=$PORT)
"${JAVA_CMD[@]}" > "$LOGDIR/app_stdout.log" 2>&1 &
APP_PID=$!
echo "[INFO] Waiting for app (PID=$APP_PID) to become ready on port $PORT ..." | tee -a "$LOGDIR/simple_run.log"
READY=0
# Up to ~24s (40 * 0.6) with log-based fallback detection
for i in {1..40}; do
  if ! kill -0 $APP_PID 2>/dev/null; then
    echo "[ERROR] JVM exited early (see $LOGDIR/app_stdout.log)" | tee -a "$LOGDIR/simple_run.log"
    exit 1
  fi
  # HTTP probe
  if curl -s --max-time 1 "http://127.0.0.1:${PORT}/cacheSize" >/dev/null 2>&1; then
    READY=1; break
  fi
  # Log-based fallback (maybe endpoint not yet mapped when first probed)
  if grep -q "Started DemoApplication" "$LOGDIR/app_stdout.log" 2>/dev/null; then
    READY=1; break
  fi
  if grep -q "Tomcat started on port (s):" "$LOGDIR/app_stdout.log" 2>/dev/null; then
    READY=1; break
  fi
  sleep 0.6
done
if [ $READY -ne 1 ]; then
  echo "[ERROR] App failed to become ready within timeout. Last 80 lines of stdout:" | tee -a "$LOGDIR/simple_run.log"
  tail -n 80 "$LOGDIR/app_stdout.log" || true
  kill $APP_PID 2>/dev/null || true
  exit 1
fi

END=$(( $(date +%s) + DURATION ))
STEP_ALLOC=4   # 每轮分配 4MB (上限内部有 MAX_ENTRIES=50)
STEP_MUTATE=2  # 修改每个条目的前 2MB 以产生脏页
SLEEP=1        # 1 秒一个周期
LOGFILE="$LOGDIR/simple_run.log"
if [[ ! "$SCENARIO" =~ ^(alloc|compute|mix)$ ]]; then
  echo "[ERROR] --scenario must be alloc|compute|mix"; kill $APP_PID 2>/dev/null || true; exit 1
fi
echo "[INFO] Simple workload start duration=${DURATION}s heap=${JAVA_HEAP_MB}m scenario=${SCENARIO}" | tee "$LOGFILE"

while [ $(date +%s) -lt $END ]; do
  case $SCENARIO in
    alloc)
      curl -s "http://127.0.0.1:${PORT}/alloc?mb=${STEP_ALLOC}&fill=true" > /dev/null || true
      curl -s -X POST "http://127.0.0.1:${PORT}/mutate?mb=${STEP_MUTATE}" > /dev/null || true
      ;;
    compute)
      curl -s "http://127.0.0.1:${PORT}/compute?n=90000" > /dev/null || true
      ;;
    mix)
      curl -s "http://127.0.0.1:${PORT}/alloc?mb=${STEP_ALLOC}&fill=true" > /dev/null || true
      curl -s -X POST "http://127.0.0.1:${PORT}/mutate?mb=${STEP_MUTATE}" > /dev/null || true
      curl -s "http://127.0.0.1:${PORT}/compute?n=30000" > /dev/null || true
      ;;
  esac
  sleep $SLEEP
  # 周期性记录缓存大小
  cs=$(curl -s "http://127.0.0.1:${PORT}/cacheSize" || echo 0)
  echo "$(date +%H:%M:%S) cache_entries=$cs" >> "$LOGFILE"
  # 磁盘安全：检查日志总大小 >200MB 则停止
  total_log_mb=$(du -sm "$LOGDIR" | awk '{print $1}')
  if [ "$total_log_mb" -gt 200 ]; then
     echo "[WARN] Logs exceeded 200MB, stopping early to protect disk." | tee -a "$LOGFILE"
     break
  fi
done

kill $APP_PID 2>/dev/null || true
wait $APP_PID 2>/dev/null || true

echo "[INFO] Simple workload finished. Logs in $LOGDIR" | tee -a "$LOGFILE"
