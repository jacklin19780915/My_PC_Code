#!/bin/bash
#sed -i 's/\r$//' tdengine_delpoy.sh修改属性才能执行成功
mkdir -p /pst/soft/taos/data /pst/soft/taos/log
chmod 777 /pst/soft/taos/data
chmod 777 /pst/soft/taos/log

docker run -d \
  --name tdengine \
  --restart=always \
  -v /pst/soft/taos/data:/var/lib/taos \
  -v /pst/soft/taos/log:/var/log/taos \
  -p 6030:6030 \
  -p 6041:6041 \
  -p 6035:6035 \
  -p 6060:6060 \
  -p 6042:6042 \
  -e TAOS_TIMEZONE=Asia/Shanghai \
  tdengine/tdengine

echo "等待 TDengine 完全启动 25 秒..."
sleep 30

# 自动修改密码 + 建库建表（无密码登录，修复认证失败）
docker exec -i tdengine /bin/bash << 'EOF'
taos -h localhost << SQL
ALTER USER root PASS 'Pst@1597503';
CREATE DATABASE klick PRECISION 'ms' KEEP 365 DURATION 10 BUFFER 16;
use klick;
CREATE TABLE test(ts timestamp, sensor_data float);
CREATE STABLE iot_node_history (ts timestamp, sensor_data varchar(1024)) TAGS (node_id bigint);
CREATE STABLE iot_sensor_history (ts timestamp, sensor_data double) TAGS (node_id bigint, sensor_id bigint);
SQL
EOF

echo -e "\n============================================="
echo " ✅ TDengine 部署完成！"
echo " 账号：root"
echo " 密码：Pst@1597503"
echo " 数据库：klick（已创建）"
echo " 表/超级表：已自动创建"
echo "============================================="
