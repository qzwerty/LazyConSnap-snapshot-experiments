#!/bin/bash
# MySQL cleanup script for MySQL 14.14 and sysbench 0.4.12

# MySQL connection parameters
MYSQL_HOST="localhost"
MYSQL_USER="root"
MYSQL_PASS="1234"
MYSQL_DB="sbtest"

echo "=== MySQL Test Cleanup ==="
echo "WARNING: This will remove all test data from the MySQL database!"
echo "Press CTRL+C within 5 seconds to cancel..."
sleep 5

# Clean up the database tables - using sysbench 0.4.12 syntax
echo "Cleaning up MySQL test database..."
sysbench \
  --test=oltp \
  --mysql-host=$MYSQL_HOST \
  --mysql-user=$MYSQL_USER \
  --mysql-password=$MYSQL_PASS \
  --mysql-db=$MYSQL_DB \
  cleanup

# Drop the test database 
echo "Dropping test database $MYSQL_DB..."
mysql -h$MYSQL_HOST -u$MYSQL_USER -p$MYSQL_PASS -e "DROP DATABASE IF EXISTS $MYSQL_DB;"

echo "=== MySQL Cleanup Completed ==="
echo "All test data has been removed."
