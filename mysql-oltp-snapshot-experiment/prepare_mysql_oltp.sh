#!/bin/bash
# MySQL database preparation script for sysbench - compatible with Ubuntu 16
# Based on working mysql_loads/mysql_prepare.sh

set -euo pipefail

# Default parameters
DB_NAME=sbtest
TABLES=16
TABLE_SIZE=100000
MYSQL_USER=root
MYSQL_PASS=""
MYSQL_HOST=localhost
MYSQL_PORT=3306
ENGINE=InnoDB
NUM_THREADS=10

# Parse command line arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --db) DB_NAME=$2; shift 2 ;;
    --tables) TABLES=$2; shift 2 ;;
    --table-size) TABLE_SIZE=$2; shift 2 ;;
    --user) MYSQL_USER=$2; shift 2 ;;
    --pass) MYSQL_PASS=$2; shift 2 ;;
    --host) MYSQL_HOST=$2; shift 2 ;;
    --port) MYSQL_PORT=$2; shift 2 ;;
    --engine) ENGINE=$2; shift 2 ;;
    --threads) NUM_THREADS=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done

echo "=== Starting MySQL Database Preparation ==="

# Build MySQL connection string (similar to original mysql_prepare.sh)
if [ -n "$MYSQL_PASS" ]; then
    MYSQL_OPTS="-h$MYSQL_HOST -P$MYSQL_PORT -u$MYSQL_USER -p$MYSQL_PASS"
else
    MYSQL_OPTS="-h$MYSQL_HOST -P$MYSQL_PORT -u$MYSQL_USER"
fi

# Verify MySQL connection
echo "Checking MySQL connection..."
if ! mysql $MYSQL_OPTS -e "SELECT 'Connection Successful';" 2>/dev/null; then
    echo "Error: Cannot connect to MySQL. Please check credentials:"
    echo "  Host: $MYSQL_HOST:$MYSQL_PORT"
    echo "  User: $MYSQL_USER"
    echo "  Password: $([ -n "$MYSQL_PASS" ] && echo '***' || echo 'none')"
    echo ""
    echo "If you get ERROR 1698, try running: ./fix_error_1698.sh"
    exit 1
fi

# Create database
echo "Connection successful. Creating database '$DB_NAME'..."
mysql $MYSQL_OPTS -e "CREATE DATABASE IF NOT EXISTS \`$DB_NAME\`;"

# Verify database creation
if ! mysql $MYSQL_OPTS -e "SHOW DATABASES LIKE '$DB_NAME';" | grep -q "$DB_NAME"; then
    echo "Error: Failed to create database $DB_NAME. Check permissions."
    exit 1
fi

echo "Database created successfully. Preparing SysBench tables..."
echo "This might take several minutes depending on the table size..."
echo "Parameters: tables=$TABLES, table_size=$TABLE_SIZE, threads=$NUM_THREADS"

# Use sysbench with compatible syntax (based on original mysql_prepare.sh)
# Try sysbench 0.4.x syntax first (Ubuntu 16 compatibility)
echo "Attempting sysbench preparation with Ubuntu 16 compatible syntax..."

# Build sysbench command - use the working syntax from original script
if [ -n "$MYSQL_PASS" ]; then
    SYSBENCH_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-password=$MYSQL_PASS --mysql-db=$DB_NAME --oltp-table-size=$TABLE_SIZE --num-threads=$NUM_THREADS prepare"
else
    SYSBENCH_CMD="sysbench --test=oltp --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-db=$DB_NAME --oltp-table-size=$TABLE_SIZE --num-threads=$NUM_THREADS prepare"
fi

echo "Running: $SYSBENCH_CMD"
if eval $SYSBENCH_CMD; then
    echo "Sysbench preparation completed successfully."
else
    echo "Sysbench 0.4.x syntax failed. Trying alternative methods..."
    
    # Try newer sysbench syntax
    echo "Trying newer sysbench syntax..."
    if [ -n "$MYSQL_PASS" ]; then
        ALT_CMD="sysbench oltp_read_write --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-password=$MYSQL_PASS --mysql-db=$DB_NAME --tables=$TABLES --table-size=$TABLE_SIZE --threads=$NUM_THREADS prepare"
    else
        ALT_CMD="sysbench oltp_read_write --mysql-host=$MYSQL_HOST --mysql-user=$MYSQL_USER --mysql-db=$DB_NAME --tables=$TABLES --table-size=$TABLE_SIZE --threads=$NUM_THREADS prepare"
    fi
    
    echo "Running: $ALT_CMD"
    if eval $ALT_CMD; then
        echo "Alternative sysbench syntax succeeded."
    else
        echo "Both sysbench syntaxes failed. Manual table creation required."
        echo "Creating basic test table manually..."
        
        # Manual table creation as fallback
        mysql $MYSQL_OPTS -e "USE $DB_NAME; CREATE TABLE IF NOT EXISTS sbtest1 (
            id INT PRIMARY KEY AUTO_INCREMENT,
            k INT DEFAULT 0,
            c CHAR(120) DEFAULT '',
            pad CHAR(60) DEFAULT ''
        ) ENGINE=$ENGINE;"
        
        # Insert some test data
        mysql $MYSQL_OPTS -e "USE $DB_NAME; INSERT INTO sbtest1 (k, c, pad) SELECT 
            FLOOR(RAND() * 100000), 
            CONCAT('test-', LPAD(ROW_NUMBER() OVER (), 10, '0')),
            CONCAT('pad-', LPAD(ROW_NUMBER() OVER (), 10, '0'))
            FROM information_schema.columns LIMIT $TABLE_SIZE;" 2>/dev/null || true
        
        echo "Manual table creation completed."
    fi
fi

# Verify tables were created
echo "Verifying tables were created..."
TABLE_LIST=$(mysql $MYSQL_OPTS -e "USE $DB_NAME; SHOW TABLES;" 2>/dev/null)
TABLE_COUNT=$(echo "$TABLE_LIST" | grep -c "sbtest" || echo "0")

if [ "$TABLE_COUNT" -eq 0 ]; then
    echo "Error: No tables were created. Please check the error messages above."
    echo ""
    echo "Debug information:"
    echo "Sysbench version: $(sysbench --version 2>/dev/null || echo 'N/A')"
    echo "Available tests: $(sysbench --help 2>/dev/null | grep -A 10 'tests:' || echo 'N/A')"
    exit 1
fi

echo "=== MySQL Database Preparation Complete ==="
echo "Database '$DB_NAME' is now ready for benchmarking"
echo "Created $TABLE_COUNT sbtest tables in $DB_NAME database"
echo ""
echo "Table list:"
mysql $MYSQL_OPTS -e "USE $DB_NAME; SHOW TABLES;"
echo ""
echo "Sample data from first table:"
mysql $MYSQL_OPTS -e "USE $DB_NAME; SELECT COUNT(*) as row_count FROM sbtest1;" 2>/dev/null || echo "Table check failed"
echo ""
echo "You can now run run_mysql_oltp_experiment.sh or run_simple_experiment.sh"
