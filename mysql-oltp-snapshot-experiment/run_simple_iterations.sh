#!/bin/bash
set -euo pipefail
# MySQL 按迭代次数的极简循环：一次迭代 = 一批固定数量的数据库操作

ITERATIONS=0
SCENARIO=write-heavy # write-heavy | read-only
LOGDIR=./logs
DB_NAME=sbtest
MYSQL_USER=root
MYSQL_PASS=""
MYSQL_HOST=localhost
MYSQL_PORT=3306
TABLE_SIZE=100000
THREADS=4

# Fixed operations per iteration (smaller batches for faster iterations)
READONLY_OPS_PER_ITER=1000    # Read operations per iteration
WRITE_OPS_PER_ITER=500        # Write operations per iteration

while [[ $# -gt 0 ]]; do
  case $1 in
    --iterations) ITERATIONS=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    --db) DB_NAME=$2; shift 2 ;;
    --user) MYSQL_USER=$2; shift 2 ;;
    --pass) MYSQL_PASS=$2; shift 2 ;;
    --host) MYSQL_HOST=$2; shift 2 ;;
    --port) MYSQL_PORT=$2; shift 2 ;;
    --threads) THREADS=$2; shift 2 ;;
    --readonly-ops) READONLY_OPS_PER_ITER=$2; shift 2 ;;
    --write-ops) WRITE_OPS_PER_ITER=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

if [ "$ITERATIONS" -le 0 ]; then 
    echo "[ERROR] 必须指定 --iterations <正整数>"; 
    exit 1; 
fi

if [[ ! "$SCENARIO" =~ ^(write-heavy|read-only)$ ]]; then 
    echo "[ERROR] --scenario 必须是 write-heavy|read-only"; 
    exit 1; 
fi

mkdir -p "$LOGDIR"

# Build MySQL connection string
if [ -n "$MYSQL_PASS" ]; then
    MYSQL_OPTS="-h$MYSQL_HOST -P$MYSQL_PORT -u$MYSQL_USER -p$MYSQL_PASS"
else
    MYSQL_OPTS="-h$MYSQL_HOST -P$MYSQL_PORT -u$MYSQL_USER"
fi

# Check database and tables
echo "Checking database connection and tables..."
if ! mysql $MYSQL_OPTS -e "USE \`$DB_NAME\`;" >/dev/null 2>&1; then
    echo "[ERROR] Database $DB_NAME not ready. Run prepare script first:"
    echo "  ./prepare_mysql_oltp.sh --tables 16 --table-size $TABLE_SIZE"
    exit 1
fi

# Check if tables exist
tables=$(mysql $MYSQL_OPTS -e "USE $DB_NAME; SHOW TABLES;" 2>/dev/null)
if [[ -z "$tables" || "$tables" != *"sbtest"* ]]; then
    echo "[ERROR] No sbtest tables found. Run prepare script first:"
    echo "  ./prepare_mysql_oltp.sh --tables 16 --table-size $TABLE_SIZE"
    exit 1
fi

LOGFILE="$LOGDIR/simple_iterations.log"
START_TS=$(date +%s)

echo "[INFO] MySQL iteration simple run start iterations=$ITERATIONS scenario=$SCENARIO" | tee "$LOGFILE"
echo "[INFO] Configuration: threads=$THREADS db=$DB_NAME" | tee -a "$LOGFILE"

if [ "$SCENARIO" = "read-only" ]; then
    echo "[INFO] Operations per iteration: $READONLY_OPS_PER_ITER read operations" | tee -a "$LOGFILE"
    OPS_PER_ITER=$READONLY_OPS_PER_ITER
else
    echo "[INFO] Operations per iteration: $WRITE_OPS_PER_ITER write operations" | tee -a "$LOGFILE"
    OPS_PER_ITER=$WRITE_OPS_PER_ITER
fi

# Build sysbench command based on scenario
if [ -n "$MYSQL_PASS" ]; then
    BASE_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-password=$MYSQL_PASS --mysql-db=$DB_NAME --num-threads=$THREADS --oltp-table-size=$TABLE_SIZE"
else
    BASE_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-db=$DB_NAME --num-threads=$THREADS --oltp-table-size=$TABLE_SIZE"
fi

ITER=0
while [ $ITER -lt $ITERATIONS ]; do
    ITER=$((ITER+1))
    
    echo "$(date +%H:%M:%S) Starting iter=$ITER" | tee -a "$LOGFILE"
    
    # Run sysbench for this iteration
    if [ "$SCENARIO" = "read-only" ]; then
        SYSBENCH_CMD="$BASE_CMD --oltp-read-only=on --max-requests=$OPS_PER_ITER run"
    else
        SYSBENCH_CMD="$BASE_CMD --oltp-read-only=off --max-requests=$OPS_PER_ITER run"
    fi
    
    # Execute sysbench and capture basic stats
    $SYSBENCH_CMD >> "$LOGFILE" 2>&1 || true
    
    echo "$(date +%H:%M:%S) Completed iter=$ITER" >> "$LOGFILE"
    
    # Check log size to prevent excessive disk usage
    size_mb=$(du -sm "$LOGDIR" | awk '{print $1}')
    if [ "$size_mb" -gt 200 ]; then 
        echo "[WARN] Logs exceed 200MB. Stopping early at iter=$ITER" | tee -a "$LOGFILE"
        break
    fi
    
    # Brief pause between iterations
    sleep 0.1
done

END_TS=$(date +%s)
ELAPSED=$((END_TS-START_TS))

echo "[INFO] Finished iter=$ITER elapsed_seconds=$ELAPSED" | tee -a "$LOGFILE"
echo "[RESULT] scenario=$SCENARIO iterations_target=$ITERATIONS iterations_done=$ITER elapsed_seconds=$ELAPSED avg_sec_per_iter=$( [ $ITER -gt 0 ] && awk "BEGIN{printf \"%.4f\",$ELAPSED/$ITER}" || echo 0 )" | tee -a "$LOGFILE"
echo "[RESULT] total_operations=$((ITER * OPS_PER_ITER)) avg_ops_per_second=$( [ $ELAPSED -gt 0 ] && awk "BEGIN{printf \"%.2f\",($ITER * $OPS_PER_ITER)/$ELAPSED}" || echo 0 )" | tee -a "$LOGFILE"
