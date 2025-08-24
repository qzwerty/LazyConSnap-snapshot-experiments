#!/bin/bash
set -euo pipefail
# mplayer 按迭代次数极简循环：一次迭代 = 对播放列表中的首个文件执行一次 decode 或 read。

ITERATIONS=0
SCENARIO=decode # decode | read
WORKDIR=./workdir
LOGDIR=./logs
PLAYLIST="$WORKDIR/playlist.txt"

while [[ $# -gt 0 ]]; do
  case $1 in
    --iterations) ITERATIONS=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

if [ "$ITERATIONS" -le 0 ]; then echo "[ERROR] 需要 --iterations <正整数>"; exit 1; fi
if [ ! -f "$PLAYLIST" ]; then echo "[ERROR] 缺少播放列表 (先运行 prepare_mplayer_input.sh)"; exit 1; fi
mapfile -t FILES < <(grep -v '^#' "$PLAYLIST" | head -n 1 | xargs -I{} echo "$WORKDIR/media/{}")
if [ ${#FILES[@]} -eq 0 ]; then echo "[ERROR] 播放列表为空"; exit 1; fi

mkdir -p "$LOGDIR"
LOGFILE="$LOGDIR/simple_iterations.log"
START_TS=$(date +%s)
echo "[INFO] mplayer iteration simple run start scenario=$SCENARIO iterations=$ITERATIONS" | tee "$LOGFILE"

ITER=0
TARGET_FILE="${FILES[0]}"
while [ $ITER -lt $ITERATIONS ]; do
  ITER=$((ITER+1))
  if [ "$SCENARIO" = "decode" ]; then
    mplayer -quiet -benchmark -vo null -nolirc -noconsolecontrols "$TARGET_FILE" > /dev/null 2>&1 || true
  elif [ "$SCENARIO" = "read" ]; then
    head -c 10485760 "$TARGET_FILE" > /dev/null 2>&1 || true
  else
    echo "[ERROR] --scenario 必须是 decode|read" | tee -a "$LOGFILE"; break
  fi
  echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null 2>&1 || true
  echo "$(date +%H:%M:%S) iter=$ITER" >> "$LOGFILE"
  size_mb=$(du -sm "$LOGDIR" | awk '{print $1}')
  if [ "$size_mb" -gt 200 ]; then echo "[WARN] Logs exceed 200MB. Stop early at iter=$ITER" | tee -a "$LOGFILE"; break; fi
 done
END_TS=$(date +%s)
ELAPSED=$((END_TS-START_TS))
echo "[INFO] Finished iter=$ITER elapsed_seconds=$ELAPSED" | tee -a "$LOGFILE"
echo "[RESULT] scenario=$SCENARIO iterations_target=$ITERATIONS iterations_done=$ITER elapsed_seconds=$ELAPSED avg_sec_per_iter=$( [ $ITER -gt 0 ] && awk "BEGIN{printf \"%.4f\",$ELAPSED/$ITER}" || echo 0 )" | tee -a "$LOGFILE"
