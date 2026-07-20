#!/bin/bash
########################### 配置项（自行修改） ###########################
MYSQL_ROOT_PASSWORD="Keliv518598"   # root密码
CONTAINER_NAME="mysql57"           # 容器名
MYSQL_PORT="3306"                  # 端口
DATA_DIR="/home/data/mysql57"           # 数据持久化目录
MYSQL_VERSION="5.7.26"             # 固定版本
#########################################################################

# 1. 检查 Docker
if ! command -v docker &> /dev/null; then
    echo -e "\033[31m错误：未安装 Docker，请先安装！\033[0m"
    exit 1
fi

# 2. 清理旧容器
echo -e "\033[32m===== 清理旧容器/镜像 =====\033[0m"
docker stop $CONTAINER_NAME 2>/dev/null
docker rm $CONTAINER_NAME 2>/dev/null

# 3. 创建目录
echo -e "\033[32m===== 创建数据目录 =====\033[0m"
mkdir -p $DATA_DIR/{data,logs,conf}
chmod -R 777 $DATA_DIR

# 4. 拉取官方镜像
echo -e "\033[32m===== 拉取 MySQL 5.7.26 镜像 =====\033[0m"
docker pull mysql:$MYSQL_VERSION

# 5. 启动容器
echo -e "\033[32m===== 启动 MySQL 容器 =====\033[0m"
docker run -d \
  --restart=always \
  --name $CONTAINER_NAME \
  -p $MYSQL_PORT:3306 \
  -v $DATA_DIR/data:/var/lib/mysql \
  -v $DATA_DIR/logs:/var/log/mysql \
  -v $DATA_DIR/conf:/etc/mysql/conf.d \
  -e MYSQL_ROOT_PASSWORD=$MYSQL_ROOT_PASSWORD \
  -e MYSQL_ROOT_HOST=% \
  mysql:$MYSQL_VERSION \
  --character-set-server=utf8mb4 \
  --collation-server=utf8mb4_unicode_ci \
  --explicit_defaults_for_timestamp=true

# 6. 等待MySQL完全启动
echo -e "\033[32m===== 等待 MySQL 完全启动（20秒）=====\033[0m"
sleep 30

# 7. 配置远程访问
echo -e "\033[32m===== 开启远程访问权限 =====\033[0m"
docker exec $CONTAINER_NAME mysql -uroot -p$MYSQL_ROOT_PASSWORD -e "
use mysql;
update user set host='%' where user='root';
flush privileges;
ALTER USER 'root'@'%' PASSWORD EXPIRE NEVER;
flush privileges;
" 2>/dev/null

# 8. 完成输出
echo -e "\n\033[36m==================== 部署成功 ====================\033[0m"
echo "MySQL 版本：5.7.26"
echo "容器名称：$CONTAINER_NAME"
echo "主机端口：$MYSQL_PORT"
echo "root 密码：$MYSQL_ROOT_PASSWORD"
echo "数据目录：$DATA_DIR"
echo "远程访问：已开启（任意IP可连）"
echo "开机自启：已开启"
echo -e "\033[36m===================================================\033[0m"