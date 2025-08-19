#!/bin/bash
LOGDIR=./logs
echo "[INFO] Cleaning logs..."
rm -rf "$LOGDIR"
mkdir -p "$LOGDIR"
echo "[INFO] Done."
