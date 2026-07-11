#!/usr/bin/env bash

# 功能：
# 在当前 GNOME Terminal 窗口中创建 8 个 tab
# 每个 tab 里提前输入对应命令，但不自动运行
# 第 4、第 5、第 6、第 7、第 8 个 tab 会先自动执行 use_wildos_full，
# 然后把 ros2 launch 命令摆好等待你回车

if ! command -v xdotool >/dev/null 2>&1; then
  echo "缺少 xdotool，请先安装："
  echo "sudo apt install -y xdotool"
  exit 1
fi

WIN_ID=$(xdotool getactivewindow)

(
  sleep 1.2

  xdotool windowactivate "$WIN_ID"
  sleep 0.5

  type_cmd() {
    xdotool type --clearmodifiers --delay 1 "$1"
    sleep 0.4
  }

  run_cmd() {
    xdotool type --clearmodifiers --delay 1 "$1"
    xdotool key Return
    sleep 1.5
  }

  new_tab() {
    # GNOME Terminal 新建 tab：Shift + Ctrl + T
    xdotool key ctrl+shift+t
    sleep 1.2
  }

  # =========================
  # Tab 1：Clearpath Citysim
  # =========================
  run_cmd "cd ~/launch_robot_sh"
  type_cmd "./start_clearpath_citysim.sh"

  # =========================
  # Tab 2：TF bridge
  # =========================
  new_tab
  run_cmd "cd ~/launch_robot_sh"
  type_cmd "./clearpath_global_tf_bridge.sh"

  # =========================
  # Tab 3：WildOS mapping
  # =========================
  new_tab
  run_cmd "cd ~/launch_robot_sh"
  type_cmd "./start_wildos_mapping.sh"

  # =========================
  # Tab 4：Graphnav builder
  # =========================
  new_tab
  run_cmd "cd ~/launch_robot_sh"
  run_cmd "use_wildos_full"
  sleep 2
  type_cmd "ros2 launch graphnav_builder graphnav_builder.launch.py use_sim_time:=true"

  # =========================
  # Tab 5：WildOS nav
  # =========================
  new_tab
  run_cmd "cd ~/launch_robot_sh"
  run_cmd "use_wildos_full"
  sleep 2
  type_cmd "ros2 launch visual_navigation wildos_launch.py do_object_search:=true use_sim_time:=true"

  # =========================
  # Tab 6：Graphnav planner
  # =========================
  new_tab
  run_cmd "cd ~/launch_robot_sh"
  run_cmd "use_wildos_full"
  sleep 2
  type_cmd "ros2 launch graphnav_planner graphnav_planner.launch.yml"

  # =========================
  # Tab 7：Graphnav Nav2 bridge
  # =========================
  new_tab
  run_cmd "cd ~/launch_robot_sh"
  run_cmd "use_wildos_full"
  sleep 2
  type_cmd "ros2 launch graphnav_nav2_bridge graphnav_nav2.launch.py"

  # =========================
  # Tab 8：A300 path visualization
  # 先运行 use_wildos_full
  # 然后摆 ros2 launch 命令，不回车
  # =========================
  new_tab
  run_cmd "cd ~/launch_robot_sh"
  run_cmd "use_wildos_full"
  sleep 2
  type_cmd "ros2 launch a300_path_visualization a300_path_visualization.launch.py"

) >/tmp/prepare_wildos_citysim_tabs.log 2>&1 &

echo "正在创建 8 个 GNOME Terminal tab，请不要动键盘鼠标，等待几秒。"
