#!/bin/bash
# 安装 Java, Maven, Tomcat
set -euo pipefail

echo "[INFO] Updating package index..."
sudo apt-get update -y

echo "[INFO] Installing OpenJDK, Maven, wget..."
sudo apt-get install -y openjdk-11-jdk maven wget unzip curl apache2-utils

echo "[INFO] Installing Tomcat 9..."
TOMCAT_VERSION=9.0.75
TOMCAT_DIR="/opt/tomcat"
sudo mkdir -p $TOMCAT_DIR
cd /tmp
wget https://downloads.apache.org/tomcat/tomcat-9/v$TOMCAT_VERSION/bin/apache-tomcat-$TOMCAT_VERSION.zip
sudo unzip -q apache-tomcat-$TOMCAT_VERSION.zip -d $TOMCAT_DIR
sudo mv $TOMCAT_DIR/apache-tomcat-$TOMCAT_VERSION $TOMCAT_DIR/latest
sudo chmod +x $TOMCAT_DIR/latest/bin/*.sh

echo "[INFO] Installation complete. Tomcat located at $TOMCAT_DIR/latest"
