#!/usr/bin/env bash

# 功能：
# 在当前 GNOME Terminal 窗口中创建 5 个 tab，
# 每个 tab 中提前输入对应命令，但不自动运行最终启动命令。
#
# Tab 1：Scout Mini 实车全部基础驱动
# Tab 2：DLIO + Elevation Mapping
# Tab 3：Graphnav Builder
# Tab 4：WildOS Visual Navigation
# Tab 5：Graphnav Planner
#
# 第 3、第 4、第 5 个 tab 会先自动执行：
#
#   use_wildos_full
#
# 然后将对应的 ros2 launch 命令输入终端，
# 等待用户手动按 Enter 启动。

set -u

# =========================
# 基础检查
# =========================

if ! command -v xdotool >/dev/null 2>&1; then
    echo "缺少 xdotool，请先安装："
    echo
    echo "sudo apt install -y xdotool"
    exit 1
fi

# 获取当前活动窗口 ID
WIN_ID="$(xdotool getactivewindow)"

if [ -z "${WIN_ID}" ]; then
    echo "错误：无法获取当前活动的 GNOME Terminal 窗口。"
    exit 1
fi

# =========================
# 后台创建标签页
# =========================

(
    # 等待当前脚本启动完成
    sleep 1.2

    # 激活最初启动脚本的终端窗口
    xdotool windowactivate "${WIN_ID}"
    sleep 0.5

    # 只输入命令，不按回车
    type_cmd() {
        local cmd="$1"

        xdotool type \
            --clearmodifiers \
            --delay 1 \
            "${cmd}"

        sleep 0.4
    }

    # 输入命令，并自动按回车执行
    run_cmd() {
        local cmd="$1"

        xdotool type \
            --clearmodifiers \
            --delay 1 \
            "${cmd}"

        xdotool key Return
        sleep 1.5
    }

    # 创建新的 GNOME Terminal tab
    new_tab() {
        xdotool key ctrl+shift+t
        sleep 1.2
    }

    # ============================================================
    # Tab 1：Scout Mini 实车基础驱动
    # ============================================================

    run_cmd "cd ~/launch_robot_sh"

    type_cmd "./start_robot_all.sh"

    # ============================================================
    # Tab 2：WildOS Mapping
    # DLIO + Elevation Mapping 等建图节点
    # ============================================================

    new_tab

    run_cmd "cd ~/launch_robot_sh"

    type_cmd "./start_wildos_mapping.sh"

    # ============================================================
    # Tab 3：Graphnav Builder
    # 先自动执行 use_wildos_full
    # 再摆好 launch 命令，等待手动回车
    # ============================================================

    new_tab

    run_cmd "cd ~/launch_robot_sh"

    run_cmd "use_wildos_full"

    sleep 2

    type_cmd "ros2 launch graphnav_builder graphnav_builder.launch.py"

    # ============================================================
    # Tab 4：WildOS Visual Navigation
    # 先自动执行 use_wildos_full
    # 再摆好 launch 命令，等待手动回车
    # ============================================================

    new_tab

    run_cmd "cd ~/launch_robot_sh"

    run_cmd "use_wildos_full"

    sleep 2

    type_cmd "ros2 launch visual_navigation wildos_launch.py do_object_search:=true"

    # ============================================================
    # Tab 5：Graphnav Planner
    # 先自动执行 use_wildos_full
    # 再摆好 launch 命令，等待手动回车
    # ============================================================

    new_tab

    run_cmd "cd ~/launch_robot_sh"

    run_cmd "use_wildos_full"

    sleep 2

    type_cmd "ros2 launch graphnav_planner graphnav_planner.launch.yml"

) >/tmp/prepare_wildos_scoutmini_tabs.log 2>&1 &

echo "正在创建 5 个 Scout Mini GNOME Terminal tab。"
echo "请暂时不要操作键盘和鼠标，等待约 12 秒。"
echo
echo "Tab 1：./start_robot_all.sh"
echo "Tab 2：./start_wildos_mapping.sh"
echo "Tab 3：Graphnav Builder"
echo "Tab 4：WildOS Visual Navigation"
echo "Tab 5：Graphnav Planner"
echo
echo "所有最终启动命令均不会自动运行，请依次进入各 tab 后手动按 Enter。"
echo
echo "后台日志：/tmp/prepare_wildos_scoutmini_tabs.log"
