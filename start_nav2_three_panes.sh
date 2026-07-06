#!/bin/bash

SESSION_NAME="nav2_stack"
PARAM_FILE="$HOME/nav2_scout_odom.yaml"
BRIDGE_FILE="$HOME/nav2_bridge/goal_pose_to_nav2.py"

# 如果已有同名 tmux 会话，先关闭，避免重复启动
tmux kill-session -t "$SESSION_NAME" 2>/dev/null

# 基础检查
if [ ! -f "$PARAM_FILE" ]; then
  echo "[ERROR] 找不到 Nav2 参数文件: $PARAM_FILE"
  echo "请确认 nav2_scout_odom.yaml 放在当前用户 HOME 目录下。"
  exit 1
fi

if [ ! -f "$BRIDGE_FILE" ]; then
  echo "[ERROR] 找不到 bridge 脚本: $BRIDGE_FILE"
  echo "请确认 goal_pose_to_nav2.py 放在 ~/nav2_bridge/ 目录下。"
  exit 1
fi

# 创建 tmux 会话
tmux new-session -d -s "$SESSION_NAME" -n main

# Pane 0: pointcloud_to_laserscan
tmux send-keys -t "$SESSION_NAME:main.0" "source /opt/ros/jazzy/setup.bash" C-m
tmux send-keys -t "$SESSION_NAME:main.0" "echo '========== Pane 1: pointcloud_to_laserscan =========='" C-m
tmux send-keys -t "$SESSION_NAME:main.0" "ros2 run pointcloud_to_laserscan pointcloud_to_laserscan_node --ros-args -r cloud_in:=/rslidar_points -r scan:=/scan -p target_frame:=base_link -p transform_tolerance:=0.2 -p min_height:=-0.2 -p max_height:=0.6 -p angle_min:=-3.14159 -p angle_max:=3.14159 -p angle_increment:=0.0087 -p scan_time:=0.1 -p range_min:=0.3 -p range_max:=20.0" C-m

# Pane 1: Nav2
tmux split-window -h -t "$SESSION_NAME:main.0"
tmux send-keys -t "$SESSION_NAME:main.1" "source /opt/ros/jazzy/setup.bash" C-m
tmux send-keys -t "$SESSION_NAME:main.1" "echo '========== Pane 2: Nav2 navigation_launch =========='" C-m
tmux send-keys -t "$SESSION_NAME:main.1" "sleep 3; ros2 launch nav2_bringup navigation_launch.py use_sim_time:=false autostart:=true params_file:=$HOME/nav2_scout_odom.yaml" C-m

# Pane 2: goal_pose_to_nav2 bridge
tmux split-window -v -t "$SESSION_NAME:main.1"
tmux send-keys -t "$SESSION_NAME:main.2" "source /opt/ros/jazzy/setup.bash" C-m
tmux send-keys -t "$SESSION_NAME:main.2" "echo '========== Pane 3: goal_pose_to_nav2 bridge =========='" C-m
tmux send-keys -t "$SESSION_NAME:main.2" "sleep 8; python3 $HOME/nav2_bridge/goal_pose_to_nav2.py" C-m

# 布局：左侧 pointcloud_to_laserscan，右上 Nav2，右下 bridge
tmux select-layout -t "$SESSION_NAME:main" tiled

# 进入 tmux 会话
tmux attach-session -t "$SESSION_NAME"
