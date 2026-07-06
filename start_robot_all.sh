#!/usr/bin/env bash

# ==========================================================
# 一键启动机器人底层系统：
# 1. 一个 gnome-terminal + tmux 三分屏：相机 / 雷达 / IMU
# 2. 一个 gnome-terminal + tmux 两分屏：静态 TF / Scout 底盘
# ==========================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

SENSOR_SESSION="robot_sensors"
BASE_SESSION="robot_base"

# ---------- 检查依赖 ----------
if ! command -v gnome-terminal >/dev/null 2>&1; then
    echo "[ERROR] 未检测到 gnome-terminal，请先安装："
    echo "sudo apt install -y gnome-terminal"
    exit 1
fi

if ! command -v tmux >/dev/null 2>&1; then
    echo "[ERROR] 未检测到 tmux，请先安装："
    echo "sudo apt install -y tmux"
    exit 1
fi

# ---------- 公共 ROS 环境 ----------
# 注意：这里不要依赖 ~/.bashrc 里的 alias，因为 bash -lc 里不一定能正确加载 alias。
COMMON_ENV='
echo "[ENV] 正在加载 ROS 2 环境..."
source /opt/ros/jazzy/setup.bash

for ws in \
    "$HOME/robosense_ws" \
    "$HOME/nebula2-wildos-main" \
    "$HOME/rslidar_ws" \
    "$HOME/hipnuc_ws" \
    "$HOME/realsense_ws" \
    "$HOME/scout_ws" \
    "$HOME/scout_ros2_ws"
do
    if [ -f "$ws/install/setup.bash" ]; then
        source "$ws/install/setup.bash"
        echo "[ENV] 已加载工作空间: $ws"
    fi
done

echo "[ENV] ROS 2 环境加载完成。"
echo "----------------------------------------"
'

# ---------- 如果旧 tmux session 存在，先关闭 ----------
if tmux has-session -t "$SENSOR_SESSION" 2>/dev/null; then
    echo "[INFO] 检测到旧的 tmux session: $SENSOR_SESSION，正在关闭..."
    tmux kill-session -t "$SENSOR_SESSION"
fi

if tmux has-session -t "$BASE_SESSION" 2>/dev/null; then
    echo "[INFO] 检测到旧的 tmux session: $BASE_SESSION，正在关闭..."
    tmux kill-session -t "$BASE_SESSION"
fi

# ==========================================================
# 窗口 1：传感器 tmux 三分屏
# ==========================================================

echo "[INFO] 创建传感器 tmux 三分屏..."

tmux new-session -d -s "$SENSOR_SESSION" -n "sensors" \
"bash -lc '
echo \"========================================\"
echo \"【相机 Pane】RealSense 相机\"
echo \"命令：ros2 launch realsense2_camera rs_launch.py enable_color:=true enable_depth:=false\"
echo \"========================================\"
$COMMON_ENV
ros2 launch realsense2_camera rs_launch.py enable_color:=true enable_depth:=false
echo
echo \"[相机] 节点已退出，窗口保留用于查看日志。手动输入 exit 可关闭 pane。\"
exec bash
'"

tmux split-window -h -t "$SENSOR_SESSION":0 \
"bash -lc '
echo \"========================================\"
echo \"【雷达 Pane】Robosense 雷达\"
echo \"命令：ros2 launch rslidar_sdk start.py\"
echo \"========================================\"
$COMMON_ENV
ros2 launch rslidar_sdk start.py
echo
echo \"[雷达] 节点已退出，窗口保留用于查看日志。手动输入 exit 可关闭 pane。\"
exec bash
'"

tmux split-window -v -t "$SENSOR_SESSION":0.1 \
"bash -lc '
echo \"========================================\"
echo \"【IMU Pane】Hipnuc IMU\"
echo \"命令：ros2 launch hipnuc_imu imu_spec_msg.launch.py\"
echo \"========================================\"
$COMMON_ENV
ros2 launch hipnuc_imu imu_spec_msg.launch.py
echo
echo \"[IMU] 节点已退出，窗口保留用于查看日志。手动输入 exit 可关闭 pane。\"
exec bash
'"

tmux select-layout -t "$SENSOR_SESSION":0 tiled

gnome-terminal \
  --title="传感器窗口：Camera / LiDAR / IMU" \
  -- bash -lc "tmux attach-session -t $SENSOR_SESSION"

sleep 2

# ==========================================================
# 窗口 2：静态 TF + Scout 底盘 tmux 两分屏
# ==========================================================

echo "[INFO] 创建 TF + Scout 底盘 tmux 两分屏..."

tmux new-session -d -s "$BASE_SESSION" -n "base_tf" \
"bash -lc '
echo \"========================================\"
echo \"【TF Pane】正在启动传感器静态 TF\"
echo \"命令：ros2 launch $SCRIPT_DIR/sensor_tf.launch.py\"
echo \"========================================\"
$COMMON_ENV
ros2 launch \"$SCRIPT_DIR/sensor_tf.launch.py\"
echo
echo \"[TF] 节点已退出，窗口保留用于查看日志。手动输入 exit 可关闭 pane。\"
exec bash
'"

tmux split-window -h -t "$BASE_SESSION":0 \
"bash -lc '
echo \"========================================\"
echo \"【Scout Pane】正在启动 Scout Mini 底盘\"
echo \"命令：ros2 launch scout_base scout_mini_base.launch.py\"
echo \"========================================\"
$COMMON_ENV

echo \"[CAN] 尝试初始化 can0...\"
sudo modprobe gs_usb || true
sudo ip link set can0 down 2>/dev/null || true
sudo ip link set can0 type can bitrate 500000 || true
sudo ip link set can0 up || true
ip -details link show can0 || true

echo \"----------------------------------------\"
ros2 launch scout_base scout_mini_base.launch.py
echo
echo \"[Scout] 节点已退出，窗口保留用于查看日志。手动输入 exit 可关闭 pane。\"
exec bash
'"

tmux select-layout -t "$BASE_SESSION":0 even-horizontal

gnome-terminal \
  --title="底盘与 TF 窗口：Static TF / Scout Base" \
  -- bash -lc "tmux attach-session -t $BASE_SESSION"

echo "=========================================================="
echo "[OK] 已启动两个窗口："
echo "  1. 传感器窗口：tmux 三分屏 Camera / LiDAR / IMU"
echo "  2. 底盘与 TF 窗口：tmux 两分屏 Static TF / Scout Base"
echo "=========================================================="


