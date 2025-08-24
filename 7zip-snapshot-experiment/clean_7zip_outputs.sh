#!/bin/bash
set -euo pipefail
WORKDIR="./workdir"
ARCHIVE_FILE="$WORKDIR/bigfile.7z"
OUTDIR="$WORKDIR/decompressed"
KEEP_ARCHIVE=0
KEEP_DECOMPRESSED=0
while [[ $# -gt 0 ]]; do
	case $1 in
		--keep-archive) KEEP_ARCHIVE=1; shift ;;
		--keep-decompressed) KEEP_DECOMPRESSED=1; shift ;;
		*) echo "Unknown option $1"; exit 1 ;;
	esac
done
echo "[INFO] Cleaning 7zip outputs (options: keep_archive=$KEEP_ARCHIVE keep_decompressed=$KEEP_DECOMPRESSED)"
if [ $KEEP_ARCHIVE -eq 0 ]; then
	rm -f "$ARCHIVE_FILE" && echo "[INFO] Removed archive: $ARCHIVE_FILE" || true
else
	echo "[INFO] Keeping archive: $ARCHIVE_FILE"
fi
if [ $KEEP_DECOMPRESSED -eq 0 ]; then
	rm -rf "$OUTDIR" && echo "[INFO] Removed decompressed dir: $OUTDIR" || true
else
	echo "[INFO] Keeping decompressed dir: $OUTDIR"
fi
echo "[INFO] Input file bigfile.img is kept."
echo "[HINT] 若只想删除解压目录，可直接运行: ./clean_7zip_decompressed.sh"
