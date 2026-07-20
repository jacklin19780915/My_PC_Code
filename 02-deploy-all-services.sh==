#!/bin/bash
set -euo pipefail

echo "==============================================="
echo "    脚本 2/2：部署 Nacos+Redis+TDengine+EMQ+Nginx+微服务"
echo "==============================================="

# ========================== 固定配置（与脚本1完全一致）==========================
MYSQL_PWD="Pst@1597503"
NACOS_HOST="192.168.3.253"
NACOS_USER="nacos"
NACOS_PWD="unicorn@8888"
NACOS_AUTH_KEY="klw"
NACOS_AUTH_VAL="Klw@1597503"
TD_PWD="Pst@1597503"
EMQX_PWD="Pst@1597503"
SERVICE_VERSION="1.0.9"
TIMEZONE="Asia/Shanghai"

# ========================== 端口检查函数 ==========================
check_port() {
  if ss -tuln | grep -q ":$1 "; then
    echo "❌ 端口 $1 已被占用，退出"
    exit 1
  fi
}

# ========================== 1 部署 Nacos ==========================
echo -e "\n[1/7] 部署 Nacos 2.3.2"
check_port 8848
check_port 9848
docker rm -f nacos 2>/dev/null

mkdir -p /home/data/nacos_config
cat > /home/data/nacos_config/application.properties <<'EOF'
nacos.core.auth.enabled=true
nacos.core.auth.enable.userAgentAuthWhite=false
nacos.core.auth.plugin.nacos.token.secret.key=${NACOS_AUTH_TOKEN}
nacos.core.auth.server.identity.key=${NACOS_AUTH_IDENTITY_KEY}
nacos.core.auth.server.identity.value=${NACOS_AUTH_IDENTITY_VALUE}
EOF

docker run -d \
--name nacos \
--restart=always \
-p 8848:8848 \
-p 9848:9848 \
-e MODE=standalone \
-e SPRING_DATASOURCE_PLATFORM=mysql \
-e MYSQL_SERVICE_HOST=${NACOS_HOST} \
-e MYSQL_SERVICE_PORT=3306 \
-e MYSQL_SERVICE_DB_NAME=nacos_config \
-e MYSQL_SERVICE_USER=root \
-e MYSQL_SERVICE_PASSWORD=${MYSQL_PWD} \
-e MYSQL_SERVICE_DB_PARAM='characterEncoding=utf8&connectTimeout=1000&socketTimeout=3000&autoReconnect=true&allowPublicKeyRetrieval=true' \
-e NACOS_AUTH_TOKEN=SecretKey01234567890123456789012345345678999987654901234567890123456789 \
-e NACOS_AUTH_IDENTITY_KEY=${NACOS_AUTH_KEY} \
-e NACOS_AUTH_IDENTITY_VALUE=${NACOS_AUTH_VAL} \
-e NACOS_AUTH_ENABLE=true \
-v /home/data/nacos_config:/home/nacos/init.d \
nacos/nacos-server:v2.3.2

sleep 20
echo "✅ Nacos 部署完成"

# ========================== 2 部署 Redis ==========================
echo -e "\n[2/7] 部署 Redis（带密码+持久化）"
check_port 6379
docker rm -f redis 2>/dev/null

docker run -d \
--name redis \
--restart=always \
-p 6379:6379 \
-v /home/data/redis/data:/data \
redis:latest \
redis-server \
--requirepass "${MYSQL_PWD}" \
--appendonly yes \
--protected-mode no

sleep 5
echo "✅ Redis 部署完成"

# ========================== 3 部署 TDengine ==========================
echo -e "\n[3/7] 部署 TDengine"
check_port 6030
check_port 6041
docker rm -f tdengine 2>/dev/null

docker run -d \
--name tdengine \
--restart=always \
-p 6030:6030 \
-p 6041:6041 \
-v /home/data/taos/data:/var/lib/taos \
-v /home/data/taos/log:/var/log/taos \
tdengine/tdengine:3.0

sleep 10
echo "✅ TDengine 部署完成"

# ========================== 4 部署 EMQ X ==========================
echo -e "\n[4/7] 部署 EMQ X"
check_port 1883
check_port 18083
docker rm -f emqx 2>/dev/null

docker run -d \
--name emqx \
--restart=always \
-p 1883:1883 \
-p 8083:8083 \
-p 8883:8883 \
-p 18083:18083 \
emqx:latest

sleep 15
docker exec emqx emqx ctl admins passwd admin ${EMQX_PWD}
echo "✅ EMQX 部署完成"

# ========================== 5 部署 Nginx ==========================
echo -e "\n[5/7] 部署 Nginx"
check_port 80
docker rm -f nginx 2>/dev/null

mkdir -p /home/data/nginx/{conf.d,html,logs}
chmod 755 /home/data/nginx/html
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

# ========================== 6 登录阿里云镜像仓库 ==========================
echo -e "\n[6/7] 登录阿里云镜像仓库"
docker login --username=hi31976698@aliyun.com --password=Kelivcom518598 crpi-rwv7f9xcon20kufx.cn-chengdu.personal.cr.aliyuncs.com
echo "✅ 阿里云镜像仓库登录成功"

# ========================== 7 部署微服务 ==========================
echo -e "\n[7/7] 部署微服务"
cd /home

if [ ! -f "start_service_klw.sh" ]; then
  echo "⚠️  未找到微服务启动脚本，跳过"
else
  sh start_service_klw.sh klick-gateway ${SERVICE_VERSION}
  sh start_service_klw.sh klick-system ${SERVICE_VERSION}
  sh start_service_klw.sh klick-pro ${SERVICE_VERSION}
  echo "✅ 微服务部署完成"
fi

# ========================== 最终总结 ==========================
echo -e "\n==============================================="
echo "                全部部署完成！"
echo "==============================================="
echo "MySQL          端口：3306   密码：${MYSQL_PWD}"
echo "Nacos          地址：http://${NACOS_HOST}:8848/nacos"
echo "Redis          端口：6379  密码：${MYSQL_PWD}"
echo "TDengine       端口：6030"
echo "EMQ X          端口：18083 密码：${EMQX_PWD}"
echo "Nginx          端口：80"
echo -e "\n⚠️  必须手动操作："
echo "1. 创建数据库：nacos_config、klick（utf8mb4）"
echo "2. 导入 SQL 文件"
echo "3. 在 Nacos 中更新服务配置"
echo "==============================================="