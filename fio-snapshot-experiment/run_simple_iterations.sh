#!/bin/bash
set -euo pipefail
# FIO 按迭代次数极简循环：一次迭代 = (mixed: 写1s+读1s) 或 (write-heavy: 写1s)。

ITERATIONS=0
SCENARIO=mixed # mixed|write-heavy
WORKDIR=./workdir
LOGDIR=./logs
FILE_NAME=fio_test_file
WRITE_TIME=1
READ_TIME=1

while [[ $# -gt 0 ]]; do
  case $1 in
    --iterations) ITERATIONS=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

if [ "$ITERATIONS" -le 0 ]; then echo "[ERROR] 必须指定 --iterations <正整数>"; exit 1; fi
if [[ ! "$SCENARIO" =~ ^(mixed|write-heavy)$ ]]; then echo "[ERROR] --scenario 必须是 mixed|write-heavy"; exit 1; fi

mkdir -p "$LOGDIR"
TEST_FILE="$WORKDIR/$FILE_NAME"
if [ ! -f "$TEST_FILE" ]; then echo "[ERROR] 缺少测试文件 (先运行 prepare_fio_input.sh)"; exit 1; fi

LOGFILE="$LOGDIR/simple_iterations.log"
START_TS=$(date +%s)
echo "[INFO] FIO iteration simple run start iterations=$ITERATIONS scenario=$SCENARIO" | tee "$LOGFILE"

ITER=0
while [ $ITER -lt $ITERATIONS ]; do
  ITER=$((ITER+1))
  if [ "$SCENARIO" = "write-heavy" ]; then
    fio --name=sw --filename="$TEST_FILE" --rw=randwrite --bs=4k --iodepth=64 --ioengine=libaio --numjobs=1 --time_based --runtime=$WRITE_TIME --group_reporting > /dev/null 2>&1 || true
  else
    fio --name=sw --filename="$TEST_FILE" --rw=randwrite --bs=4k --iodepth=32 --ioengine=libaio --numjobs=1 --time_based --runtime=$WRITE_TIME --group_reporting > /dev/null 2>&1 || true
    fio --name=sr --filename="$TEST_FILE" --rw=randread  --bs=4k --iodepth=32 --ioengine=libaio --numjobs=1 --time_based --runtime=$READ_TIME  --group_reporting > /dev/null 2>&1 || true
  fi
  echo "$(date +%H:%M:%S) iter=$ITER" >> "$LOGFILE"
  size_mb=$(du -sm "$LOGDIR" | awk '{print $1}')
  if [ "$size_mb" -gt 200 ]; then echo "[WARN] Logs exceed 200MB. Stopping early at iter=$ITER" | tee -a "$LOGFILE"; break; fi
 done
END_TS=$(date +%s)
ELAPSED=$((END_TS-START_TS))
echo "[INFO] Finished iter=$ITER elapsed_seconds=$ELAPSED" | tee -a "$LOGFILE"
echo "[RESULT] scenario=$SCENARIO iterations_target=$ITERATIONS iterations_done=$ITER elapsed_seconds=$ELAPSED avg_sec_per_iter=$( [ $ITER -gt 0 ] && awk "BEGIN{printf \"%.4f\",$ELAPSED/$ITER}" || echo 0 )" | tee -a "$LOGFILE"
