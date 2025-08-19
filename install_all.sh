#!/bin/bash
set -euo pipefail
# 安装指定实验对象的依赖；支持 all
# 用法: ./install_all.sh [workload|all]
ROOT_DIR=$(cd "$(dirname "$0")" && pwd)
TARGET=${1:-all}

WORKLOADS=(
  7zip:7zip-snapshot-experiment
  mplayer:mplayer-snapshot-experiment
  memcached:memcached-snapshot-experiment
  mysql:mysql-oltp-snapshot-experiment
  kernel:kernel-build-snapshot-experiment
  springboot:springboot-snapshot-experiment
  fio:fio-snapshot-experiment
)

install_one() {
  key=$1; dir=$2
  echo "[INFO] Installing $key ..."
  (cd "$ROOT_DIR/$dir" && chmod +x *.sh && ./install.sh)
  echo "[INFO] Done $key"
}

found=false
for item in "${WORKLOADS[@]}"; do
  key="${item%%:*}"; dir="${item##*:}"
  if [ "$TARGET" = "all" ] || [ "$TARGET" = "$key" ]; then
    install_one "$key" "$dir"; found=true
  fi
done

if [ "$found" = false ]; then
  echo "[ERROR] Unknown workload: $TARGET"; exit 1
fi

echo "[INFO] Installation finished for target=$TARGET"
