#!/bin/bash
set -euo pipefail

echo "==============================================="
echo "     脚本 1/2：安装 Docker + 部署 MySQL 8.0"
echo "==============================================="

# ========================== 固定配置 ==========================
MYSQL_PWD="Pst@1597503"
TIMEZONE="Asia/Shanghai"

# ========================== 端口检查函数 ==========================
check_port() {
  if ss -tuln | grep -q ":$1 "; then
    echo "❌ 端口 $1 已被占用，退出"
    exit 1
  fi
}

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
"https://hub.rat.dev",
"https://dockerproxy.cn"
],
"log-driver": "json-file",
"log-opts": {"max-size": "100m","max-file":"3"}
}
EOF

systemctl daemon-reload
systemctl enable --now docker
docker info
echo -e "\n✅ Docker 安装并启动完成"

# ========================== 2 部署 MySQL 8.0 ==========================
echo -e "\n[2/2] 部署 MySQL 8.0"
check_port 3306

# 清理旧容器
docker rm -f mysql 2>/dev/null
mkdir -p /home/data/mysql/{data,conf}

docker run -d \
--name mysql \
--restart=always \
-p 3306:3306 \
-e MYSQL_ROOT_PASSWORD=${MYSQL_PWD} \
-e TZ=${TIMEZONE} \
-v /home/data/mysql/data:/var/lib/mysql \
-v /home/data/mysql/conf:/etc/mysql/conf.d \
mysql:8.0 \
--character-set-server=utf8mb4 \
--collation-server=utf8mb4_unicode_ci

echo -e "\n==============================================="
echo "                脚本 1 执行完成！"
echo "==============================================="
echo "MySQL 版本：8.0"
echo "端口：3306"
echo "密码：${MYSQL_PWD}"
echo "数据目录：/home/data/mysql/data"
echo -e "⚠️  请执行第二个脚本：./02-deploy-all-services.sh"
echo "==============================================="