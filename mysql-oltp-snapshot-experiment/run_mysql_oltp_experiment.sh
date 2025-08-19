#!/bin/bash
set -euo pipefail
DB_NAME=sbtest
TABLES=16
THREADS=32
TIME_SEC=120
REPORT_INTERVAL=10
READ_ONLY=0
TABLE_SIZE=100000
MYSQL_USER=root
MYSQL_PASS=""
MYSQL_HOST=127.0.0.1
MYSQL_PORT=3306
ENGINE=InnoDB
LOGDIR=./logs
EXTRA_SYSBENCH=""
while [[ $# -gt 0 ]]; do
  case $1 in
    --db) DB_NAME=$2; shift 2 ;;
    --tables) TABLES=$2; shift 2 ;;
    --threads) THREADS=$2; shift 2 ;;
    --time) TIME_SEC=$2; shift 2 ;;
    --interval) REPORT_INTERVAL=$2; shift 2 ;;
    --readonly) READ_ONLY=1; shift 1 ;;
    --table-size) TABLE_SIZE=$2; shift 2 ;;
    --user) MYSQL_USER=$2; shift 2 ;;
    --pass) MYSQL_PASS=$2; shift 2 ;;
    --host) MYSQL_HOST=$2; shift 2 ;;
    --port) MYSQL_PORT=$2; shift 2 ;;
    --engine) ENGINE=$2; shift 2 ;;
    --extra) EXTRA_SYSBENCH=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
mkdir -p "$LOGDIR"
MODE_SCRIPT=oltp_read_write.lua
if [ $READ_ONLY -eq 1 ]; then MODE_SCRIPT=oltp_read_only.lua; fi
TS=$(date +%Y%m%d_%H%M%S)
LOG_FILE="$LOGDIR/sysbench_${TS}.log"
CMD=(sysbench /usr/share/sysbench/$MODE_SCRIPT --mysql-host=$MYSQL_HOST --mysql-port=$MYSQL_PORT --mysql-user=$MYSQL_USER)
[ -n "$MYSQL_PASS" ] && CMD+=(--mysql-password=$MYSQL_PASS)
CMD+=(--mysql-db=$DB_NAME --tables=$TABLES --threads=$THREADS --time=$TIME_SEC --report-interval=$REPORT_INTERVAL --table-size=$TABLE_SIZE --db-driver=mysql --mysql-storage-engine=$ENGINE run)
if [ -n "$EXTRA_SYSBENCH" ]; then CMD+=($EXTRA_SYSBENCH); fi
echo "[INFO] Starting sysbench: threads=$THREADS time=${TIME_SEC}s readonly=$READ_ONLY tables=$TABLES size=$TABLE_SIZE" | tee "$LOG_FILE"
/usr/bin/time -v "${CMD[@]}" >> "$LOG_FILE" 2>&1 || true
# Simple summary extraction
python3 - <<EOF
import re,json,sys
log=open('$LOG_FILE').read()
summary={}
for label,pat in {
  'transactions_per_sec': r'Transactions:\s+([0-9\.]+)\s+\(' ,
  'queries_per_sec': r'Queries:\s+([0-9\.]+)\s+\(' ,
  '95th_latency_ms': r'95th percentile latency \(ms\):\s+([0-9\.]+)',
  'avg_latency_ms': r'avg:\s+([0-9\.]+)'
}.items():
  m=re.search(pat,log)
  if m: summary[label]=float(m.group(1))
print('[INFO] Summary:',json.dumps(summary,ensure_ascii=False))
EOF
echo "[INFO] Done. Log at $LOG_FILE"
