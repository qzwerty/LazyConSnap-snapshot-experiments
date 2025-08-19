#!/bin/bash
WORKDIR="./workdir"
ARCHIVE_FILE="$WORKDIR/bigfile.7z"
OUTDIR="$WORKDIR/decompressed"
echo "[INFO] Cleaning intermediate files..."
rm -rf "$ARCHIVE_FILE" "$OUTDIR"
echo "[INFO] Done. Input file is kept."
