#!/bin/bash
set -euo pipefail
IFS=$'\n\t'

# ========================== 全局配置（统一管理，修改这里即可）==========================
# 服务器基础配置
SERVER_IP="192.168.3.40"
BASE_DIR="/home/data"


# Redis 配置
REDIS_CONTAINER="redis"
REDIS_PORT=6379
REDIS_PASSWORD=""

# Rabbitmq 配置
# ==================== 配置项（可修改） ====================
RABBIT_NAME="rabbitmq"
RABBIT_IMAGE="rabbitmq:3.8.7-management"
HOST_PORT_AMQP="5672"
HOST_PORT_WEB="15672"
DATA_DIR="/home/data/rabbitmq"
RABBIT_USER="klw"
RABBIT_PASS="Klw@1597503"
RABBIT_VHOST="/"

# Nginx 配置
NGINX_CONTAINER="nginx"

# 阿里云镜像仓库
ALI_DOCKER_REGISTRY="crpi-rwv7f9xcon20kufx.cn-chengdu.personal.cr.aliyuncs.com"
ALI_DOCKER_USER="hi31976698@aliyun.com"
ALI_DOCKER_PWD="Kelivcom518598"

# 微服务配置
MS_SERVICE_DIR="/home"
MS_START_SCRIPT="start_service.sh"
MS_SERVICE_LIST=("eureka-server" "config-server" "gateway-server" "microservice-workflow" "microservice-system" "microservice-oauth" "microservice-course" "microservice-organization")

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

# ========================== 1前置检查 ==========================
info "==================== 开始前置检查 ===================="
check_command docker
check_command mkdir
check_command chmod
mkdir -p "${BASE_DIR}"
info "前置检查完成"



# ========================== 2 登录阿里云镜像仓库 ==========================
echo -e "\n[3/7] 登录阿里云镜像仓库"
docker login --username="${ALI_DOCKER_USER}" --password="${ALI_DOCKER_PWD}" "${ALI_DOCKER_REGISTRY}"
#docker login --username=hi31976698@aliyun.com --password=Kelivcom518598 crpi-rwv7f9xcon20kufx.cn-chengdu.personal.cr.aliyuncs.com
info "✅ 阿里云镜像仓库登录成功"

# ========================== 3 部署 Redis ==========================
echo -e "\n[2/7] 部署 Redis（带密码+持久化）"
stop_container "${REDIS_CONTAINER}"

# 创建Redis数据目录
REDIS_DIR="${BASE_DIR}/redis"
mkdir -p "${REDIS_DIR}/data"
chmod 777 -R "${REDIS_DIR}"


# 启动Redis（带密码+持久化+权限）
docker run -d \
--name "${REDIS_CONTAINER}" \
--restart=always \
--privileged=true \
-p "${REDIS_PORT}":6379 \
-v "${REDIS_DIR}/data":/data \
-e REDIS_PASSWORD="${REDIS_PASSWORD}" \
redis:latest redis-server \
--appendonly yes \


# 健康检查
info "等待 Redis 启动..."
until docker exec "${REDIS_CONTAINER}" redis-cli -a "${REDIS_PASSWORD}" ping | grep -q "PONG"; do
    sleep 1
done
info "✅ Redis 部署完成"

# ========================== 4 部署 Nginx ==========================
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

# ========================== 5 部署微服务 ==========================
# ========================== 5 部署 RabbitMQ（修复后） ==========================
echo -e "\n[5/7] 部署 RabbitMQ 3.8.7"
stop_container "${RABBIT_NAME}"

# 复用BASE_DIR，统一目录管理
RABBIT_DIR="${BASE_DIR}/rabbitmq"
mkdir -p "${RABBIT_DIR}"
chmod 777 -R "${RABBIT_DIR}"

# 启动RabbitMQ（加特权模式+健康检查）
docker run -d \
  --restart=always \
  --name $RABBIT_NAME \
  --privileged=true \
  --hostname myRabbit \
  -p $HOST_PORT_AMQP:5672 \
  -p $HOST_PORT_WEB:15672 \
  -v $RABBIT_DIR:/var/lib/rabbitmq \
  -e RABBITMQ_DEFAULT_VHOST=$RABBIT_VHOST \
  -e RABBITMQ_DEFAULT_USER=$RABBIT_USER \
  -e RABBITMQ_DEFAULT_PASS=$RABBIT_PASS \
  $RABBIT_IMAGE

# 健康检查（替代固定sleep）
info "等待 RabbitMQ 启动..."
until docker exec $RABBIT_NAME rabbitmq-diagnostics ping | grep -q "pong"; do
    sleep 2
done

echo -e "\n\033[36m==================== 部署完成 ✅ ====================\033[0m"
echo "管理后台：http://服务器IP:15672"
echo "用户名：$RABBIT_USER    密码：$RABBIT_PASS"
echo "已创建队列：NOTE_QUEUE, delayed.queue, WORKFLOW_QUEUE, WORKFLOW_TASK_QUEUE"
echo "已创建交换机：WORKFLOW_EXCHANGE"
echo "====================================================="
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
echo "Redis 地址      : ${SERVER_IP}:${REDIS_PORT} 密码：${REDIS_PASSWORD}"
echo "Nginx 地址      : http://${SERVER_IP}"
echo -e "\033[36m===========================================================\033[0m"
info "所有服务部署完毕！"