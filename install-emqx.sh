#!/bin/bash
set -euo
 pipefail

# ==================== 固定配置（可自行修改） ====================
EMQX_CONTAINER_NAME="emqx"          # 容器名
EMQX_VERSION="latest"              # EMQX 版本
EMQX_PWD="Pst@1597503"             # 后台密码
TIMEZONE="Asia/Shanghai"           # 时区

# 宿主机挂载目录（所有数据都在这里，重启不丢）
EMQX_DIR="/usr/local/emqx"
DATA_DIR="${EMQX_DIR}/data"
ETC_DIR="${EMQX_DIR}/etc"
LOG_DIR="${EMQX_DIR}/log"

# 端口
EMQX_PORT_LIST=(1883 8083 8084 8883 18083)
# =================================================================

# 日志输出函数
info() { echo -e "\033[32m[INFO] $1\033[0m"; }
error() { echo -e "\033[31m[ERROR] $1\033[0m" && exit 1; }

# 端口占用检查
check_port() {
  for port in "$@"; do
    if ss -tuln | grep -q ":${port} "; then
      error 
"端口 ${port} 已被占用，请释放后重试"
    fi
  done
}

# 等待容器启动
wait_container() {
  local container=$1
  local max_sec=30
  local count=0

  info 
"等待 EMQX 容器启动中..."
  while [ $count -lt $max_sec ]; do
    if docker top "${container}" &>/dev/null; then
      info 
"EMQX 启动成功"
      break
    fi
    sleep 2
    count=$((count + 2))
  done
}

# ==================== 开始安装 ====================
info 
"==============================================="
info 
"           EMQX Docker 一键安装脚本"
info 
"           挂载目录：${EMQX_DIR}"
info 
"           后台密码：${EMQX_PWD}"
info 
"==============================================="

# 检查端口
check_port 
${EMQX_PORT_LIST[@]}

# 创建挂载目录
info 
"创建宿主机挂载目录"
mkdir -p ${DATA_DIR} ${ETC_DIR} ${LOG_DIR}
chmod -R 777 ${EMQX_DIR}

# 停止旧容器
docker rm -f ${EMQX_CONTAINER_NAME} &>
/dev/null

# 拉取镜像
info 
"拉取 EMQX 镜像：${EMQX_VERSION}"
docker pull emqx:${EMQX_VERSION}

# 启动 EMQX（完整挂载 + 端口 + 自启）
info 
"启动 EMQX 容器"
docker run -d \
  --name ${EMQX_CONTAINER_NAME} \
  --restart=always \
  --privileged=true \
  -e TZ=${TIMEZONE} \
  -p 1883:1883 \
  -p 8083:8083 \
  -p 8084:8084 \
  -p 8883:8883 \
  -p 18083:18083 \
  -v ${ETC_DIR}:/opt/emqx/etc \
  -v ${DATA_DIR}:/opt/emqx/data \
  -v ${LOG_DIR}:/opt/emqx/log \
  emqx:
${EMQX_VERSION}

# 等待启动
wait_container 
${EMQX_CONTAINER_NAME}

# 修改后台密码（核心）
info 
"修改 EMQX 后台密码：${EMQX_PWD}"
docker exec ${EMQX_CONTAINER_NAME} emqx ctl admins passwd admin ${EMQX_PWD}

# ==================== 安装完成 ====================
echo -e "\n\033[32m===============================================\033[0m"
echo -e "\033[32m              EMQX 安装完成！\033[0m"
echo -e "\033[32m===============================================\033[0m"
echo "管理后台：http://宿主机IP:18083"
echo "用户名：admin"
echo "密码：${EMQX_PWD}"
echo ""
echo "宿主机挂载目录（所有文件永久保存）："
echo "  配置：${ETC_DIR}"
echo "  数据：${DATA_DIR}"
echo "  日志：${LOG_DIR}"
echo "==============================================="