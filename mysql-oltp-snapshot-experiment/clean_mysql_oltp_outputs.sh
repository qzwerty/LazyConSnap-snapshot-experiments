#!/bin/bash
LOGDIR=./logs
DB_NAME=sbtest
MYSQL_USER=root
MYSQL_PASS=""
MYSQL_HOST=127.0.0.1
MYSQL_PORT=3306
DROP_DB=0
while [[ $# -gt 0 ]]; do
  case $1 in
    --drop-db) DROP_DB=1; shift 1 ;;
    --db) DB_NAME=$2; shift 2 ;;
    --user) MYSQL_USER=$2; shift 2 ;;
    --pass) MYSQL_PASS=$2; shift 2 ;;
    --host) MYSQL_HOST=$2; shift 2 ;;
    --port) MYSQL_PORT=$2; shift 2 ;;
    *) echo "Unknown option $1"; exit 1 ;;
  esac
done
echo "[INFO] Cleaning logs..."
rm -rf "$LOGDIR"
mkdir -p "$LOGDIR"
if [ $DROP_DB -eq 1 ]; then
  MYSQL_CMD=(mysql -h "$MYSQL_HOST" -P "$MYSQL_PORT" -u "$MYSQL_USER")
  [ -n "$MYSQL_PASS" ] && MYSQL_CMD+=( -p"$MYSQL_PASS" )
  "${MYSQL_CMD[@]}" -e "DROP DATABASE IF EXISTS \`$DB_NAME\`;" || true
  echo "[INFO] Dropped database $DB_NAME"
fi
echo "[INFO] Done."
