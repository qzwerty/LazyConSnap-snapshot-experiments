#!/bin/bash
set -euo pipefail
DURATION=120
WORKDIR=./workdir
LOGDIR=./logs
FILE_NAME=fio_test_file
WRITE_TIME=1
READ_TIME=1
SCENARIO="mixed" # mixed|write-heavy
mkdir -p "$LOGDIR"
while [[ $# -gt 0 ]]; do
  case $1 in
    --duration) DURATION=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
if [[ ! "$SCENARIO" =~ ^(mixed|write-heavy)$ ]]; then
  echo "[ERROR] --scenario must be mixed|write-heavy"; exit 1
fi
TEST_FILE="$WORKDIR/$FILE_NAME"
if [ ! -f "$TEST_FILE" ]; then echo "[ERROR] Test file missing. Run prepare_fio_input.sh"; exit 1; fi
END=$(( $(date +%s) + DURATION ))
LOGFILE="$LOGDIR/simple_loop.log"
echo "[INFO] Simple FIO loop start duration=${DURATION}s scenario=${SCENARIO}" | tee "$LOGFILE"
ITER=0
while [ $(date +%s) -lt $END ]; do
  ITER=$((ITER+1))
  if [ "$SCENARIO" = "write-heavy" ]; then
    fio --name=sw --filename="$TEST_FILE" --rw=randwrite --bs=4k --iodepth=64 --ioengine=libaio --numjobs=1 --time_based --runtime=$WRITE_TIME --group_reporting > /dev/null 2>&1 || true
  else
    fio --name=sw --filename="$TEST_FILE" --rw=randwrite --bs=4k --iodepth=32 --ioengine=libaio --numjobs=1 --time_based --runtime=$WRITE_TIME --group_reporting > /dev/null 2>&1 || true
    fio --name=sr --filename="$TEST_FILE" --rw=randread  --bs=4k --iodepth=32 --ioengine=libaio --numjobs=1 --time_based --runtime=$READ_TIME  --group_reporting > /dev/null 2>&1 || true
  fi
  echo "$(date +%H:%M:%S) iter=$ITER" >> "$LOGFILE"
  size_mb=$(du -sm "$LOGDIR" | awk '{print $1}')
  if [ "$size_mb" -gt 200 ]; then echo "[WARN] Logs exceed 200MB. Stopping early." | tee -a "$LOGFILE"; break; fi
  sleep 1
done
echo "[INFO] Simple FIO loop finished." | tee -a "$LOGFILE"
