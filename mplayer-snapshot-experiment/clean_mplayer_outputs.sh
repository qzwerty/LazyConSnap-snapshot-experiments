#!/bin/bash
WORKDIR="./workdir"
LOGDIR="./logs"
echo "[INFO] Cleaning logs and cache (keeping media)."
rm -rf "$LOGDIR" "$WORKDIR/cache"
mkdir -p "$LOGDIR"
echo "[INFO] Done. Media files retained in $WORKDIR/media"
