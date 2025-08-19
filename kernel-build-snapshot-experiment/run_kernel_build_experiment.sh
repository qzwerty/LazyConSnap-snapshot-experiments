#!/bin/bash
set -euo pipefail
SRC_DIR=./workdir/linux-src
LOGDIR=./logs
TARGET=all
JOBS=$(nproc || echo 4)
CLEAN_TYPE=none # none | mrproper | clean
REPEAT=1
TOUCH_PCT=0 # percentage of C files to touch between repeats to force rebuild
while [[ $# -gt 0 ]]; do
  case $1 in
    --src) SRC_DIR=$2; shift 2 ;;
    --jobs) JOBS=$2; shift 2 ;;
    --target) TARGET=$2; shift 2 ;;
    --clean) CLEAN_TYPE=$2; shift 2 ;;
    --repeat) REPEAT=$2; shift 2 ;;
    --touch-pct) TOUCH_PCT=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
if [ ! -d "$SRC_DIR" ]; then
  echo "[ERROR] Source dir $SRC_DIR not found. Run prepare_kernel_source.sh first."; exit 1; fi
mkdir -p "$LOGDIR"
export KBUILD_BUILD_TIMESTAMP="$(date -u)"
export KBUILD_BUILD_USER="snapshot"
export KBUILD_BUILD_HOST="vm"
for run in $(seq 1 $REPEAT); do
  TS=$(date +%Y%m%d_%H%M%S)_r${run}
  pushd "$SRC_DIR" >/dev/null
  if [ "$CLEAN_TYPE" == "mrproper" ]; then
    echo "[INFO] make mrproper" | tee -a "../$LOGDIR/build_${TS}.log"
    make mrproper >> "../$LOGDIR/build_${TS}.log" 2>&1
    make defconfig >> "../$LOGDIR/build_${TS}.log" 2>&1
  elif [ "$CLEAN_TYPE" == "clean" ]; then
    echo "[INFO] make clean" | tee -a "../$LOGDIR/build_${TS}.log"
    make clean >> "../$LOGDIR/build_${TS}.log" 2>&1
  fi
  if [ $run -gt 1 ] && [ $TOUCH_PCT -gt 0 ]; then
    TOTAL_C=$(find . -name '*.c' | wc -l)
    NUM_TOUCH=$((TOTAL_C * TOUCH_PCT / 100))
    echo "[INFO] Touching $NUM_TOUCH .c files to force partial rebuild" | tee -a "../$LOGDIR/build_${TS}.log"
    find . -name '*.c' | shuf -n $NUM_TOUCH | xargs -r touch
  fi
  echo "[INFO] Starting build run=$run target=$TARGET jobs=$JOBS" | tee -a "../$LOGDIR/build_${TS}.log"
  /usr/bin/time -v make -j"$JOBS" "$TARGET" >> "../$LOGDIR/build_${TS}.log" 2>&1 || true
  # Record size metrics
  du -sm . > "../$LOGDIR/size_after_${TS}.txt"
  ls -1 arch/*/boot/*Image 2>/dev/null | xargs -r ls -lh > "../$LOGDIR/images_${TS}.txt" || true
  popd >/dev/null
  sync
  echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null 2>&1 || true
  echo "[INFO] Completed run $run"
done
# Summarize CPU time / elapsed from logs
python3 - <<EOF
import re,glob,json,os
summary=[]
for f in sorted(glob.glob('logs/build_*\.log')):
  data=open(f).read()
  m=re.search(r'Elapsed \(wall clock\) time \(h:mm:ss or m:ss\):\s+([0-9:]+)',data)
  um=re.search(r'User time \(seconds\):\s+([0-9\.]+)',data)
  sm=re.search(r'System time \(seconds\):\s+([0-9\.]+)',data)
  summary.append({'log':os.path.basename(f),'elapsed':m.group(1) if m else None,'user_s':float(um.group(1)) if um else None,'sys_s':float(sm.group(1)) if sm else None})
print('[INFO] Summary:',json.dumps(summary,ensure_ascii=False))
EOF
echo "[INFO] All runs finished. Logs in $LOGDIR"
