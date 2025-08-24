#!/bin/bash
# MySQL cleanup script - based on working mysql_loads/mysql_cleanup.sh
# Compatible with sysbench 0.4.x and newer versions

set -euo pipefail

# Default parameters
MYSQL_HOST="localhost"
MYSQL_USER="root"
MYSQL_PASS=""
MYSQL_DB="sbtest"
MYSQL_PORT=3306

# Parse command line arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --host) MYSQL_HOST=$2; shift 2 ;;
    --user) MYSQL_USER=$2; shift 2 ;;
    --pass) MYSQL_PASS=$2; shift 2 ;;
    --db) MYSQL_DB=$2; shift 2 ;;
    --port) MYSQL_PORT=$2; shift 2 ;;
    -y|--yes) SKIP_CONFIRM=1; shift 1 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

echo "=== MySQL Test Cleanup ==="
echo "WARNING: This will remove all test data from the MySQL database!"
echo "Database: $MYSQL_DB on $MYSQL_HOST:$MYSQL_PORT"
echo "User: $MYSQL_USER"

if [ "${SKIP_CONFIRM:-0}" -eq 0 ]; then
    echo "Press CTRL+C within 5 seconds to cancel..."
    sleep 5
fi

# Build MySQL connection string
if [ -n "$MYSQL_PASS" ]; then
    MYSQL_OPTS="-h$MYSQL_HOST -P$MYSQL_PORT -u$MYSQL_USER -p$MYSQL_PASS"
else
    MYSQL_OPTS="-h$MYSQL_HOST -P$MYSQL_PORT -u$MYSQL_USER"
fi

# Check connection first
echo "Checking MySQL connection..."
if ! mysql $MYSQL_OPTS -e "SELECT 'Connection test';" 2>/dev/null; then
    echo "Error: Cannot connect to MySQL. Please check credentials."
    echo "If you get ERROR 1698, try running: ./fix_error_1698.sh"
    exit 1
fi

# Clean up with sysbench (try the working syntax first)
echo "Cleaning up MySQL test database with sysbench..."

# Try sysbench 0.4.x syntax first (Ubuntu 16 compatibility)
if [ -n "$MYSQL_PASS" ]; then
    SYSBENCH_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-password=$MYSQL_PASS --mysql-db=$MYSQL_DB cleanup"
else
    SYSBENCH_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-db=$MYSQL_DB cleanup"
fi

echo "Running: $SYSBENCH_CMD"
if eval $SYSBENCH_CMD 2>/dev/null; then
    echo "Sysbench cleanup completed successfully."
else
    echo "Sysbench cleanup failed or not available. Proceeding with manual cleanup..."
    
    # Manual cleanup - drop tables
    echo "Removing sbtest tables manually..."
    mysql $MYSQL_OPTS -e "USE $MYSQL_DB; SHOW TABLES;" 2>/dev/null | grep sbtest | while read table; do
        echo "Dropping table: $table"
        mysql $MYSQL_OPTS -e "USE $MYSQL_DB; DROP TABLE IF EXISTS $table;" 2>/dev/null || true
    done
fi

# Drop the test database
echo "Dropping test database $MYSQL_DB..."
mysql $MYSQL_OPTS -e "DROP DATABASE IF EXISTS $MYSQL_DB;" 2>/dev/null

# Verify cleanup
echo "Verifying cleanup..."
DB_EXISTS=$(mysql $MYSQL_OPTS -e "SHOW DATABASES LIKE '$MYSQL_DB';" 2>/dev/null | grep -c "$MYSQL_DB" || echo "0")
if [ "$DB_EXISTS" -eq 0 ]; then
    echo "Database successfully removed."
else
    echo "Warning: Database may still exist. Manual verification recommended."
fi

# Clean log files
if [ -d "./logs" ]; then
    echo "Cleaning log files..."
    rm -f ./logs/sysbench_*.log
    rm -f ./logs/simple_loop.log
    echo "Log files cleaned."
fi

echo "=== MySQL Cleanup Completed ==="
echo "All test data has been removed."
echo ""
echo "To recreate the test environment, run:"
echo "  ./prepare_mysql_oltp.sh --tables 16 --table-size 100000"
