#!/bin/bash
set -euo pipefail
WORKDIR="./workdir"
OUTDIR="$WORKDIR/decompressed"
if [ -d "$OUTDIR" ]; then
  echo "[INFO] Removing decompressed directory only: $OUTDIR"
  rm -rf "$OUTDIR"
else
  echo "[INFO] Nothing to remove (no decompressed directory)."
fi
echo "[INFO] Archive bigfile.7z and input bigfile.img are kept."
