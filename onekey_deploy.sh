#!/bin/bash
set -e
echo "==============================================="
echo "        一键部署脚本（Docker+MySQL+Nacos+Redis+TDengine+EMQ+微服务+Nginx）"
echo "==============================================="

# ========================== 固定配置（与你文档完全一致）==========================
MYSQL_PWD="Pst@1597503"
NACOS_HOST="192.168.3.253"
NACOS_USER="nacos"
NACOS_PWD="unicorn@8888"
NACOS_AUTH_KEY="klw"
NACOS_AUTH_VAL="Klw@1597503"
TD_PWD="Pst@1597503"
EMQX_PWD="Pst@1597503"
SERVICE_VERSION="1.0.9"

# ========================== 1 安装并配置 Docker ==========================
echo -e "\n[1/9] 安装 Docker & 配置镜像源"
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



# ========================== 2 部署 Nacos ==========================
echo -e "\n[3/9] 部署 Nacos 2.3.2"
mkdir -p /home/data/nacos_config
cat > /home/data/nacos_config/application.properties <<EOF
nacos.core.auth.enabled=true
nacos.core.auth.enable.userAgentAuthWhite=false
nacos.core.auth.plugin.nacos.token.secret.key=\${NACOS_AUTH_TOKEN}
nacos.core.auth.server.identity.key=\${NACOS_AUTH_IDENTITY_KEY}
nacos.core.auth.server.identity.value=\${NACOS_AUTH_IDENTITY_VALUE}
EOF

docker run -d -p 8848:8848 -p 9848:9848 \
--name nacos \
-e MODE=standalone \
-e SPRING_DATASOURCE_PLATFORM=mysql \
-e MYSQL_SERVICE_HOST=192.168.3.253 \
-e MYSQL_SERVICE_PORT=3306 \
-e MYSQL_SERVICE_DB_NAME=nacos_config \
-e MYSQL_SERVICE_USER=root \
-e MYSQL_SERVICE_PASSWORD=Pst@1597503 \
-e MYSQL_SERVICE_DB_PARAM='characterEncoding=utf8&connectTimeout=1000&socketTimeout=3000&autoReconnect=true&allowPublicKeyRetrieval=true' \
-e NACOS_AUTH_TOKEN=SecretKey01234567890123456789012345345678999987654901234567890123456789 \
-e NACOS_AUTH_IDENTITY_KEY=klw \
-e NACOS_AUTH_IDENTITY_VALUE=Klw@1597503 \
-e NACOS_AUTH_ENABLE=true \
-v /home/data/nacos_config:/home/nacos/init.d \
nacos/nacos-server:v2.3.2

sleep 10
echo "✅ Nacos 部署完成：http://${NASOS_HOST}:8848/nacos"

# ========================== 3 部署 Redis ==========================
echo -e "\n[4/9] 部署 Redis"

# 1. 拉取并启动 Redis 容器（无密码，端口6379，后台运行）
docker run -d --name redis -p 6379:6379 --restart=always redis:latest

# 2. 自动登录阿里云Docker镜像仓库（无需手动输入密码）
echo "===== 登录阿里云Docker镜像仓库 ====="
docker login --username=hi31976698@aliyun.com --password=Kelivcom518598 crpi-rwv7f9xcon20kufx.cn-chengdu.personal.cr.aliyuncs.com

# 3. 切换到 /home 目录
echo "===== 切换到 /home 目录 ====="
cd /home

echo -e "\n===== 执行完成！====="
echo "✅ Redis 已启动：端口 6379，无密码"
echo "✅ 阿里云镜像仓库登录成功"
echo "✅ 当前目录：/home"

# ========================== 4 部署 EMQ X ==========================
echo -e "\n[6/9] 部署 EMQ X"
# 停止并删除旧容器
docker rm -f emqx

# 启动 EMQX
docker run -d \
  --name emqx \
  --restart always \
  -p 1883:1883 \
  -p 8083:8083 \
  -p 8883:8883 \
  -p 18083:18083 \
  emqx:latest

# 等待启动
sleep 10

# 修改密码为 Pst@1597503
docker exec emqx emqx ctl admins passwd admin Pst@1597503

echo "============================================="
echo " EMQX 部署完成！"
echo " 后台地址：http://服务器IP:18083"
echo " 账号：admin"
echo " 密码：Pst@1597503"
echo "============================================="

# ========================== 5 部署 Nginx ==========================
echo -e "\n[8/9] 部署 Nginx"
mkdir -p /home/data/nginx/{conf.d,html,logs}
docker run --rm nginx cat /etc/nginx/nginx.conf > /home/data/nginx/nginx.conf

docker run -d \
  --name nginx \
  --restart=always \
  -p 80:80 \
  -v /home/data/nginx/html:/usr/share/nginx/html \
  -v /home/data/nginx/nginx.conf:/etc/nginx/nginx.conf \
  -v /home/data/nginx/conf.d:/etc/nginx/conf.d \
  -v /home/data/nginx/logs:/var/log/nginx \
  -v /file/:/usr/share/nginx/html/file \
  nginx

echo "✅ Nginx 部署完成"

# ==================== 6 一键部署所有微服务 ====================
echo -e "\n===== 开始部署 klick-gateway 1.0.9 ====="
sh start_service_klw.sh klick-gateway 1.0.9


echo -e "\n===== 开始部署 klick-system 1.0.9 ====="
sh start_service_klw.sh klick-system 1.0.9


echo -e "\n===== 开始部署 klick-pro 1.0.9 ====="
sh start_service_klw.sh klick-pro 1.0.9


# ========================== 结束 ==========================
echo -e "\n==============================================="
echo "                全部服务部署完成！"
echo "==============================================="
echo "MySQL          端口：3306   密码：${MYSQL_PWD}"
echo "Nacos          地址：http://${NASOS_HOST}:8848/nacos"
echo "Redis          端口：6379"
echo "TDengine       密码：${TD_PWD}"
echo "EMQ X          管理员密码：${EMQX_PWD}"
echo "Nginx          端口：80"
echo -e "\n⚠️  重要提醒："
echo "1. 手动创建数据库：klick、nacos_config（utf8mb4）"
echo "2. 导入 SQL：klick.sql、nacos_config.sql"
echo "3. 进入 Nacos 修改 gateway/system/pro 配置的数据库信息"
echo "==============================================="