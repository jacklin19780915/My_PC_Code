#!/bin/bash
set -euo pipefail

echo "==============================================="
echo "     脚本 1/2：安装 Docker + MySQL 8.0 + TDengine"
echo "         已优化：健壮性、安全性、可靠性"
echo "==============================================="

# ========================== 固定配置（统一管理） ==========================
MYSQL_PWD="Pst@1597503"
TD_PWD="Pst@1597503"
TIMEZONE="Asia/Shanghai"

MYSQL_CONTAINER_NAME="mysql8"
TD_CONTAINER_NAME="tdengine"

MYSQL_PORT=3306
TD_PORT_LIST=(6030 6041 6042)

MYSQL_DIR="/usr/local/mysql8"
TD_DATA_DIR="/pst/soft/taos/data"
TD_LOG_DIR="/pst/soft/taos/log"

DB1="klick"
DB2="nacos_config"

# ========================== 通用工具函数 ==========================
info() { echo -e "\033[32m[INFO] $1\033[0m"; }
error() { echo -e "\033[31m[ERROR] $1\033[0m" && exit 1; }

# 端口检查（支持多端口）
check_port() {
  for port in "$@"; do
    if ss -tuln | grep -q ":${port} "; then
      error "端口 ${port} 已被占用，请释放后重试"
    fi
  done
}

# 等待容器健康（替代固定 sleep）
wait_container() {
  local container=$1
  local max_sec=$2
  local count=0

  info "等待容器 ${container} 启动中..."
  while [ $count -lt $max_sec ]; do
    if docker top "${container}" &>/dev/null; then
      info "容器 ${container} 启动成功"
      return 0
    fi
    sleep 2
    count=$((count + 2))
  done

  error "容器 ${container} 启动超时，请检查日志"
}

# ========================== 1 安装 Docker ==========================
info "[1/3] 安装 Docker & 配置镜像源"
yum install -y yum-utils device-mapper-persistent-data lvm2
yum-config-manager --add-repo http://mirrors.aliyun.com/docker-ce/linux/centos/docker-ce.repo
yum install -y docker-ce docker-ce-cli containerd.io

mkdir -p /etc/docker
cat > /etc/docker/daemon.json <<EOF
{
  "registry-mirrors": [
    "https://docker.m.daocloud.io",
    "https://hub.rat.dev",
    "https://dockerproxy.cn"
  ],
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "100m",
    "max-file": "3"
  }
}
EOF

systemctl daemon-reload
systemctl enable --now docker
docker info >/dev/null || error "Docker 启动失败"
info "Docker 安装并启动完成"

# ========================== 2 部署 MySQL 8.0 ==========================
info "[2/3] 部署 MySQL 8.0"
check_port ${MYSQL_PORT}

# 创建目录
mkdir -p ${MYSQL_DIR}/{data,conf,logs}

# 清理旧容器
docker rm -f ${MYSQL_CONTAINER_NAME} &>/dev/null

# 拉取镜像（避免直接启动失败）
docker pull mysql:8.0

# 启动容器
docker run -d \
  --name ${MYSQL_CONTAINER_NAME} \
  --restart=always \
  --privileged=true \  # 新增这一行，解决权限问题
  -p ${MYSQL_PORT}:3306 \
  -e MYSQL_ROOT_PASSWORD=${MYSQL_PWD} \
  -e MYSQL_CHARACTER_SET_SERVER=utf8mb4 \
  -e MYSQL_COLLATION_SERVER=utf8mb4_general_ci \
  -v ${MYSQL_DIR}/data:/var/lib/mysql \
  -v ${MYSQL_DIR}/conf:/etc/mysql/conf.d \
  -v ${MYSQL_DIR}/logs:/var/log/mysql \
  -e TZ=${TIMEZONE} \
  mysql:8.0

# 智能等待（最多60秒）
wait_container ${MYSQL_CONTAINER_NAME} 60

# 授权远程访问（MySQL8 标准安全写法）
info "开启 MySQL 远程访问权限"
# 授权远程的命令修改后
docker exec $CONTAINER_NAME mysql -uroot -p$MYSQL_ROOT_PASSWORD -h 127.0.0.1 -e "
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%';
FLUSH PRIVILEGES;
"

# 创建数据库的命令修改后
docker exec $CONTAINER_NAME mysql -uroot -p$MYSQL_ROOT_PASSWORD -h 127.0.0.1 -e "
CREATE DATABASE ISCC CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
CREATE DATABASE ISCO CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
CREATE DATABASE ISCS CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
CREATE DATABASE ISCW CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;
"

# 导入SQL
info "导入 SQL 文件"
[ -f "./klick.sql" ] && docker exec -i ${MYSQL_CONTAINER_NAME} mysql -uroot -p"${MYSQL_PWD}" ${DB1} < klick.sql &>/dev/null
[ -f "./nacos_config.sql" ] && docker exec -i ${MYSQL_CONTAINER_NAME} mysql -uroot -p"${MYSQL_PWD}" ${DB2} < nacos_config.sql &>/dev/null

info "MySQL 8.0 部署完成"

# ========================== 3 部署 TDengine ==========================
info "[3/3] 部署 TDengine"
check_port ${TD_PORT_LIST[@]}

mkdir -p ${TD_DATA_DIR} ${TD_LOG_DIR}
chmod 777 ${TD_DATA_DIR} ${TD_LOG_DIR}

docker rm -f ${TD_CONTAINER_NAME} &>/dev/null
docker pull tdengine/tdengine

docker run -d \
  --name ${TD_CONTAINER_NAME} \
  --restart=always \
  -v ${TD_DATA_DIR}:/var/lib/taos \
  -v ${TD_LOG_DIR}:/var/log/taos \
  -p 6030:6030 \
  -p 6041:6041 \
  -p 6042:6042 \
  -e TAOS_TIMEZONE=${TIMEZONE} \
  tdengine/tdengine

wait_container ${TD_CONTAINER_NAME} 40

# 修改密码 + 初始化库表
info "TDengine 初始化库表、修改密码"
docker exec -i ${TD_CONTAINER_NAME} /bin/bash << 'EOF'
taos -h localhost << SQL
ALTER USER root PASS 'Pst@1597503';
CREATE DATABASE IF NOT EXISTS klick PRECISION 'ms' KEEP 365 DURATION 10 BUFFER 16;
use klick;
CREATE TABLE IF NOT EXISTS test(ts timestamp, sensor_data float);
CREATE STABLE IF NOT EXISTS iot_node_history (ts timestamp, sensor_data varchar(1024)) TAGS (node_id bigint);
CREATE STABLE IF NOT EXISTS iot_sensor_history (ts timestamp, sensor_data double) TAGS (node_id bigint, sensor_id bigint);
SQL
EOF

info "TDengine 部署完成"

# ========================== 结束 ==========================
echo -e "\n==============================================="
echo "                脚本 1 执行完成！"
echo "==============================================="
echo "MySQL 版本：8.0"
echo "MySQL 端口：${MYSQL_PORT}"
echo "MySQL 密码：${MYSQL_PWD}"
echo "MySQL 数据库：${DB1}、${DB2}"
echo ""
echo "TDengine 端口：6030/6041/6042"
echo "TDengine 密码：${TD_PWD}"
echo "==============================================="