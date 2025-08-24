#!/bin/bash
# MySQL fixed workload script specifically for sysbench 0.4.12
# 该脚本执行固定数量的工作负载，通常需要3-5分钟完成

# Record script start time with improved precision
SCRIPT_START_TIME=$(date +%s.%N)

# MySQL connection parameters
MYSQL_HOST="localhost"
MYSQL_USER="root"
MYSQL_PASS="1234"
MYSQL_DB="sbtest"
MYSQL_OPTS="-h$MYSQL_HOST -u$MYSQL_USER -p$MYSQL_PASS"

# SysBench parameters - 适度增加工作量达到3-5分钟
NUM_THREADS=4       
TABLE_SIZE=100000   # 增加到原来的两倍
MAX_TIME=90         # 增加到90秒的最大时间

# 固定工作量配置 - 增加请求数目但仍保持安全
READONLY_MAX_REQUESTS=20000    # 增加一倍
READWRITE_MAX_REQUESTS=10000   # 增加一倍
SIMPLE_MAX_REQUESTS=5000       # 增加一倍以上
ADDITIONAL_REQUESTS=5000       # 新增测试阶段

echo "=== Starting MySQL Fixed Workload for SysBench 0.4.12 ==="
echo "Running an adjusted workload targeting 3-5 minutes..."
echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Beginning MySQL benchmark"

# 检查数据库连接
echo "Checking database connection..."
if ! mysql $MYSQL_OPTS -e "USE $MYSQL_DB; SELECT 1 LIMIT 1;" &>/dev/null; then
    echo "Creating database $MYSQL_DB if it doesn't exist..."
    mysql $MYSQL_OPTS -e "CREATE DATABASE IF NOT EXISTS $MYSQL_DB;"
    
    if [ $? -ne 0 ]; then
        echo "Error: Cannot create database $MYSQL_DB."
        exit 1
    fi
fi

echo "Checking if tables exist in $MYSQL_DB..."
tables=$(mysql $MYSQL_OPTS -e "USE $MYSQL_DB; SHOW TABLES;" 2>/dev/null)
if [[ -z "$tables" || "$tables" != *"sbtest"* ]]; then
    echo "Tables not found. Preparing test tables..."
    sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-password=$MYSQL_PASS --mysql-db=$MYSQL_DB --oltp-table-size=$TABLE_SIZE prepare
    
    if [ $? -ne 0 ]; then
        echo "Error: Failed to prepare tables. Please check sysbench and MySQL setup."
        exit 1
    fi
    echo "Tables prepared successfully."
else
    echo "Tables already exist."
fi

# 对于sysbench 0.4.12的基本命令
BASE_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-password=$MYSQL_PASS --mysql-db=$MYSQL_DB --num-threads=$NUM_THREADS --oltp-table-size=$TABLE_SIZE --max-time=$MAX_TIME"

echo "Connection successful. Starting fixed workload..."

# 运行函数带超时保护
run_with_timeout() {
    local cmd=$1
    local timeout_seconds=$2
    local description=$3
    
    echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Starting $description"
    
    # 启动命令但在后台运行
    eval "$cmd" &
    local cmd_pid=$!
    
    # 等待直到命令完成或超时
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
        
        # 每10秒输出等待状态
        if [ $((waited % 10)) -eq 0 ]; then
            echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Still waiting on $description ($waited seconds so far)"
        fi
        
        sleep 1
        waited=$(($(date +%s) - start_wait))
    done
    
    # 获取返回码
    wait $cmd_pid
    return $?
}

# 阶段1: 只读操作测试
echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Phase 1: Running read-only operations"
readonly_start=$(date +%s.%N)
run_with_timeout "$BASE_CMD --oltp-read-only=on --max-requests=$READONLY_MAX_REQUESTS run" 150 "read-only test"
readonly_exit_code=$?
readonly_end=$(date +%s.%N)
readonly_duration=$(echo "$readonly_end - $readonly_start" | bc -l)
readonly_duration=$(printf "%.6f" $readonly_duration)

