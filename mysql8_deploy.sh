#!/bin/bash
# ========================== 固定配置 ==========================
MYSQL_PWD="Pst@1597503"
TD_PWD="Pst@1597503"
TIMEZONE="Asia/Shanghai"
MYSQL_CONTAINER_NAME="mysql8.0"
MYSQL_PORT=3306
MAX_WAIT_SECONDS=60  # 最大等待60秒，超时自动失败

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
echo -e "✅ Docker 安装完成\n"

# ========================== 2 安装 MySQL8.0 ==========================
echo "[2/2] 部署 MySQL8.0 容器"
docker rm -f ${MYSQL_CONTAINER_NAME} >/dev/null 2>&1
mkdir -p /usr/local/mysql8/data /usr/local/mysql8/conf /usr/local/mysql8/logs

docker run -d \
  --name ${MYSQL_CONTAINER_NAME} \
  --restart=always \
  -p ${MYSQL_PORT}:3306 \
  -e MYSQL_ROOT_PASSWORD=${MYSQL_PWD} \
  -e MYSQL_CHARACTER_SET_SERVER=utf8mb4 \
  -e MYSQL_COLLATION_SERVER=utf8mb4_general_ci \
  -v /usr/local/mysql8/data:/var/lib/mysql \
  -v /usr/local/mysql8/conf:/etc/mysql/conf.d \
  -v /usr/local/mysql8/logs:/var/log/mysql \
  mysql:8.0

# ========================== 【核心优化】等待 MySQL 真正启动成功 ==========================
echo "正在等待 MySQL 服务完全启动（最长等待 ${MAX_WAIT_SECONDS} 秒）..."
SECONDS_WAITED=0

# 循环检测 MySQL 是否可连接
until docker exec ${MYSQL_CONTAINER_NAME} mysql -uroot -p${MYSQL_PWD} -e "SELECT 1" >/dev/null 2>&1; do
    SECONDS_WAITED=$((SECONDS_WAITED + 1))

    # 超时判断
    if [ ${SECONDS_WAITED} -ge ${MAX_WAIT_SECONDS} ]; then
        echo "❌ MySQL 启动超时，请检查容器日志！"
        exit 1
    fi

    echo -n "."  # 进度打点
    sleep 1
done

echo -e "\n✅ MySQL 启动成功！耗时 ${SECONDS_WAITED} 秒"

# ========================== 开启远程权限 ==========================
echo "配置 MySQL 远程访问权限..."
docker exec ${MYSQL_CONTAINER_NAME} mysql -uroot -p${MYSQL_PWD} -e "
use mysql;
ALTER USER 'root'@'%' IDENTIFIED WITH mysql_native_password BY '${MYSQL_PWD}';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%';
flush privileges;
"

# ========================== 创建数据库 ==========================
echo -e "\n创建数据库：klick、nacos_config"
docker exec ${MYSQL_CONTAINER_NAME} mysql -uroot -p${MYSQL_PWD} -e "CREATE DATABASE IF NOT EXISTS klick CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;"
docker exec ${MYSQL_CONTAINER_NAME} mysql -uroot -p${MYSQL_PWD} -e "CREATE DATABASE IF NOT EXISTS nacos_config CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;"

echo -e "\n🎉 全部完成！MySQL 8.0 部署成功，远程权限已开启，数据库已创建"