#!/usr/bin/env bash
set -e

SESSION="clearpath_citysim"
WS="$HOME/sim_ws"

# 如果已经有同名 tmux 会话，先关闭
tmux kill-session -t "$SESSION" 2>/dev/null || true

# 左屏：启动 Gazebo
tmux new-session -d -s "$SESSION" -c "$WS" bash -ic '
cd "$HOME/sim_ws"

# 优先使用你的完整环境函数
if declare -F use_wildos_full >/dev/null 2>&1; then
    use_wildos_full
else
    source /opt/ros/jazzy/setup.bash
    source install/setup.bash
fi

echo "========== 启动 Clearpath Gazebo citysim =========="  y= -90 具有挑战  -43 可以完整的实现路径 
ros2 launch clearpath_gz simulation.launch.py setup_path:=$HOME/clearpath world:=citysim x:=-15 y:=-90 z:=5.23 yaw:=1.57 rviz:=false
'

# 右屏：等待 Gazebo 稳定后启动 RViz  
tmux split-window -h -t "$SESSION" -c "$WS" bash -ic '
cd "$HOME/sim_ws"

# 优先使用你的完整环境函数
if declare -F use_wildos_full >/dev/null 2>&1; then
    use_wildos_full
else
    source /opt/ros/jazzy/setup.bash
    source install/setup.bash
fi

echo "========== 等待 Gazebo 仿真稳定 =========="
echo "正在等待 /clock 话题..."

until timeout 2 ros2 topic echo /clock --once >/dev/null 2>&1; do
    echo "Gazebo 还没稳定，继续等待..."
    sleep 2
done


echo "========== Gazebo 已稳定 =========="
read -r -p "按 Enter 启动 Clearpath RViz，或 Ctrl-C 取消..."

echo "========== 启动 Clearpath RViz =========="
ros2 launch clearpath_viz view_robot.launch.py  use_sim_time:=true
'

# 设置左右布局  ros2 launch clearpath_viz view_robot.launch.py namespace:=a300_0000 use_sim_time:=true
tmux select-layout -t "$SESSION" even-horizontal

# 进入 tmux 界面
tmux attach -t "$SESSION"
