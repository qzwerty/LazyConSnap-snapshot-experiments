#!/bin/bash
# MySQL OLTP experiment script - based on working mysql_loads/mysql_workload.sh
# Compatible with sysbench 0.4.x and newer versions

set -euo pipefail

# Default parameters  
DB_NAME=sbtest
TABLES=16
THREADS=4
TIME_SEC=90
REPORT_INTERVAL=10
READ_ONLY=0
TABLE_SIZE=100000
MYSQL_USER=root
MYSQL_PASS=""
MYSQL_HOST=localhost
MYSQL_PORT=3306
ENGINE=InnoDB
LOGDIR=./logs
EXTRA_SYSBENCH=""

# Fixed workload configuration (based on original mysql_workload.sh)
READONLY_MAX_REQUESTS=20000
READWRITE_MAX_REQUESTS=10000
SIMPLE_MAX_REQUESTS=5000
ADDITIONAL_REQUESTS=5000

# Parse command line arguments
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

# Record script start time
SCRIPT_START_TIME=$(date +%s.%N)

echo "=== Starting MySQL OLTP Benchmark ==="
echo "Configuration: threads=$THREADS, time=${TIME_SEC}s, readonly=$READ_ONLY, db=$DB_NAME"
echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Beginning MySQL benchmark"

# Build MySQL connection string
if [ -n "$MYSQL_PASS" ]; then
    MYSQL_OPTS="-h$MYSQL_HOST -P$MYSQL_PORT -u$MYSQL_USER -p$MYSQL_PASS"
else
    MYSQL_OPTS="-h$MYSQL_HOST -P$MYSQL_PORT -u$MYSQL_USER"
fi

# Check database connection
echo "Checking database connection and tables..."
if ! mysql $MYSQL_OPTS -e "USE $DB_NAME; SELECT 1 LIMIT 1;" &>/dev/null; then
    echo "Error: Cannot connect to database $DB_NAME."
    echo "Please run ./prepare_mysql_oltp.sh first"
    exit 1
fi

# Check if tables exist
tables=$(mysql $MYSQL_OPTS -e "USE $DB_NAME; SHOW TABLES;" 2>/dev/null)
if [[ -z "$tables" || "$tables" != *"sbtest"* ]]; then
    echo "Error: No sbtest tables found in database $DB_NAME"
    echo "Please run ./prepare_mysql_oltp.sh first"
    exit 1
fi

echo "Database and tables verified successfully."

# Determine sysbench command format
echo "Detecting sysbench version and format..."

# Build base sysbench command (based on original working script)
if [ -n "$MYSQL_PASS" ]; then
    BASE_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-password=$MYSQL_PASS --mysql-db=$DB_NAME --num-threads=$THREADS --oltp-table-size=$TABLE_SIZE --max-time=$TIME_SEC"
else
    BASE_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-db=$DB_NAME --num-threads=$THREADS --oltp-table-size=$TABLE_SIZE --max-time=$TIME_SEC"
fi

# Create log file
TS=$(date +%Y%m%d_%H%M%S)
LOG_FILE="$LOGDIR/sysbench_${TS}.log"

echo "Connection successful. Starting workload..."
echo "Log file: $LOG_FILE"

# Function to run commands with timeout protection (from original script)
run_with_timeout() {
    local cmd=$1
    local timeout_seconds=$2
    local description=$3
    
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Starting $description"
    
    # Start command in background
    eval "$cmd" &
    local cmd_pid=$!
    
    # Wait until command completes or timeout
    local start_wait=$(date +%s)
    local waited=0
    while kill -0 $cmd_pid 2>/dev/null; do
        if [ $waited -ge $timeout_seconds ]; then
            echo "Timeout reached ($timeout_seconds seconds). Terminating process."
            kill -TERM $cmd_pid 2>/dev/null
            sleep 2
            if kill -0 $cmd_pid 2>/dev/null; then
                kill -KILL $cmd_pid 2>/dev/null
            fi
            return 1
        fi
        
        # Output status every 10 seconds
        if [ $((waited % 10)) -eq 0 ]; then
            echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Still running $description ($waited seconds elapsed)"
        fi
        
        sleep 1
        waited=$(($(date +%s) - start_wait))
    done
    
    # Get return code
    wait $cmd_pid
    return $?
}

