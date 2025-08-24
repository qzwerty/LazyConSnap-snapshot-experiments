#!/bin/bash
# 安装 Java, Maven, Tomcat
set -euo pipefail

echo "[INFO] Updating package index..."
sudo apt-get update -y

echo "[INFO] Installing OpenJDK 11, Maven, wget..."
set +e
sudo apt-get install -y openjdk-11-jdk maven wget unzip curl apache2-utils
RC=$?
set -e
if [ $RC -ne 0 ]; then
	echo "[WARN] apt install openjdk-11-jdk failed (exit $RC). Trying fallback PPA for older Ubuntu releases..."
	sudo apt-get install -y software-properties-common || true
	# Add OpenJDK PPA (common fallback for older Ubuntu)
	if ! sudo add-apt-repository -y ppa:openjdk-r/ppa >/dev/null 2>&1; then
		echo "[WARN] add-apt-repository failed or not available. Will attempt apt update and retry installation."
	else
		sudo apt-get update -y
	fi
	sudo apt-get install -y openjdk-11-jdk maven wget unzip curl apache2-utils || true
fi

# verify java 11 is available
if command -v java >/dev/null 2>&1; then
	JAVA_VER=$(java -version 2>&1 | head -n1 || true)
	if echo "$JAVA_VER" | grep -E "(11|openjdk version \"11)" >/dev/null 2>&1; then
		echo "[INFO] Java detected: $JAVA_VER"
	else
		echo "[ERROR] Java 11 not found after installation attempts. Output: $JAVA_VER"
		echo "Please install OpenJDK 11 manually. On Ubuntu try: sudo apt-get install -y openjdk-11-jdk or add a distro-specific package source."
		exit 1
	fi
else
	echo "[ERROR] java command not found after installation attempts. Please install OpenJDK 11 manually."
	exit 1
fi

echo "[INFO] Installing Tomcat 9..."
TOMCAT_VERSION=9.0.108
TOMCAT_DIR="/opt/tomcat"
sudo mkdir -p $TOMCAT_DIR
cd /tmp
wget https://downloads.apache.org/tomcat/tomcat-9/v$TOMCAT_VERSION/bin/apache-tomcat-$TOMCAT_VERSION.zip
sudo unzip -q apache-tomcat-$TOMCAT_VERSION.zip -d $TOMCAT_DIR
sudo mv $TOMCAT_DIR/apache-tomcat-$TOMCAT_VERSION $TOMCAT_DIR/latest
sudo chmod +x $TOMCAT_DIR/latest/bin/*.sh

echo "[INFO] Installation complete. Tomcat located at $TOMCAT_DIR/latest"
