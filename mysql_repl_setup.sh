#!/bin/bash
set -e

# Wait for MySQL servers to be ready
until mysqladmin ping -h mysql_principal --silent; do
  echo "Waiting for mysql_principal..."
  sleep 1
done
until mysqladmin ping -h mysql_secundario --silent; do
  echo "Waiting for mysql_secundario..."
  sleep 1
done

# Configure replication users and get master status
mysql -h mysql_principal -uroot -proot -e "CREATE OR REPLACE USER 'repl'@'%' IDENTIFIED WITH mysql_native_password BY 'replpass'; GRANT REPLICATION SLAVE ON *.* TO 'repl'@'%'; FLUSH PRIVILEGES;"
mysql -h mysql_secundario -uroot -proot -e "CREATE OR REPLACE USER 'repl'@'%' IDENTIFIED WITH mysql_native_password BY 'replpass'; GRANT REPLICATION SLAVE ON *.* TO 'repl'@'%'; FLUSH PRIVILEGES;"

MASTER_STATUS_1=$(mysql -h mysql_principal -uroot -proot -e "SHOW MASTER STATUS\G")
FILE1=$(echo "$MASTER_STATUS_1" | grep File | awk '{print $2}')
POS1=$(echo "$MASTER_STATUS_1" | grep Position | awk '{print $2}')

MASTER_STATUS_2=$(mysql -h mysql_secundario -uroot -proot -e "SHOW MASTER STATUS\G")
FILE2=$(echo "$MASTER_STATUS_2" | grep File | awk '{print $2}')
POS2=$(echo "$MASTER_STATUS_2" | grep Position | awk '{print $2}')

echo "Configuring mysql_secundario to replicate from mysql_principal..."
mysql -h mysql_secundario -uroot -proot -e "STOP SLAVE; CHANGE MASTER TO MASTER_HOST='mysql_principal', MASTER_USER='repl', MASTER_PASSWORD='replpass', MASTER_LOG_FILE='$FILE1', MASTER_LOG_POS=$POS1; START SLAVE;"

echo "Configuring mysql_principal to replicate from mysql_secundario..."
mysql -h mysql_principal -uroot -proot -e "STOP SLAVE; CHANGE MASTER TO MASTER_HOST='mysql_secundario', MASTER_USER='repl', MASTER_PASSWORD='replpass', MASTER_LOG_FILE='$FILE2', MASTER_LOG_POS=$POS2; START SLAVE;"

echo "Slave status on mysql_principal:"
mysql -h mysql_principal -uroot -proot -e "SHOW SLAVE STATUS\G"
echo "Slave status on mysql_secundario:"
mysql -h mysql_secundario -uroot -proot -e "SHOW SLAVE STATUS\G"

echo "Bidirectional replication setup completed."
