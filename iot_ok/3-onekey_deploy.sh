#!/bin/bash
set -euo pipefail
IFS=$'\n\t'

# ========================== 全局配置（统一管理，修改这里即可）==========================
# 服务器基础配置
SERVER_IP="192.168.3.253"
BASE_DIR="/home/data"

# Nacos 配置
NACOS_VERSION="v2.3.2"
NACOS_DIR="${BASE_DIR}/nacos_config"
NACOS_CONTAINER="nacos"
NACOS_PORT_HTTP=8848
NACOS_PORT_GRPC=9848

# MySQL 配置（Nacos 依赖）
MYSQL_HOST="192.168.3.253"
MYSQL_PORT="3306"
MYSQL_DB="nacos_config"
MYSQL_USER="root"
MYSQL_PWD="Pst@1597503"

# Nacos 安全认证
NACOS_AUTH_TOKEN="SecretKey01234567890123456789012345345678999987654901234567890123456789"
NACOS_IDENTITY_KEY="klw"
NACOS_IDENTITY_VALUE="Klw@1597503"
NACOS_WEB_PWD="unicorn@8888"

# Redis 配置
REDIS_CONTAINER="redis"
REDIS_PORT=6379
REDIS_PASSWORD=""

# EMQX 配置
EMQX_CONTAINER="emqx"
EMQX_DASHBOARD_USER="admin"
EMQX_DASHBOARD_PWD="Pst@1597503"
EMQX_DIR="${BASE_DIR}/emqx"
EMQX_DATA_DIR="${EMQX_DIR}/data"
EMQX_LOG_DIR="${EMQX_DIR}/log"

# Nginx 配置
NGINX_CONTAINER="nginx"

# 阿里云镜像仓库
ALI_DOCKER_REGISTRY="crpi-rwv7f9xcon20kufx.cn-chengdu.personal.cr.aliyuncs.com"
ALI_DOCKER_USER="hi31976698@aliyun.com"
ALI_DOCKER_PWD="Kelivcom518598"

# 微服务配置
MS_SERVICE_DIR="/home"
MS_START_SCRIPT="start_service_klw.sh"
MS_VERSION="1.0.9"
MS_SERVICE_LIST=("klick-gateway" "klick-system" "klick-pro")

# ========================== 工具函数 ==========================
info() {
    echo -e "\033[32m[INFO] $*\033[0m"
}

warn() {
    echo -e "\033[33m[WARN] $*\033[0m"
}

error() {
    echo -e "\033[31m[ERROR] $*\033[0m"
    exit 1
}

check_command() {
    if ! command -v "$1" &> /dev/null; then
        error "命令 $1 未安装，请先安装后再运行"
    fi
}

stop_container() {
    if docker ps -a --format "{{.Names}}" | grep -q "^$1$"; then
        info "停止并删除旧容器：$1"
        docker rm -f "$1" >/dev/null 2>&1
    fi
}

# ========================== 前置检查 ==========================
info "==================== 开始前置检查 ===================="
check_command docker
check_command mkdir
check_command chmod
mkdir -p "${BASE_DIR}"
info "前置检查完成"

# ========================== 1 部署 Nacos ==========================
echo -e "\n[1/7] 部署 Nacos ${NACOS_VERSION}"
info "创建 Nacos 挂载目录"
mkdir -p /home/data/nacos_config 
chmod 755 /home/data/nacos_config
cd /home/data/nacos_config 


info "生成 Nacos 安全配置文件"
cat > "/home/data/nacos_config/application.properties" << EOF
# Nacos 安全认证配置
nacos.core.auth.enabled=true
nacos.core.auth.enable.userAgentAuthWhite=false
nacos.core.auth.plugin.nacos.token.secret.key=${NACOS_AUTH_TOKEN}
nacos.core.auth.server.identity.key=${NACOS_IDENTITY_KEY}
nacos.core.auth.server.identity.value=${NACOS_IDENTITY_VALUE}
EOF


info "启动 Nacos 容器（修复MySQL连接）"
docker run -d -p 8848:8848 -p 9848:9848 \
--name nacos \
-e MODE=standalone \
-e SPRING_DATASOURCE_PLATFORM=mysql \
-e MYSQL_SERVICE_HOST=${SERVER_IP} \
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
info "等待 Nacos 启动 15s..."
sleep 15
info "✅ Nacos 部署完成"

# ========================== 2 部署 Redis ==========================
echo -e "\n[2/7] 部署 Redis（带密码+持久化）"
stop_container "${REDIS_CONTAINER}"

