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
    echo "[INFO] Configuring root user for password authentication (lab use)."
    sudo mysql -e "
      ALTER USER 'root'@'localhost' IDENTIFIED WITH mysql_native_password BY '';
      CREATE USER IF NOT EXISTS 'root'@'127.0.0.1' IDENTIFIED BY '';
      GRANT ALL PRIVILEGES ON *.* TO 'root'@'localhost' WITH GRANT OPTION;
      GRANT ALL PRIVILEGES ON *.* TO 'root'@'127.0.0.1' WITH GRANT OPTION;
      FLUSH PRIVILEGES;
    " 2>/dev/null || {
      echo "[WARN] ALTER failed, trying CREATE approach..."
      sudo mysql -e "
        DROP USER IF EXISTS 'root'@'localhost';
        CREATE USER 'root'@'localhost' IDENTIFIED BY '';
        CREATE USER IF NOT EXISTS 'root'@'127.0.0.1' IDENTIFIED BY '';
        GRANT ALL PRIVILEGES ON *.* TO 'root'@'localhost' WITH GRANT OPTION;
        GRANT ALL PRIVILEGES ON *.* TO 'root'@'127.0.0.1' WITH GRANT OPTION;
        FLUSH PRIVILEGES;
      "
    }
    # Verify fix
    if mysql -uroot -e 'SELECT 1' >/dev/null 2>&1; then
      echo "[SUCCESS] Root access configured successfully."
    else
      echo "[WARN] Automatic fix failed. Run ./fix_mysql_permissions.sh if needed."
    fi
  else
    echo "[ERROR] Cannot access MySQL. Check service: sudo systemctl status mysql"; exit 1;
  fi
else
  echo "[INFO] Root MySQL access already working."
fi
echo "[INFO] Installation complete. Run ./prepare_mysql_oltp.sh to prepare data set."
