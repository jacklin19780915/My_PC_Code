#!/bin/bash

# 1. 创建Nacos配置目录
echo "===== 创建Nacos配置目录 ====="
mkdir -p /home/data/nacos_config 
cd /home/data/nacos_config 

# 2. 自动生成 application.properties 配置文件
echo "===== 生成Nacos配置文件 ====="
cat > application.properties << EOF
## 新增安全认证配置
nacos.core.auth.enabled=true 
nacos.core.auth.enable.userAgentAuthWhite=false 
## 修改密钥配置
nacos.core.auth.plugin.nacos.token.secret.key=\${NACOS_AUTH_TOKEN} 
nacos.core.auth.server.identity.key=\${NACOS_AUTH_IDENTITY_KEY} 
nacos.core.auth.server.identity.value=\${NACOS_AUTH_IDENTITY_VALUE}
EOF

# 3. Docker启动Nacos服务（单机模式+MySQL）
echo "===== 启动Docker Nacos服务 ====="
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
--restart=always \
nacos/nacos-server:v2.3.2

# 4. 部署完成提示
echo -e "\n===== Nacos 部署完成 ====="
echo "访问地址：http://192.168.3.253:8848/nacos"
echo "用户名：nacos"
echo "密码：unicorn@8888"
echo "容器状态查看命令：docker ps | grep nacos"