#!/bin/bash
set -euo pipefail
# 按迭代次数运行的极简循环：用于测试固定工作量完成所需时间与潜在降速。
# 迭代定义：一次完整的 decompress 或 compress 小循环。

ITERATIONS=0
SCENARIO=decompress # decompress | compress
WORKDIR=./workdir
LOGDIR=./logs
ARCHIVE_FILE="$WORKDIR/bigfile.7z"
SOURCE_IMG="$WORKDIR/bigfile.img"
TMPDIR="$WORKDIR/iter_tmp"

while [[ $# -gt 0 ]]; do
  case $1 in
    --iterations) ITERATIONS=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

if [ "$ITERATIONS" -le 0 ]; then echo "[ERROR] 必须用 --iterations <正整数>"; exit 1; fi
mkdir -p "$LOGDIR"
LOGFILE="$LOGDIR/simple_iterations.log"
START_TS=$(date +%s)
echo "[INFO] Iteration simple run start iterations=$ITERATIONS scenario=$SCENARIO start_ts=$START_TS" | tee "$LOGFILE"

case $SCENARIO in
  decompress)
    if [ ! -f "$ARCHIVE_FILE" ]; then echo "[ERROR] 缺少 $ARCHIVE_FILE (先执行压缩获取归档)" | tee -a "$LOGFILE"; exit 1; fi ;;
  compress)
    if [ ! -f "$SOURCE_IMG" ]; then echo "[ERROR] 缺少 $SOURCE_IMG (先运行 prepare_7zip_input.sh)" | tee -a "$LOGFILE"; exit 1; fi ;;
  *) echo "[ERROR] --scenario 只能是 decompress|compress" | tee -a "$LOGFILE"; exit 1 ;;
 esac

ITER=0
while [ $ITER -lt $ITERATIONS ]; do
  ITER=$((ITER+1))
  rm -rf "$TMPDIR" && mkdir -p "$TMPDIR"
  if [ "$SCENARIO" = "decompress" ]; then
    7z x "$ARCHIVE_FILE" -o"$TMPDIR" -y > /dev/null 2>&1 || true
    first_file=$(find "$TMPDIR" -type f | head -n1 || true)
    [ -n "$first_file" ] && head -c 10485760 "$first_file" > /dev/null 2>&1 || true
  else
    cp "$SOURCE_IMG" "$TMPDIR/working.img" 2>/dev/null || true
    7z a -t7z "$TMPDIR/temp.7z" "$TMPDIR/working.img" > /dev/null 2>&1 || true
    head -c 10485760 "$TMPDIR/temp.7z" > /dev/null 2>&1 || true
    rm -f "$TMPDIR/temp.7z" "$TMPDIR/working.img"
  fi
  echo "$(date +%H:%M:%S) iter=$ITER" >> "$LOGFILE"
  size_mb=$(du -sm "$LOGDIR" | awk '{print $1}')
  if [ "$size_mb" -gt 200 ]; then
    echo "[WARN] Logs exceed 200MB. Stopping early at iter=$ITER" | tee -a "$LOGFILE"; break; fi
  sync
  rm -rf "$TMPDIR"
 done

END_TS=$(date +%s)
ELAPSED=$((END_TS-START_TS))
echo "[INFO] Finished iter=$ITER elapsed_seconds=$ELAPSED" | tee -a "$LOGFILE"
echo "[RESULT] scenario=$SCENARIO iterations_target=$ITERATIONS iterations_done=$ITER elapsed_seconds=$ELAPSED avg_sec_per_iter=$( [ $ITER -gt 0 ] && awk "BEGIN{printf \"%.4f\",$ELAPSED/$ITER}" || echo 0 )" | tee -a "$LOGFILE"
