#!/bin/bash
set -euo pipefail
DURATION=300
SRC_DIR=./workdir/linux-src
LOGDIR=./logs
JOBS=$(nproc || echo 4)
TOUCH_PCT=1
SCENARIO="incremental" # incremental|clean-rebuild
mkdir -p "$LOGDIR"
while [[ $# -gt 0 ]]; do
  case $1 in
    --duration) DURATION=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
if [[ ! "$SCENARIO" =~ ^(incremental|clean-rebuild)$ ]]; then
  echo "[ERROR] --scenario must be incremental|clean-rebuild"; exit 1
fi
if [ ! -d "$SRC_DIR" ]; then echo "[ERROR] Missing source. Run prepare first."; exit 1; fi
END=$(( $(date +%s) + DURATION ))
LOGFILE="$LOGDIR/simple_loop.log"
echo "[INFO] Simple kernel build loop start duration=${DURATION}s scenario=${SCENARIO}" | tee "$LOGFILE"
ITER=0
while [ $(date +%s) -lt $END ]; do
  ITER=$((ITER+1))
  pushd "$SRC_DIR" >/dev/null
  if [ "$SCENARIO" = "clean-rebuild" ]; then
    # 放大写入：每轮前执行清理（保留配置）
    make clean >/dev/null 2>&1 || true
  fi
  TOTAL_C=$(find . -name '*.c' | wc -l)
  NUM_TOUCH=$((TOTAL_C * TOUCH_PCT / 100))
  # incremental 模式通过 touch 局部文件制造增量；clean 模式的 touch 仍然制造少量重新编译但已伴随全局清理
  find . -name '*.c' | shuf -n $NUM_TOUCH | xargs -r touch
  /usr/bin/time -v make -j"$JOBS" >/dev/null 2>&1 || true
  # 读部分目标触发缓存
  find . -name '*.o' | head -n 20 | xargs -r -I{} head -c 4096 {} >/dev/null 2>&1 || true
  popd >/dev/null
  echo "$(date +%H:%M:%S) iter=$ITER" >> "$LOGFILE"
  size_mb=$(du -sm "$LOGDIR" | awk '{print $1}')
  if [ "$size_mb" -gt 200 ]; then echo "[WARN] Logs exceed 200MB. Stopping early." | tee -a "$LOGFILE"; break; fi
  sleep 2
done
echo "[INFO] Simple kernel build loop finished." | tee -a "$LOGFILE"
