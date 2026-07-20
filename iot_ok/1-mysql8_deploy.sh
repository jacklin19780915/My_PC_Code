#!/bin/bash
# ========================== 固定配置（与你文档完全一致）==========================
MYSQL_PWD="Pst@1597503"
TD_PWD="Pst@1597503"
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
docker exec mysql8.0 mysql -uroot -pPst@1597503 -e "CREATE DATABASE IF NOT EXISTS klick CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;"
docker exec mysql8.0 mysql -uroot -pPst@1597503 -e "CREATE DATABASE IF NOT EXISTS nacos_config CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;"

echo "✅ MySQL 部署成功！远程权限已开启"
echo "✅ MySQL 部署成功！远程权限已开启"
echo "✅ MySQL 部署成功！远程权限已开启"
echo "✅ MySQL 部署成功！远程权限已开启即将开始安装tdengine"

# ========================== 导入SQL ==========================
#echo -e "\n[导入SQL数据] 从 /home 目录导入"
#
#if [ -f "/home/klick.sql" ]; then
#  docker exec -i mysql8.0 mysql -uroot -pPst@1597503 klick < /home/klick.sql
#echo "✅ klick.sql 导入完成"
#fi
#
#if [ -f "/home/nacos_config.sql" ]; then
#  docker exec -i mysql8.0 mysql -uroot -pPst@1597503 nacos_config < /home/nacos_config.sql
#echo "✅ nacos_config.sql 导入完成"
#fi
#