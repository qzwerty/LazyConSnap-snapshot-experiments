#!/bin/bash
set -euo pipefail
DB_NAME=sbtest
TABLES=16
TABLE_SIZE=100000
MYSQL_USER=root
MYSQL_PASS=""
MYSQL_HOST=127.0.0.1
MYSQL_PORT=3306
ENGINE=InnoDB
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
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
MYSQL_CMD=(mysql -h "$MYSQL_HOST" -P "$MYSQL_PORT" -u "$MYSQL_USER")
if [ -n "$MYSQL_PASS" ]; then MYSQL_CMD+=( -p"$MYSQL_PASS" ); fi
# Create database
"${MYSQL_CMD[@]}" -e "CREATE DATABASE IF NOT EXISTS \`$DB_NAME\`;"
# Prepare sysbench schema
CMD=(sysbench /usr/share/sysbench/oltp_read_write.lua --mysql-host=$MYSQL_HOST --mysql-port=$MYSQL_PORT --mysql-user=$MYSQL_USER)
[ -n "$MYSQL_PASS" ] && CMD+=(--mysql-password=$MYSQL_PASS)
CMD+=(--mysql-db=$DB_NAME --tables=$TABLES --table-size=$TABLE_SIZE --db-driver=mysql --mysql-storage-engine=$ENGINE prepare)
echo "[INFO] Preparing dataset: tables=$TABLES table_size=$TABLE_SIZE engine=$ENGINE"
"${CMD[@]}"
echo "[INFO] Preparation done."
