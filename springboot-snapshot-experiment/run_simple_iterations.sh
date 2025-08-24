#!/bin/bash
set -euo pipefail
# SpringBoot 按迭代次数极简循环：一次迭代 = alloc/compute/mix 的一轮调用序列。

WORKDIR="./workdir"
APP_NAME="demo-springboot-app"
APP_DIR="$WORKDIR/$APP_NAME"
ROOT_DIR="$(pwd)"
LOGDIR="$ROOT_DIR/logs"
SCENARIO=mix # alloc|compute|mix
JAVA_HEAP_MB=512
PORT=0
ITERATIONS=0
SLEEP=1

while [[ $# -gt 0 ]]; do
  case $1 in
    --iterations) ITERATIONS=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    --heap) JAVA_HEAP_MB=$2; shift 2 ;;
    --port) PORT=$2; shift 2 ;;
    --sleep) SLEEP=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

if [ "$ITERATIONS" -le 0 ]; then echo "[ERROR] 需要 --iterations <正整数>"; exit 1; fi
mkdir -p "$LOGDIR"
cd "$APP_DIR" || { echo "[ERROR] 缺少应用目录 (先 ./prepare_app.sh)"; exit 1; }
if [ ! -f pom.xml ]; then echo "[ERROR] 未找到 pom.xml (先 ./prepare_app.sh)"; exit 1; fi
mvn -q -DskipTests package
JAR=$(ls target/${APP_NAME}-*.jar | head -n1)
[ -f "$JAR" ] || { echo "[ERROR] 构建失败"; exit 1; }
if [ "$PORT" -eq 0 ]; then PORT=$(( 8200 + RANDOM % 500 )); fi
JAVA_CMD=(java -Xms${JAVA_HEAP_MB}m -Xmx${JAVA_HEAP_MB}m -XX:+UseG1GC -jar "$JAR" --server.port=$PORT)
"${JAVA_CMD[@]}" > "$LOGDIR/app_stdout_iter.log" 2>&1 &
APP_PID=$!
echo "[INFO] 等待应用启动 (PID=$APP_PID, port=$PORT)" | tee "$LOGDIR/simple_iterations.log"
READY=0
for i in {1..40}; do
  if ! kill -0 $APP_PID 2>/dev/null; then echo "[ERROR] JVM 退出" | tee -a "$LOGDIR/simple_iterations.log"; exit 1; fi
  if curl -s --max-time 1 "http://127.0.0.1:${PORT}/cacheSize" >/dev/null 2>&1; then READY=1; break; fi
  if grep -q "Started DemoApplication" "$LOGDIR/app_stdout_iter.log" 2>/dev/null; then READY=1; break; fi
  sleep 0.6
done
if [ $READY -ne 1 ]; then echo "[ERROR] 启动超时" | tee -a "$LOGDIR/simple_iterations.log"; kill $APP_PID 2>/dev/null || true; exit 1; fi

LOGFILE="$LOGDIR/simple_iterations.log"
if [[ ! "$SCENARIO" =~ ^(alloc|compute|mix)$ ]]; then echo "[ERROR] --scenario 只能 alloc|compute|mix"; kill $APP_PID 2>/dev/null || true; exit 1; fi
echo "[INFO] SpringBoot iteration simple run start iterations=$ITERATIONS scenario=$SCENARIO heap=${JAVA_HEAP_MB}m" | tee -a "$LOGFILE"

STEP_ALLOC=4
STEP_MUTATE=2
ITER=0
START_TS=$(date +%s)
while [ $ITER -lt $ITERATIONS ]; do
  ITER=$((ITER+1))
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
  [ "$SLEEP" -gt 0 ] && sleep "$SLEEP"
  cs=$(curl -s "http://127.0.0.1:${PORT}/cacheSize" || echo 0)
  echo "$(date +%H:%M:%S) iter=$ITER cache_entries=$cs" >> "$LOGFILE"
  total_log_mb=$(du -sm "$LOGDIR" | awk '{print $1}')
  if [ "$total_log_mb" -gt 200 ]; then
    echo "[WARN] Logs >200MB early stop at iter=$ITER" | tee -a "$LOGFILE"; break
  fi
done
END_TS=$(date +%s)
ELAPSED=$((END_TS-START_TS))
kill $APP_PID 2>/dev/null || true
wait $APP_PID 2>/dev/null || true
echo "[INFO] Finished iter=$ITER elapsed_seconds=$ELAPSED" | tee -a "$LOGFILE"
echo "[RESULT] scenario=$SCENARIO iterations_target=$ITERATIONS iterations_done=$ITER elapsed_seconds=$ELAPSED avg_sec_per_iter=$( [ $ITER -gt 0 ] && awk "BEGIN{printf \"%.4f\",$ELAPSED/$ITER}" || echo 0 )" | tee -a "$LOGFILE"
