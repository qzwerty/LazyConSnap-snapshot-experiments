#!/bin/bash
set -euo pipefail
WORKDIR="./workdir"
LOGDIR="./logs"
LOOPS=1
MODE="play" # play | decode | noop
CACHE_SIZE=20480 # KB for mplayer -cache option
while [[ $# -gt 0 ]]; do
  case $1 in
    --workdir) WORKDIR=$2; shift 2 ;;
    --loops) LOOPS=$2; shift 2 ;;
    --mode) MODE=$2; shift 2 ;;
    --cache) CACHE_SIZE=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
mkdir -p "$WORKDIR" "$LOGDIR"
PLAYLIST="$WORKDIR/playlist.txt"
if [ ! -f "$PLAYLIST" ]; then
  echo "[ERROR] Playlist not found. Run prepare_mplayer_input.sh first."; exit 1; fi
# Build file list
MAPFILE=( $(grep -v '^#' "$PLAYLIST" | sed 's/^\.\///' | xargs -I{} echo "$WORKDIR/media/{}") )
if [ ${#MAPFILE[@]} -eq 0 ]; then
  echo "[ERROR] No media files found."; exit 1; fi

echo "[INFO] Starting mplayer experiment: mode=$MODE loops=$LOOPS cache=${CACHE_SIZE}KB"
# Choose options to control CPU vs IO vs decode work
BASE_CMD=(mplayer -quiet -cache $CACHE_SIZE -nosound -benchmark)
if [[ "$MODE" == "play" ]]; then
  BASE_CMD=(mplayer -quiet -cache $CACHE_SIZE -benchmark)
elif [[ "$MODE" == "decode" ]]; then
  BASE_CMD=(mplayer -quiet -cache $CACHE_SIZE -benchmark -vo null)
elif [[ "$MODE" == "noop" ]]; then
  echo "[INFO] No-op mode selected (simulate read without decode via cat)."
fi

for loop in $(seq 1 $LOOPS); do
  for f in "${MAPFILE[@]}"; do
    ts=$(date +%Y%m%d_%H%M%S)
    if [[ "$MODE" == "noop" ]]; then
      /usr/bin/time -v cat "$f" > /dev/null 2>&1 | tee "$LOGDIR/cat_${ts}.log"
    else
      /usr/bin/time -v "${BASE_CMD[@]}" "$f" > "$LOGDIR/mplayer_${ts}.log" 2>&1
    fi
  done
  sync
  echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null 2>&1 || true
  echo "[INFO] Completed loop $loop"

done
echo "[INFO] Experiment finished. Logs in $LOGDIR"
