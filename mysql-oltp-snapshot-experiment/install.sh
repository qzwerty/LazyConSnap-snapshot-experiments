#!/bin/bash
set -euo pipefail
echo "[INFO] Updating package index..."
sudo apt-get update -y
# Install MySQL server & client and sysbench
echo "[INFO] Installing MySQL Server & sysbench..."
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y mysql-server mysql-client sysbench time
# Ensure MySQL service started
sudo systemctl enable mysql || true
sudo systemctl start mysql || sudo service mysql start || true
# Secure basic root access (skip interactive secure installation, set empty root password if using auth_socket)
echo "[INFO] Verifying MySQL root accessibility..."
if ! mysql -uroot -e 'SELECT 1' >/dev/null 2>&1; then
  echo "[WARN] Root login without password failed. Trying with sudo mysql ..."
  if sudo mysql -e 'SELECT 1' >/dev/null 2>&1; then
    echo "[INFO] Creating root user accessible via localhost with no password (lab only)."
    sudo mysql -e "CREATE USER IF NOT EXISTS 'root'@'localhost' IDENTIFIED BY ''; GRANT ALL PRIVILEGES ON *.* TO 'root'@'localhost' WITH GRANT OPTION; FLUSH PRIVILEGES;"
  else
    echo "[ERROR] Cannot access MySQL root. Manual intervention needed."; exit 1;
  fi
fi
echo "[INFO] Installation complete. Run ./prepare_mysql_oltp.sh to prepare data set."
