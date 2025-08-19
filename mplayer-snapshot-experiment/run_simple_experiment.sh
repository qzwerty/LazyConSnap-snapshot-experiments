#!/bin/bash
set -euo pipefail
DURATION=120
SCENARIO=decode # decode | read
WORKDIR=./workdir
LOGDIR=./logs
PLAYLIST="$WORKDIR/playlist.txt"
mkdir -p "$LOGDIR"
while [[ $# -gt 0 ]]; do
  case $1 in
    --duration) DURATION=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
if [ ! -f "$PLAYLIST" ]; then echo "[ERROR] Missing playlist. Run prepare_mplayer_input.sh"; exit 1; fi
MAPFILE=( $(grep -v '^#' "$PLAYLIST" | xargs -I{} echo "$WORKDIR/media/{}") )
if [ ${#MAPFILE[@]} -eq 0 ]; then echo "[ERROR] No media files"; exit 1; fi
END=$(( $(date +%s) + DURATION ))
LOGFILE="$LOGDIR/simple_loop.log"
echo "[INFO] Simple mplayer loop start duration=${DURATION}s scenario=$SCENARIO" | tee "$LOGFILE"
ITER=0
while [ $(date +%s) -lt $END ]; do
  ITER=$((ITER+1))
  for f in "${MAPFILE[@]}"; do
    if [ "$SCENARIO" = "decode" ]; then
      mplayer -quiet -benchmark -vo null -nolirc -noconsolecontrols "$f" > /dev/null 2>&1 || true
    elif [ "$SCENARIO" = "read" ]; then
      head -c 10485760 "$f" > /dev/null 2>&1 || true
    else
      echo "[ERROR] Unknown scenario $SCENARIO" | tee -a "$LOGFILE"; break
    fi
  done
  echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null 2>&1 || true
  echo "$(date +%H:%M:%S) iter=$ITER" >> "$LOGFILE"
  size_mb=$(du -sm "$LOGDIR" | awk '{print $1}')
  if [ "$size_mb" -gt 200 ]; then echo "[WARN] Logs exceed 200MB. Stopping early." | tee -a "$LOGFILE"; break; fi
  sleep 1
done
echo "[INFO] Simple loop finished." | tee -a "$LOGFILE"
