#!/bin/bash
set -euo pipefail
DURATION=120
SCENARIO=decompress # decompress | compress
WORKDIR=./workdir
LOGDIR=./logs
ARCHIVE_FILE="$WORKDIR/bigfile.7z"
TMPDIR="$WORKDIR/simple_out"
mkdir -p "$LOGDIR"
while [[ $# -gt 0 ]]; do
  case $1 in
    --duration) DURATION=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
if [ ! -f "$ARCHIVE_FILE" ]; then
  echo "[ERROR] Missing $ARCHIVE_FILE. Run standard compress first."; exit 1; fi
END=$(( $(date +%s) + DURATION ))
LOGFILE="$LOGDIR/simple_loop.log"
echo "[INFO] Simple 7zip loop start duration=${DURATION}s scenario=$SCENARIO" | tee "$LOGFILE"
ITER=0
while [ $(date +%s) -lt $END ]; do
  ITER=$((ITER+1))
  rm -rf "$TMPDIR" && mkdir -p "$TMPDIR"
  if [ "$SCENARIO" = "decompress" ]; then
    7z x "$ARCHIVE_FILE" -o"$TMPDIR" -y > /dev/null 2>&1 || true
    for f in $(find "$TMPDIR" -type f | head -n 1); do head -c 10485760 "$f" > /dev/null 2>&1 || true; done
  elif [ "$SCENARIO" = "compress" ]; then
    # 重复压缩：生成临时归档再删除，制造写入且磁盘不增长
    cp "$WORKDIR/bigfile.img" "$TMPDIR/working.img" 2>/dev/null || true
    7z a -t7z "$TMPDIR/temp.7z" "$TMPDIR/working.img" > /dev/null 2>&1 || true
    head -c 10485760 "$TMPDIR/temp.7z" > /dev/null 2>&1 || true
    rm -f "$TMPDIR/temp.7z" "$TMPDIR/working.img"
  else
    echo "[ERROR] Unknown scenario $SCENARIO" | tee -a "$LOGFILE"; break
  fi
  echo "$(date +%H:%M:%S) iter=$ITER" >> "$LOGFILE"
  # 控制日志体积
  size_mb=$(du -sm "$LOGDIR" | awk '{print $1}')
  if [ "$size_mb" -gt 200 ]; then
    echo "[WARN] Logs exceed 200MB. Stopping early." | tee -a "$LOGFILE"; break; fi
  sync
  rm -rf "$TMPDIR"
  sleep 1
done
echo "[INFO] Simple loop finished." | tee -a "$LOGFILE"