# Execute multi-phase workload (similar to original mysql_workload.sh)
if [ $READ_ONLY -eq 1 ]; then
    echo "=== Running READ-ONLY workload ==="
    
    # Phase 1: Read-only operations
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Phase 1: Read-only operations"
    readonly_start=$(date +%s.%N)
    echo "Command: $BASE_CMD --oltp-read-only=on --max-requests=$READONLY_MAX_REQUESTS run" >> "$LOG_FILE"
    run_with_timeout "$BASE_CMD --oltp-read-only=on --max-requests=$READONLY_MAX_REQUESTS run >> '$LOG_FILE' 2>&1" 150 "read-only test"
    readonly_exit_code=$?
    readonly_end=$(date +%s.%N)
    readonly_duration=$(echo "$readonly_end - $readonly_start" | bc -l 2>/dev/null || echo "N/A")
    
    # Phase 2: Additional read-only operations
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Phase 2: Additional read-only operations"
    sleep 3
    simple_start=$(date +%s.%N)
    echo "Command: $BASE_CMD --oltp-read-only=on --max-requests=$SIMPLE_MAX_REQUESTS run" >> "$LOG_FILE"
    run_with_timeout "$BASE_CMD --oltp-read-only=on --max-requests=$SIMPLE_MAX_REQUESTS run >> '$LOG_FILE' 2>&1" 150 "additional read-only test"
    simple_exit_code=$?
    simple_end=$(date +%s.%N)
    simple_duration=$(echo "$simple_end - $simple_start" | bc -l 2>/dev/null || echo "N/A")
    
    echo "=== Read-only workload completed ==="
    echo "Phase 1 (read-only): ${readonly_duration} seconds (exit code: $readonly_exit_code)"
    echo "Phase 2 (additional): ${simple_duration} seconds (exit code: $simple_exit_code)"
    
else
    echo "=== Running READ-WRITE workload ==="
    
    # Phase 1: Read-only operations
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Phase 1: Read-only operations"
    readonly_start=$(date +%s.%N)
    echo "Command: $BASE_CMD --oltp-read-only=on --max-requests=$READONLY_MAX_REQUESTS run" >> "$LOG_FILE"
    run_with_timeout "$BASE_CMD --oltp-read-only=on --max-requests=$READONLY_MAX_REQUESTS run >> '$LOG_FILE' 2>&1" 150 "read-only test"
    readonly_exit_code=$?
    readonly_end=$(date +%s.%N)
    readonly_duration=$(echo "$readonly_end - $readonly_start" | bc -l 2>/dev/null || echo "N/A")
    
    # Short break
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Short break between phases"
    sleep 3
    
    # Phase 2: Read-write operations
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Phase 2: Read-write operations"
    readwrite_start=$(date +%s.%N)
    echo "Command: $BASE_CMD --oltp-read-only=off --max-requests=$READWRITE_MAX_REQUESTS run" >> "$LOG_FILE"
    run_with_timeout "$BASE_CMD --oltp-read-only=off --max-requests=$READWRITE_MAX_REQUESTS run >> '$LOG_FILE' 2>&1" 150 "read-write test"
    readwrite_exit_code=$?
    readwrite_end=$(date +%s.%N)
    readwrite_duration=$(echo "$readwrite_end - $readwrite_start" | bc -l 2>/dev/null || echo "N/A")
    
    # Short break
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Short break between phases"
    sleep 3
    
    # Phase 3: Additional read-only operations
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Phase 3: Additional read-only operations"
    simple_start=$(date +%s.%N)
    echo "Command: $BASE_CMD --oltp-read-only=on --max-requests=$SIMPLE_MAX_REQUESTS run" >> "$LOG_FILE"
    run_with_timeout "$BASE_CMD --oltp-read-only=on --max-requests=$SIMPLE_MAX_REQUESTS run >> '$LOG_FILE' 2>&1" 150 "additional read-only test"
    simple_exit_code=$?
    simple_end=$(date +%s.%N)
    simple_duration=$(echo "$simple_end - $simple_start" | bc -l 2>/dev/null || echo "N/A")
    
    # Short break
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Short break between phases"
    sleep 3
    
    # Phase 4: Final read-write operations
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Phase 4: Final read-write operations"
    additional_start=$(date +%s.%N)
    echo "Command: $BASE_CMD --oltp-read-only=off --max-requests=$ADDITIONAL_REQUESTS run" >> "$LOG_FILE"
    run_with_timeout "$BASE_CMD --oltp-read-only=off --max-requests=$ADDITIONAL_REQUESTS run >> '$LOG_FILE' 2>&1" 150 "final read-write test"
    additional_exit_code=$?
    additional_end=$(date +%s.%N)
    additional_duration=$(echo "$additional_end - $additional_start" | bc -l 2>/dev/null || echo "N/A")
    
    echo "=== Read-write workload completed ==="
    echo "Phase 1 (read-only):        ${readonly_duration} seconds (exit code: $readonly_exit_code)"
    echo "Phase 2 (read-write):       ${readwrite_duration} seconds (exit code: $readwrite_exit_code)"
    echo "Phase 3 (additional r/o):   ${simple_duration} seconds (exit code: $simple_exit_code)"
    echo "Phase 4 (final read-write): ${additional_duration} seconds (exit code: $additional_exit_code)"