# 如果测试失败或超时，尝试再次验证数据库连接
if [ $readonly_exit_code -ne 0 ]; then
    echo "Warning: Read-only test exited abnormally. Checking database status..."
    if ! mysql $MYSQL_OPTS -e "USE $MYSQL_DB; SELECT COUNT(*) FROM sbtest;" &>/dev/null; then
        echo "Error: Cannot access tables. Database may be locked or corrupted."
        echo "Attempting to repair..."
        mysql $MYSQL_OPTS -e "REPAIR TABLE sbtest;"
    fi
fi

# 短暂休息，允许系统恢复
echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Short break between test phases"
sleep 3  # 减少休息时间以增加总体效率

# 阶段2: 读写混合操作测试
echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Phase 2: Running read-write operations"
readwrite_start=$(date +%s.%N)
run_with_timeout "$BASE_CMD --oltp-read-only=off --max-requests=$READWRITE_MAX_REQUESTS run" 150 "read-write test"
readwrite_exit_code=$?
readwrite_end=$(date +%s.%N)
readwrite_duration=$(echo "$readwrite_end - $readwrite_start" | bc -l)
readwrite_duration=$(printf "%.6f" $readwrite_duration)

# 短暂休息
echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Short break between test phases"
sleep 3

# 阶段3: 简单操作测试
echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Phase 3: Running additional read-only operations"
simple_start=$(date +%s.%N)
run_with_timeout "$BASE_CMD --oltp-read-only=on --max-requests=$SIMPLE_MAX_REQUESTS run" 150 "simple read-only test"
simple_exit_code=$?
simple_end=$(date +%s.%N)
simple_duration=$(echo "$simple_end - $simple_start" | bc -l)
simple_duration=$(printf "%.6f" $simple_duration)

# 短暂休息
echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Short break between test phases"
sleep 3

# 阶段4: 额外读写测试（新增阶段）
echo "[$(date '+%Y-%m-%d %H:%M:%S.%6N')] Phase 4: Running final read-write operations"
additional_start=$(date +%s.%N)
run_with_timeout "$BASE_CMD --oltp-read-only=off --max-requests=$ADDITIONAL_REQUESTS run" 150 "additional read-write test"
additional_exit_code=$?
additional_end=$(date +%s.%N)
additional_duration=$(echo "$additional_end - $additional_start" | bc -l)
additional_duration=$(printf "%.6f" $additional_duration)

# 计算精确执行时间（纳秒）
SCRIPT_END_TIME=$(date +%s.%N)
TOTAL_DURATION=$(echo "$SCRIPT_END_TIME - $SCRIPT_START_TIME" | bc -l)
TOTAL_NS=$(echo "$TOTAL_DURATION * 1000000000 / 1" | bc)

echo "=== MySQL Workload Completed ==="
echo "Total execution time: ${TOTAL_NS}ns"
echo ""
echo "Phase details:"
echo "1. Read-only phase:           ${readonly_duration} seconds (exit code: $readonly_exit_code)"
echo "2. Read-write phase:          ${readwrite_duration} seconds (exit code: $readwrite_exit_code)"
echo "3. Additional read-only phase: ${simple_duration} seconds (exit code: $simple_exit_code)"
echo "4. Final read-write phase:     ${additional_duration} seconds (exit code: $additional_exit_code)"
echo ""
echo "Workload summary:"
echo "- Sysbench version:        0.4.12"
echo "- Total read-only requests:    $READONLY_MAX_REQUESTS + $SIMPLE_MAX_REQUESTS"
echo "- Total read-write requests:   $READWRITE_MAX_REQUESTS + $ADDITIONAL_REQUESTS"
echo "- Rows per table:              $TABLE_SIZE"
echo "- Threads:                     $NUM_THREADS"
echo "- Max time per phase:          $MAX_TIME seconds"
echo "All MySQL test processes have been completed."

# 写入完成状态到远程位置，包含精确时间
CURRENT_TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S.%6N')
WORKLOAD_TYPE="mysql_load"
REMOTE_SERVER="192.168.197.110"
REMOTE_PATH="/m2disk/qz/performanceTest/countings"

ssh ${REMOTE_SERVER} "echo '=== MySQL Workload Completed ===' >> ${REMOTE_PATH}" 2>/dev/null
ssh ${REMOTE_SERVER} "echo '${CURRENT_TIMESTAMP} ${WORKLOAD_TYPE} ${TOTAL_NS}ns' >> ${REMOTE_PATH}" 2>/dev/null
