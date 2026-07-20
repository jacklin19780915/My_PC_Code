#!/bin/bash

echo "===== 开始一键安装 Redis ====="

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