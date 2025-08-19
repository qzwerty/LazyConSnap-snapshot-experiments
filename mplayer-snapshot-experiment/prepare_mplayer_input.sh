#!/bin/bash
set -euo pipefail
WORKDIR="./workdir"
MEDIA_URL=""
DURATION_SEC=120
COUNT=1
while [[ $# -gt 0 ]]; do
  case $1 in
    --workdir) WORKDIR=$2; shift 2 ;;
    --url) MEDIA_URL=$2; shift 2 ;;
    --duration) DURATION_SEC=$2; shift 2 ;;
    --count) COUNT=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
mkdir -p "$WORKDIR/media" "$WORKDIR/cache"
if [[ -n "$MEDIA_URL" ]]; then
  echo "[INFO] Downloading media from $MEDIA_URL"
  fname=$(basename "$MEDIA_URL" | sed 's/?.*//')
  wget -O "$WORKDIR/media/$fname" "$MEDIA_URL"
fi
# Generate synthetic media if none provided (using /dev/urandom as placeholder raw data -> not a valid video but occupies IO)
if [ -z "$MEDIA_URL" ]; then
  echo "[INFO] No URL provided. Generating synthetic dummy media files (not playable real video, for IO stress only)."
  for i in $(seq 1 $COUNT); do
    dd if=/dev/urandom of="$WORKDIR/media/dummy_${i}.dat" bs=1M count=$((DURATION_SEC/2)) status=none
  done
fi
cat > "$WORKDIR/playlist.txt" <<EOF
# Auto-generated playlist
$(ls -1 "$WORKDIR/media")
EOF
echo "[INFO] Prepared media assets in $WORKDIR/media and playlist at $WORKDIR/playlist.txt"
