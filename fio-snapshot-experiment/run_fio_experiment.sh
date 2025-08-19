#!/bin/bash
# 执行随机读密集型 FIO 实验
set -euo pipefail

WORKDIR="./workdir"
LOGDIR="./logs"
FILE_NAME="fio_test_file"
IODEPTH=16
BLOCKSIZE=4k
NUMJOBS=1
RUNTIME=60

mkdir -p "$LOGDIR"

while [[ $# -gt 0 ]]; do
  case $1 in
    --iodepth) IODEPTH=$2; shift 2 ;;
    --blocksize) BLOCKSIZE=$2; shift 2 ;;
    --numjobs) NUMJOBS=$2; shift 2 ;;
    --runtime) RUNTIME=$2; shift 2 ;;
    --workdir) WORKDIR=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

TEST_FILE="$WORKDIR/$FILE_NAME"
if [ ! -f "$TEST_FILE" ]; then
  echo "[ERROR] Test file not found. Run prepare_fio_input.sh first."
  exit 1
fi

echo "[INFO] Running fio random read workload..."
fio --name=random_read --filename="$TEST_FILE" --rw=randread --bs=$BLOCKSIZE --iodepth=$IODEPTH --numjobs=$NUMJOBS --runtime=$RUNTIME --time_based --group_reporting     2>&1 | tee "$LOGDIR/fio.log"

echo "[INFO] Experiment complete. Logs in $LOGDIR"
