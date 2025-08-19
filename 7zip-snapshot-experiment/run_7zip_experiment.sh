#!/bin/bash
set -euo pipefail
MODE="both"
WORKDIR="./workdir"
LOGDIR="./logs"
while [[ $# -gt 0 ]]; do
  case $1 in
    --mode) MODE=$2; shift 2 ;;
    --workdir) WORKDIR=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
mkdir -p "$WORKDIR" "$LOGDIR"
DATA_FILE="$WORKDIR/bigfile.img"
ARCHIVE_FILE="$WORKDIR/bigfile.7z"
OUTDIR="$WORKDIR/decompressed"
if [ ! -f "$DATA_FILE" ]; then
  echo "[ERROR] Input file not found. Run prepare_7zip_input.sh first."
  exit 1
fi
if [[ "$MODE" == "compress" || "$MODE" == "both" ]]; then
  echo "[INFO] Starting compression..."
  /usr/bin/time -v 7z a -t7z "$ARCHIVE_FILE" "$DATA_FILE" 2>&1 | tee "$LOGDIR/compress.log"
fi
if [[ "$MODE" == "decompress" || "$MODE" == "both" ]]; then
  echo "[INFO] Starting decompression..."
  rm -rf "$OUTDIR"
  mkdir -p "$OUTDIR"
  /usr/bin/time -v 7z x "$ARCHIVE_FILE" -o"$OUTDIR" -y 2>&1 | tee "$LOGDIR/decompress.log"
fi
echo "[INFO] Done. Logs in $LOGDIR/"
