#!/usr/bin/env bash

# ==============================
# 一键启动：相机 / 雷达 / IMU
# 每个传感器一个独立终端窗口
# ==============================

set -e

# 检查是否安装 gnome-terminal
if ! command -v gnome-terminal >/dev/null 2>&1; then
    echo "未检测到 gnome-terminal，请先安装："
    echo "sudo apt install gnome-terminal"
    exit 1
fi

# 公共 ROS 环境加载函数
# 这里会自动尝试加载常见工作空间
COMMON_ENV='
echo "正在加载 ROS 2 环境..."
source /opt/ros/jazzy/setup.bash

for ws in "$HOME/robosense_ws" "$HOME/rslidar_ws" "$HOME/hipnuc_ws" "$HOME/realsense_ws"; do
    if [ -f "$ws/install/setup.bash" ]; then
        source "$ws/install/setup.bash"
        echo "已加载工作空间: $ws"
    fi
done

echo "ROS 2 环境加载完成。"
echo "----------------------------------------"
'

# ==============================
# 1. 启动 RealSense 相机
# ==============================
gnome-terminal \
  --title="RealSense 相机窗口" \
  -- bash -lc "
echo '========================================'
echo '【相机窗口】正在启动 RealSense 相机'
echo '启动命令：ros2 launch realsense2_camera rs_launch.py enable_color:=true enable_depth:=false'
echo '说明：开启彩色图像，关闭深度图像。'
echo '按 Ctrl+C 可以停止相机节点。'
echo '========================================'
$COMMON_ENV
ros2 launch realsense2_camera rs_launch.py enable_color:=true enable_depth:=false
echo
echo '【提示】相机节点已经退出，窗口保留用于查看日志或报错。'
exec bash
"

sleep 1

# ==============================
# 2. 启动 Robosense 雷达
# ==============================
gnome-terminal \
  --title="Robosense 雷达窗口" \
  -- bash -lc "
echo '========================================'
echo '【雷达窗口】正在启动 Robosense 激光雷达'
echo '启动命令：ros2 launch rslidar_sdk start.py'
echo '说明：启动 rslidar_sdk，发布点云等雷达数据。'
echo '按 Ctrl+C 可以停止雷达节点。'
echo '========================================'
$COMMON_ENV
ros2 launch rslidar_sdk start.py
echo
echo '【提示】雷达节点已经退出，窗口保留用于查看日志或报错。'
exec bash
"

sleep 1

# ==============================
# 3. 启动 Hipnuc IMU
# ==============================
gnome-terminal \
  --title="Hipnuc IMU窗口" \
  -- bash -lc "
echo '========================================'
echo '【IMU窗口】正在启动 Hipnuc IMU'
echo '启动命令：ros2 launch hipnuc_imu imu_spec_msg.launch.py'
echo '说明：启动 IMU 节点，发布角速度、加速度、姿态等数据。'
echo '按 Ctrl+C 可以停止 IMU 节点。'
echo '========================================'
$COMMON_ENV
ros2 launch hipnuc_imu imu_spec_msg.launch.py
echo
echo '【提示】IMU 节点已经退出，窗口保留用于查看日志或报错。'
exec bash
"

echo "三个传感器启动命令已经分别在三个窗口中执行。"
