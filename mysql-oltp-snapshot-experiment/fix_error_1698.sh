#!/bin/bash
set -euo pipefail
# 简单粗暴修复 ERROR 1698 - 直接修改 mysql.user 表

echo "[INFO] 快速修复 MySQL ERROR 1698 (auth_socket) 问题..."

# 检查当前状态
echo "[DEBUG] 当前认证配置："
sudo mysql -e "SELECT user,host,plugin FROM mysql.user WHERE user='root';" 2>/dev/null || {
  echo "[ERROR] 无法连接MySQL，请先启动服务：sudo systemctl start mysql"
  exit 1
}

echo ""
echo "[INFO] 正在修复认证方式..."

# 使用最直接的方法：UPDATE mysql.user 表
sudo mysql << 'EOF'
UPDATE mysql.user SET plugin='mysql_native_password' WHERE user='root';
UPDATE mysql.user SET authentication_string='' WHERE user='root';
FLUSH PRIVILEGES;
SELECT user,host,plugin,authentication_string FROM mysql.user WHERE user='root';
EOF

echo ""
echo "[INFO] 重启MySQL服务以确保生效..."
sudo systemctl restart mysql
sleep 3

echo "[INFO] 测试连接..."
if mysql -uroot -e "SELECT 'Connection successful!' AS status, VERSION(), USER();" 2>/dev/null; then
  echo ""
  echo "[SUCCESS] ✅ ERROR 1698 已修复！现在可以使用 mysql -uroot 连接"
  echo ""
  echo "接下来可以运行："
  echo "  ./prepare_mysql_oltp.sh --tables 8 --table-size 50000"
  echo "  ./run_simple_experiment.sh --duration 120 --scenario write-heavy"
else
  echo ""
  echo "[ERROR] ❌ 修复失败，请检查 MySQL 错误日志："
  echo "  sudo journalctl -u mysql -n 20"
  exit 1
fi
