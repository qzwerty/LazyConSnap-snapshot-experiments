#!/bin/bash
set -euo pipefail
echo "[INFO] Updating package index..."
sudo apt-get update -y
echo "[INFO] Installing dependencies (memcached, build tools, libevent, git, time)..."
sudo apt-get install -y memcached libevent-dev build-essential git autoconf automake libtool time
# Build twemperf (twitter's memcache workload generator)
WORKDIR=$(pwd)
TWEMPERF_DIR="$WORKDIR/twemperf"
if [ ! -d "$TWEMPERF_DIR" ]; then
  echo "[INFO] Cloning twemperf..."
  git clone https://github.com/twitter-archive/twemperf.git "$TWEMPERF_DIR"
  pushd "$TWEMPERF_DIR" >/dev/null
  ./autogen.sh || true
  ./configure
  make -j$(nproc)
  popd >/dev/null
else
  echo "[INFO] twemperf already exists. Skipping clone."
fi
echo "[INFO] Installation complete. Now run ./prepare_memcached_input.sh to pre-fill data (optional)."
