#!/bin/bash
# Simple MySQL experiment script - based on mysql_loads/mysql_workload.sh
# Provides basic read-only and write-heavy scenarios using sysbench

set -euo pipefail

# Default parameters
DURATION=180
SCENARIO=write-heavy # write-heavy | read-only
DB_NAME=sbtest
THREADS=4
LOGDIR=./logs
MYSQL_USER=root
MYSQL_PASS=""
MYSQL_HOST=localhost
MYSQL_PORT=3306
TABLE_SIZE=100000

mkdir -p "$LOGDIR"

# Parse command line arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --duration) DURATION=$2; shift 2 ;;
    --db) DB_NAME=$2; shift 2 ;;
    --user) MYSQL_USER=$2; shift 2 ;;
    --pass) MYSQL_PASS=$2; shift 2 ;;
    --host) MYSQL_HOST=$2; shift 2 ;;
    --port) MYSQL_PORT=$2; shift 2 ;;
    --scenario) SCENARIO=$2; shift 2 ;;
    --threads) THREADS=$2; shift 2 ;;
    --table-size) TABLE_SIZE=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

# Validate scenario
if [[ "$SCENARIO" != "read-only" && "$SCENARIO" != "write-heavy" ]]; then
    echo "Error: --scenario must be 'read-only' or 'write-heavy'"
    exit 1
fi

echo "=== Starting Simple MySQL Experiment ==="
echo "Duration: ${DURATION} seconds"
echo "Scenario: $SCENARIO"
echo "Database: $DB_NAME"
echo "Threads: $THREADS"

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

echo "Database and tables verified successfully."

# Create log file
TS=$(date +%Y%m%d_%H%M%S)
LOGFILE="$LOGDIR/simple_${SCENARIO}_${TS}.log"

# Record start time
SCRIPT_START_TIME=$(date +%s.%N)
echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Starting $SCENARIO scenario" | tee "$LOGFILE"

# Build sysbench command based on scenario and working syntax
if [ -n "$MYSQL_PASS" ]; then
    BASE_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-password=$MYSQL_PASS --mysql-db=$DB_NAME --num-threads=$THREADS --oltp-table-size=$TABLE_SIZE"
else
    BASE_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-db=$DB_NAME --num-threads=$THREADS --oltp-table-size=$TABLE_SIZE"
fi

# Configure workload based on scenario
if [ "$SCENARIO" = "read-only" ]; then
    echo "Running read-only workload for $DURATION seconds..."
    
    # Calculate requests for target duration (approximation)
    MAX_REQUESTS=$((DURATION * THREADS * 500))  # Conservative estimate
    
    SYSBENCH_CMD="$BASE_CMD --oltp-read-only=on --max-requests=$MAX_REQUESTS --max-time=$DURATION run"
    
elif [ "$SCENARIO" = "write-heavy" ]; then
    echo "Running write-heavy workload for $DURATION seconds..."
    
    # Calculate requests for target duration (lower for writes)
    MAX_REQUESTS=$((DURATION * THREADS * 200))  # Conservative for writes
    
    SYSBENCH_CMD="$BASE_CMD --oltp-read-only=off --max-requests=$MAX_REQUESTS --max-time=$DURATION run"
fi

echo "Command: $SYSBENCH_CMD" >> "$LOGFILE"
echo "Executing sysbench..."

# Run sysbench with timeout protection
timeout $((DURATION + 60)) bash -c "$SYSBENCH_CMD" >> "$LOGFILE" 2>&1 || {
    exit_code=$?
    if [ $exit_code -eq 124 ]; then
        echo "Warning: Command timed out after $((DURATION + 60)) seconds" | tee -a "$LOGFILE"
    else
        echo "Warning: Command exited with code $exit_code" | tee -a "$LOGFILE"
    fi
}

# Calculate execution time
SCRIPT_END_TIME=$(date +%s.%N)
TOTAL_DURATION=$(echo "$SCRIPT_END_TIME - $SCRIPT_START_TIME" | bc -l 2>/dev/null || echo "N/A")
TOTAL_NS=$(echo "$TOTAL_DURATION * 1000000000 / 1" | bc 2>/dev/null || echo "N/A")

echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Experiment completed" | tee -a "$LOGFILE"

echo ""
echo "=== Simple MySQL Experiment Completed ==="
echo "Scenario: $SCENARIO"
echo "Total execution time: ${TOTAL_NS}ns (${TOTAL_DURATION} seconds)"
echo "Log file: $LOGFILE"

# Extract simple summary
echo "Extracting performance summary..."
if [ -f "$LOGFILE" ]; then
    echo "Checking log file: $LOGFILE"
    python3 -c "
import re,json,os
try:
    log_file = '$LOGFILE'
    if os.path.exists(log_file):
        with open(log_file, 'r') as f:
            log = f.read()
        summary = {}
        
        # Extract metrics from sysbench output
        patterns = {
            'transactions_per_sec': r'(?:transactions|Operations):\s+([0-9\.]+)\s+\(',
            'queries_per_sec': r'(?:queries|Queries):\s+([0-9\.]+)\s+\(',
            '95th_latency_ms': r'95th percentile.*?:\s+([0-9\.]+)',
            'avg_latency_ms': r'avg:\s+([0-9\.]+)',
            'total_time': r'total time:\s+([0-9\.]+)s',
            'total_events': r'total number of events:\s+([0-9]+)'
        }
        
        for label, pat in patterns.items():
            m = re.search(pat, log, re.IGNORECASE)
            if m:
                try:
                    summary[label] = float(m.group(1))
                except:
                    summary[label] = m.group(1)
        
        if summary:
            print('[INFO] Performance Summary:', json.dumps(summary, ensure_ascii=False))
        else:
            print('[INFO] No performance metrics found in log')
    else:
        print('[INFO] Log file not found: ' + log_file)
except Exception as e:
    print('[WARN] Summary extraction error: ' + str(e))
" 2>/dev/null || echo "Summary extraction failed, check log manually at: $LOGFILE"
fi

echo ""
echo "Simple MySQL experiment finished. Logs in $LOGDIR"

# Write completion status
echo "=== Simple MySQL Experiment Completed ===" >> "$LOGFILE"
echo "$(date '+%Y-%m-%d %H:%M:%S.%6N') simple_mysql_${SCENARIO} ${TOTAL_NS}ns" >> "$LOGFILE"
