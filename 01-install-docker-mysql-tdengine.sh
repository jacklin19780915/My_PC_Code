#!/bin/bash
set -euo pipefail

echo "==============================================="
echo "     脚本 1/2：安装 Docker + MySQL 8.0 + TDengine"
echo "==============================================="

# ========================== 固定配置 ==========================
MYSQL_PWD="Pst@1597503"
TD_PWD="Pst@1597503"
TIMEZONE="Asia/Shanghai"
MYSQL_CONTAINER_NAME="mysql8.0"
DB1="klick"
DB2="nacos_config"

# ========================== 端口检查函数 ==========================
check_port() {
  if ss -tuln | grep -q ":$1 "; then
    echo "❌ 端口$1 已被占用，退出"
    exit 1
  fi
}

# ========================== 1 安装并配置 Docker ==========================
echo -e "\n[1/3] 安装 Docker & 配置镜像源"
yum install -y yum-utils device-mapper-persistent-data lvm2
yum-config-manager --add-repo http://mirrors.aliyun.com/docker-ce/linux/centos/docker-ce.repo
yum install -y docker-ce docker-ce-cli containerd.io

mkdir -p /etc/docker
cat > /etc/docker/daemon.json <<EOF
{
"registry-mirrors":[
"https://docker.m.daocloud.io",
"https://hub.rat.dev",
"https://dockerproxy.cn"
],
"log-driver": "json-file",
"log-opts": {"max-size": "100m","max-file":"3"}
}
EOF

systemctl daemon-reload
systemctl enable --now docker
docker info
echo -e "\n✅ Docker 安装并启动完成"

# ========================== 2 部署 MySQL 8.0（已修复：建库+远程授权+导数据）==========================
echo -e "\n[2/3] 部署 MySQL 8.0"
check_port 3306

# 创建挂载目录
MYSQL_DIR="/usr/local/mysql8"
mkdir -p ${MYSQL_DIR}/{data,conf,logs}

# 清理旧容器
docker rm -f ${MYSQL_CONTAINER_NAME} 2>/dev/null

# 启动 MySQL8 容器
docker run -d \
  --name ${MYSQL_CONTAINER_NAME} \
  --restart=always \
  -p 3306:3306 \
  -e MYSQL_ROOT_PASSWORD=${MYSQL_PWD} \
  -e MYSQL_CHARACTER_SET_SERVER=utf8mb4 \
  -e MYSQL_COLLATION_SERVER=utf8mb4_general_ci \
  -v ${MYSQL_DIR}/data:/var/lib/mysql \
  -v ${MYSQL_DIR}/conf:/etc/mysql/conf.d \
  -v ${MYSQL_DIR}/logs:/var/log/mysql \
  -e TZ=${TIMEZONE} \
  mysql:8.0

# 等待 MySQL 完全启动
echo "等待 MySQL 启动中（10秒）..."
sleep 10

# 开启 root 远程访问权限（MySQL8 兼容）
echo "开启 MySQL 远程访问权限..."
docker exec ${MYSQL_CONTAINER_NAME} mysql -uroot -p${MYSQL_PWD} -e "
USE mysql;
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%' IDENTIFIED BY '${MYSQL_PWD}';
ALTER USER 'root'@'%' IDENTIFIED WITH mysql_native_password BY '${MYSQL_PWD}';
FLUSH PRIVILEGES;
"

# 自动创建两个数据库（utf8mb4）
echo "创建数据库：${DB1}、${DB2}"
docker exec ${MYSQL_CONTAINER_NAME} mysql -uroot -p${MYSQL_PWD} -e "
CREATE DATABASE IF NOT EXISTS ${DB1} CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
CREATE DATABASE IF NOT EXISTS ${DB2} CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
"

# 自动导入 SQL 文件（脚本同目录）
echo "导入 SQL 数据文件..."
if [ -f "./klick.sql" ]; then
  docker exec -i ${MYSQL_CONTAINER_NAME} mysql -uroot -p${MYSQL_PWD} ${DB1} < klick.sql
  echo "✅ 已导入 klick.sql"
fi
if [ -f "./nacos_config.sql" ]; then
  docker exec -i ${MYSQL_CONTAINER_NAME} mysql -uroot -p${MYSQL_PWD} ${DB2} < nacos_config.sql
  echo "✅ 已导入 nacos_config.sql"
fi

echo -e "\n✅ MySQL 8.0 部署 + 建库 + 导数据 全部完成"

# ========================== 3 部署 TDengine ==========================
echo -e "\n[3/3] 部署 TDengine"
check_port 6030
check_port 6041
check_port 6042

# 清理旧容器
docker rm -f tdengine 2>/dev/null

# 创建目录并授权
mkdir -p /pst/soft/taos/{data,log}
chmod 777 /pst/soft/taos/{data,log}

# 启动 TDengine 容器
docker run -d \
--name tdengine \
--restart=always \
-v /pst/soft/taos/data:/var/lib/taos \
-v /pst/soft/taos/log:/var/log/taos \
-p 6030:6030 \
-p 6041:6041 \
-p 6042:6042 \
-e TAOS_TIMEZONE=${TIMEZONE} \
tdengine/tdengine

# 等待 TDengine 启动完成
sleep 15

# 自动修改密码 + 创建数据库和表
docker exec tdengine sh -c "
taos -h localhost -u root -p taosdata -e \"alter user root pass '${TD_PWD}';\"
taos -h localhost -u root -p '${TD_PWD}' -e \"
CREATE DATABASE klick PRECISION 'ms' KEEP 365 DURATION 10 BUFFER 16;
USE klick;
CREATE TABLE test(ts timestamp, sensor_data float);
CREATE STABLE iot_node_history (ts timestamp, sensor_data varchar(1024)) TAGS (node_id bigint);
CREATE STABLE iot_sensor_history (ts timestamp, sensor_data double) TAGS (node_id bigint, sensor_id bigint);
\"
"

echo -e "\n==============================================="
echo "                脚本 1 执行完成！"
echo "==============================================="
echo "MySQL 版本：8.0"
echo "MySQL 端口：3306"
echo "MySQL 密码：${MYSQL_PWD}"
echo "MySQL 已创建库：${DB1}、${DB2}（自动导入SQL）"
echo "TDengine 端口：6030/6041/6042"
echo "TDengine 密码：${TD_PWD}"
echo "TDengine 数据库：klick（已创建表）"
echo -e "⚠️  请执行第二个脚本：./02-deploy-all-services.sh"
echo "==============================================="