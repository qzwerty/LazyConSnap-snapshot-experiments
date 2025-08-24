#!/bin/bash
# MySQL database preparation script for MySQL 14.14 and sysbench 0.4.12

# MySQL connection parameters - 避免交互式密码提示
MYSQL_HOST="localhost"
MYSQL_USER="root"
MYSQL_PASS="1234"
MYSQL_DB="sbtest"
MYSQL_OPTS="-h$MYSQL_HOST -u$MYSQL_USER -p$MYSQL_PASS"

# SysBench parameters
NUM_THREADS=10
TABLE_SIZE=100000

echo "=== Starting MySQL Database Preparation ==="

# 验证MySQL连接并显示错误信息
echo "Checking MySQL connection..."
if ! mysql $MYSQL_OPTS -e "SELECT 'Connection Successful';" 2>/dev/null; then
    echo "Error: Cannot connect to MySQL. Please check credentials:"
    echo "  Host: $MYSQL_HOST"
    echo "  User: $MYSQL_USER"
    echo "  Password: (hidden)"
    exit 1
fi

# 成功连接后创建数据库
echo "Connection successful. Creating database '$MYSQL_DB'..."
mysql $MYSQL_OPTS -e "CREATE DATABASE IF NOT EXISTS $MYSQL_DB;" 

# 确认数据库创建成功
if ! mysql $MYSQL_OPTS -e "SHOW DATABASES LIKE '$MYSQL_DB';" | grep -q "$MYSQL_DB"; then
    echo "Error: Failed to create database $MYSQL_DB. Check permissions."
    exit 1
fi

echo "Database created successfully. Preparing SysBench tables..."
echo "This might take several minutes depending on the table size..."

# 使用sysbench 0.4.12语法准备表
# 显示全部错误输出以便诊断
sysbench \
  --test=oltp \
  --mysql-host=$MYSQL_HOST \
  --mysql-user=$MYSQL_USER \
  --mysql-password=$MYSQL_PASS \
  --mysql-db=$MYSQL_DB \
  --oltp-table-size=$TABLE_SIZE \
  --num-threads=$NUM_THREADS \
  prepare

# 检查表是否创建成功
echo "Verifying tables were created..."
TABLE_LIST=$(mysql $MYSQL_OPTS -e "USE $MYSQL_DB; SHOW TABLES;" 2>/dev/null)
TABLE_COUNT=$(echo "$TABLE_LIST" | grep -c "sbtest")

if [ "$TABLE_COUNT" -eq 0 ]; then
    echo "Error: No tables were created. sysbench prepare command may have failed."
    echo "Check the error messages above."
    exit 1
fi

echo "=== MySQL Database Preparation Complete ==="
echo "Database '$MYSQL_DB' is now ready for benchmarking"
echo "Created $TABLE_COUNT tables in $MYSQL_DB database"
echo ""
# 输出表列表以便确认
mysql $MYSQL_OPTS -e "USE $MYSQL_DB; SHOW TABLES;"
echo ""
echo "You can now run mysql_workload.sh to start the workload"