docker run -d \
--name "${REDIS_CONTAINER}" \
--restart=always \
-p "${REDIS_PORT}":6379 \
redis:latest redis-server \
--appendonly yes
info "等待 Redis 启动 3s..."
sleep 3
info "✅ Redis 部署完成"

# ========================== 3 登录阿里云镜像仓库 ==========================
echo -e "\n[3/7] 登录阿里云镜像仓库"
docker login --username="${ALI_DOCKER_USER}" --password="${ALI_DOCKER_PWD}" "${ALI_DOCKER_REGISTRY}"
info "✅ 阿里云镜像仓库登录成功"

# ========================== 4 部署 EMQ X（已完善：挂载目录+持久化+密码）==========================
echo -e "\n[4/7] 部署 EMQ X（数据持久化）"
stop_container "${EMQX_CONTAINER}"

# 创建宿主机挂载目录
mkdir -p ${EMQX_DATA_DIR} ${EMQX_LOG_DIR}
chmod -R 777 ${EMQX_DIR}

info "启动 EMQX 容器（已挂载目录，重启不丢数据）"
docker run -d \
--name "${EMQX_CONTAINER}" \
--restart=always \
-p 1883:1883 \
-p 8083:8083 \
-p 8883:8883 \
-p 18083:18083 \
-e EMQX_DASHBOARD__DEFAULT_USERNAME=${EMQX_DASHBOARD_USER} \
-e EMQX_DASHBOARD__DEFAULT_PASSWORD=${EMQX_DASHBOARD_PWD} \
-e EMQX_ALLOW_ANONYMOUS=false \
-v ${EMQX_DATA_DIR}:/opt/emqx/data \
-v ${EMQX_LOG_DIR}:/opt/emqx/log \
emqx:5

info "等待 EMQ X 启动 15s..."

sleep 20

# ✅ 自动重置密码
docker exec emqx emqx_ctl admins passwd admin Pst@1597503
info "✅ EMQX 部署完成（数据已持久化，密码生效）"

# ========================== 5 部署 Nginx ==========================
echo -e "\n[5/7] 部署 Nginx"
stop_container "${NGINX_CONTAINER}"

NGINX_DIR="${BASE_DIR}/nginx"
mkdir -p "${NGINX_DIR}"/{conf.d,html,logs}
chmod 755 "${NGINX_DIR}"/html

docker run --rm nginx cat /etc/nginx/nginx.conf > "${NGINX_DIR}"/nginx.conf

docker run -d \
--name "${NGINX_CONTAINER}" \
--restart=always \
-p 80:80 \
-v "${NGINX_DIR}/html":/usr/share/nginx/html \
-v "${NGINX_DIR}/nginx.conf":/etc/nginx/nginx.conf \
-v "${NGINX_DIR}/conf.d":/etc/nginx/conf.d \
-v "${NGINX_DIR}/logs":/var/log/nginx \
-v /file/:/usr/share/nginx/html/file \
nginx:latest

info "✅ Nginx 部署完成"

# ========================== 6 部署微服务 ==========================
echo -e "\n[6/7] 部署微服务"
cd "${MS_SERVICE_DIR}" || error "进入微服务目录失败"

if [ ! -f "${MS_START_SCRIPT}" ]; then
    warn "未找到微服务启动脚本 ${MS_START_SCRIPT}，跳过微服务部署"
else
    chmod +x "${MS_START_SCRIPT}"
    for service in "${MS_SERVICE_LIST[@]}"; do
        info "启动微服务：${service} ${MS_VERSION}"
        sh "${MS_START_SCRIPT}" "${service}" "${MS_VERSION}"
    done
    info "✅ 微服务部署完成"
fi

# ========================== 7 最终服务清单 ==========================
echo -e "\n\033[36m==================== 部署完成！服务清单 ====================\033[0m"
echo "服务器IP        : ${SERVER_IP}"
echo "Nacos 控制台    : http://${SERVER_IP}:${NACOS_PORT_HTTP}/nacos"
echo "Nacos 账号密码  : 默认账号 / ${NACOS_WEB_PWD}"
echo "Redis 地址      : ${SERVER_IP}:${REDIS_PORT} 密码：${REDIS_PASSWORD}"
echo "EMQX 控制台     : http://${SERVER_IP}:18083"
echo "EMQX 账号密码   : ${EMQX_DASHBOARD_USER} / ${EMQX_DASHBOARD_PWD}"
echo "EMQX 数据目录   : ${EMQX_DIR}"
echo "Nginx 地址      : http://${SERVER_IP}"
echo -e "\033[36m===========================================================\033[0m"
info "所有服务部署完毕！"