fi

# Calculate total execution time
SCRIPT_END_TIME=$(date +%s.%N)
TOTAL_DURATION=$(echo "$SCRIPT_END_TIME - $SCRIPT_START_TIME" | bc -l 2>/dev/null || echo "N/A")
TOTAL_NS=$(echo "$TOTAL_DURATION * 1000000000 / 1" | bc 2>/dev/null || echo "N/A")

echo ""
echo "=== MySQL OLTP Benchmark Completed ==="
echo "Total execution time: ${TOTAL_NS}ns (${TOTAL_DURATION} seconds)"
echo ""
echo "Workload summary:"
echo "- Sysbench version:        $(sysbench --version 2>/dev/null | head -1 || echo 'Unknown')"
echo "- Database:                $DB_NAME"
echo "- Tables:                  $TABLES"
echo "- Rows per table:          $TABLE_SIZE"
echo "- Threads:                 $THREADS"
echo "- Max time per phase:      $TIME_SEC seconds"
echo "- Read-only mode:          $([ $READ_ONLY -eq 1 ] && echo 'Yes' || echo 'No')"
echo ""
echo "Log file: $LOG_FILE"

# Extract simple summary from log
echo "Extracting performance summary..."
# Simple summary extraction with improved error handling
if [ -f "$LOG_FILE" ]; then
    echo "Extracting performance summary from: $LOG_FILE"
    python3 -c "
import re,json,sys,os
try:
    log_file = '$LOG_FILE'
    if os.path.exists(log_file):
        with open(log_file, 'r') as f:
            log = f.read()
        summary = {}
        
        # Extract various metrics from sysbench output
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
" 2>/dev/null || echo "Summary extraction failed, check log manually at: $LOG_FILE"
else
    echo "[WARN] Log file not found: $LOG_FILE"
fi

echo ""
echo "All MySQL OLTP benchmark processes completed."
echo "Detailed logs available at: $LOG_FILE"

# Optional: Write completion status (from original script)
CURRENT_TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S.%6N')
WORKLOAD_TYPE="mysql_oltp"
echo "=== MySQL OLTP Benchmark Completed ===" >> "$LOG_FILE"
echo "${CURRENT_TIMESTAMP} ${WORKLOAD_TYPE} ${TOTAL_NS}ns" >> "$LOG_FILE"
