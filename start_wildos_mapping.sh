#!/usr/bin/env bash
set -e

SESSION="wildos_mapping"
WS="$HOME/wildos_ws"

# 如果已经有同名 tmux 会话，先关闭
tmux kill-session -t "$SESSION" 2>/dev/null || true

# 左屏：启动 DLIO
tmux new-session -d -s "$SESSION" -c "$WS" bash -ic '
# 优先使用你的完整环境函数
if declare -F use_wildos_full >/dev/null 2>&1; then
    use_wildos_full
else
    source /opt/ros/jazzy/setup.bash
fi

if declare -F use_wildos_venv >/dev/null 2>&1; then
    use_wildos_venv
fi

echo "========== 启动 DLIO =========="
ros2 launch direct_lidar_inertial_odometry dlio.launch.py
'

# 右屏：等待你手动按 Enter 后启动 Elevation Mapping CuPy
tmux split-window -h -t "$SESSION" -c "$HOME/elevation_ws" bash -ic '
# 优先使用你的完整环境函数
if declare -F use_wildos_full >/dev/null 2>&1; then
    use_wildos_full
else
    source /opt/ros/jazzy/setup.bash
fi

if declare -F use_wildos_venv >/dev/null 2>&1; then
    use_wildos_venv
fi

cd "$HOME/elevation_ws"
source install/setup.bash

echo "========== Elevation Mapping CuPy 已准备好 =========="
echo "请先观察左边 DLIO 是否正常启动。"
read -r -p "按 Enter 启动 Elevation Mapping CuPy，或 Ctrl-C 取消..."

echo "========== 启动 Elevation Mapping CuPy =========="
ros2 launch elevation_mapping_cupy elevation_mapping.launch.py
'

# 设置左右布局
tmux select-layout -t "$SESSION" even-horizontal

# 直接进入当前终端中的 tmux 分屏，不再新开 gnome-terminal
tmux attach -t "$SESSION"
