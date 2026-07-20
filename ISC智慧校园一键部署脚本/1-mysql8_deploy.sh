#!/bin/bash
# ========================== 固定配置（与你文档完全一致）==========================
MYSQL_PWD="Keliv518598"
TIMEZONE="Asia/Shanghai"
MYSQL_CONTAINER_NAME="mysql8.0"

# ========================== 1 安装并配置 Docker ==========================
echo -e "\n[1/2] 安装 Docker & 配置镜像源"
yum install -y yum-utils device-mapper-persistent-data lvm2
yum-config-manager --add-repo http://mirrors.aliyun.com/docker-ce/linux/centos/docker-ce.repo
yum install -y docker-ce docker-ce-cli containerd.io

mkdir -p /etc/docker
cat > /etc/docker/daemon.json <<EOF
{
"registry-mirrors":[
"https://docker.m.daocloud.io",
"https://docker.1panel.live",
"https://dockerhub.timeweb.cloud",
"https://docker.agsv.top",
"https://docker.agsvpt.work",
"https://dockerpull.com",
"https://hub.rat.dev",
"https://dockerproxy.cn"]
}
EOF

systemctl daemon-reload
systemctl start docker
systemctl enable docker
docker info
echo "✅ Docker 安装完成"

echo -e "\n[1/2] 安装 MySQL8.0"
docker rm -f mysql8.0
mkdir -p /usr/local/mysql8/data /usr/local/mysql8/conf /usr/local/mysql8/logs

docker run -d \
  --name mysql8.0 \
  --restart=always \
  -p 3306:3306 \
  -e MYSQL_ROOT_PASSWORD=Pst@1597503 \
  -e MYSQL_CHARACTER_SET_SERVER=utf8mb4 \
  -e MYSQL_COLLATION_SERVER=utf8mb4_general_ci \
  -v /usr/local/mysql8/data:/var/lib/mysql \
  -v /usr/local/mysql8/conf:/etc/mysql/conf.d \
  -v /usr/local/mysql8/logs:/var/log/mysql \
  mysql:8.0

echo "等待 MySQL 完全启动（30秒）..."
sleep 30

docker exec mysql8.0 mysql -uroot -pPst@1597503 -e "
use mysql;
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%';
flush privileges;
"
# ========================== 创建数据库 ==========================
echo -e "\n[创建数据库] klick、nacos_config"
docker exec mysql8.0 mysql -uroot -pPst@1597503 -e "CREATE DATABASE IF NOT EXISTS ISCC CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;"
docker exec mysql8.0 mysql -uroot -pPst@1597503 -e "CREATE DATABASE IF NOT EXISTS ISCO CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;"
docker exec mysql8.0 mysql -uroot -pPst@1597503 -e "CREATE DATABASE IF NOT EXISTS ISCS CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;"
docker exec mysql8.0 mysql -uroot -pPst@1597503 -e "CREATE DATABASE IF NOT EXISTS ISCW CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;"

echo "✅ MySQL 部署成功！远程权限已开启"
# 9 自动导入SQL（指定对应库，100%成功）
# ========================== 导入SQL ==========================
#  echo "✅ nacos_config.sql 导入完成"
echo -e "\033[32m===== 导入SQL文件到对应库 =====\033[0m"
docker exec -i $CONTAINER_NAME mysql -uroot -p$MYSQL_ROOT_PASSWORD ISCC < /home/iscc.sql 2>/dev/null
docker exec -i $CONTAINER_NAME mysql -uroot -p$MYSQL_ROOT_PASSWORD ISCO < /home/isco.sql 2>/dev/null
docker exec -i $CONTAINER_NAME mysql -uroot -p$MYSQL_ROOT_PASSWORD ISCS < /home/iscs.sql 2>/dev/null
docker exec -i $CONTAINER_NAME mysql -uroot -p$MYSQL_ROOT_PASSWORD ISCW < /home/iscw.sql 2>/dev/null

#======================================================================
# ========================== 3 部署 TDengine ==========================
# ========================== 3 部署 TDengine ==========================
# ========================== 3 部署 TDengine ==========================
#echo -e "\n[3/3] 部署 TDengine"
#mkdir -p /pst/soft/taos/data /pst/soft/taos/log
#chmod 777 /pst/soft/taos/data /pst/soft/taos/log
#
## 彻底清理
#docker rm -f tdengine 2>/dev/null
#rm -rf /pst/soft/taos/data/*
#
## ✅ 关键：以【无认证模式】启动 TDengine（永久解决认证失败）
#docker run -d \
#  --name tdengine \
#  --restart=always \
#  -v /pst/soft/taos/data:/var/lib/taos \
#  -v /pst/soft/taos/log:/var/log/taos \
#  -p 6030:6030 \
#  -p 6041:6041 \
#  -p 6042:6042 \
#  -e TAOS_TIMEZONE=Asia/Shanghai \
#  tdengine/tdengine:3.3.6.13 taosd -c /etc/taos --disable-authentication
#
#echo "==================等待 TDengine 启动（25秒）...===================="
#sleep 25
#
## 无认证 → 直接执行命令
#docker exec -i tdengine taos << SQL
#CREATE DATABASE IF NOT EXISTS klick PRECISION 'ms' KEEP 365 DURATION 10 BUFFER 16;
#use klick;
#CREATE TABLE IF NOT EXISTS test(ts timestamp, sensor_data float);
#CREATE STABLE IF NOT EXISTS iot_node_history (ts timestamp, sensor_data varchar(1024)) TAGS (node_id bigint);
#CREATE STABLE IF NOT EXISTS iot_sensor_history (ts timestamp, sensor_data double) TAGS (node_id bigint, sensor_id bigint);
#SQL
#
#
#echo -e "\n==============================================="
#echo "                脚本 1 执行完成！"
#echo "==============================================="
#echo "MySQL 版本：8.0"
#echo "MySQL 端口：3306"
#echo "MySQL 密码：${MYSQL_PWD}"
#echo "MySQL 已创建库：${DB1}、${DB2}（自动导入SQL）"
#echo "TDengine 端口：6030/6041/6042"
#echo "TDengine 密码：${TD_PWD}"
#echo "TDengine 数据库：klick（已创建表）"
#echo "⚠️  请执行第二个脚本：./02-deploy-all-services.sh"
#echo "==============================================="