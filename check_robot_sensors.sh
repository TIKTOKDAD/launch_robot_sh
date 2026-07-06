#!/usr/bin/env bash

# ============================================================
# ROS 2 Robot Sensor Diagnostic Script
# For Scout + Robosense LiDAR + HIPNUC IMU + RealSense Camera
# ============================================================

set +e

REPORT="$HOME/robot_sensor_diag_$(date +%Y%m%d_%H%M%S).txt"

LIDAR_TOPIC="/rslidar_points"
IMU_TOPIC="/IMU_data"
CAMERA_TOPIC="/camera/camera/color/image_raw"
CAMERA_INFO_TOPIC="/camera/camera/color/camera_info"
ODOM_TOPIC="/odom"

echo "============================================================" | tee -a "$REPORT"
echo " ROS 2 Robot Sensor Diagnostic Report" | tee -a "$REPORT"
echo " Time: $(date)" | tee -a "$REPORT"
echo " Report: $REPORT" | tee -a "$REPORT"
echo "============================================================" | tee -a "$REPORT"
echo "" | tee -a "$REPORT"

function section {
    echo "" | tee -a "$REPORT"
    echo "==================== $1 ====================" | tee -a "$REPORT"
}

function topic_exists {
    local topic=$1
    ros2 topic list 2>/dev/null | grep -qx "$topic"
}

function get_topic_type {
    local topic=$1
    ros2 topic list -t 2>/dev/null | grep "^$topic " | sed "s|$topic ||"
}

function get_one_msg {
    local topic=$1

    timeout 5 ros2 topic echo "$topic" --once 2>/dev/null
    local ret=$?

    if [ $ret -ne 0 ]; then
        timeout 5 ros2 topic echo "$topic" --qos-reliability best_effort --once 2>/dev/null
    fi
}

function get_frame_id {
    local topic=$1
    get_one_msg "$topic" | grep -m1 "frame_id:" | awk -F': ' '{print $2}' | tr -d '"'
}

function get_odom_child_frame {
    local topic=$1
    get_one_msg "$topic" | grep -m1 "child_frame_id:" | awk -F': ' '{print $2}' | tr -d '"'
}

function get_rate {
    local topic=$1
    local output

    output=$(timeout 8 ros2 topic hz "$topic" 2>/dev/null)
    local rate
    rate=$(echo "$output" | awk '/average rate:/ {rate=$3} END{print rate}')

    if [ -z "$rate" ]; then
        output=$(timeout 8 ros2 topic hz "$topic" --qos-reliability best_effort 2>/dev/null)
        rate=$(echo "$output" | awk '/average rate:/ {rate=$3} END{print rate}')
    fi

    echo "$rate"
}

function check_topic {
    local name=$1
    local topic=$2
    local expected_type_keyword=$3

    echo "[CHECK] $name topic: $topic" | tee -a "$REPORT"

    if topic_exists "$topic"; then
        echo "  [OK] Topic exists." | tee -a "$REPORT"
        local type
        type=$(get_topic_type "$topic")
        echo "  [TYPE] $type" | tee -a "$REPORT"

        if echo "$type" | grep -q "$expected_type_keyword"; then
            echo "  [OK] Type looks correct." | tee -a "$REPORT"
        else
            echo "  [WARN] Type may not match expected keyword: $expected_type_keyword" | tee -a "$REPORT"
        fi
    else
        echo "  [FAIL] Topic does not exist." | tee -a "$REPORT"
    fi
    echo "" | tee -a "$REPORT"
}

function check_rate {
    local name=$1
    local topic=$2
    local min_rate=$3

    echo "[HZ] Checking $name frequency: $topic" | tee -a "$REPORT"

    if ! topic_exists "$topic"; then
        echo "  [FAIL] Topic does not exist, skip hz check." | tee -a "$REPORT"
        echo "" | tee -a "$REPORT"
        return
    fi

    local rate
    rate=$(get_rate "$topic")

    if [ -z "$rate" ]; then
        echo "  [FAIL] Could not measure frequency. Maybe no data, QoS mismatch, or sensor stopped." | tee -a "$REPORT"
    else
        echo "  [RATE] average rate: $rate Hz" | tee -a "$REPORT"

        awk -v r="$rate" -v min="$min_rate" 'BEGIN {
            if (r >= min) {
                print "  [OK] Frequency is acceptable."
            } else {
                print "  [WARN] Frequency is lower than expected."
            }
        }' | tee -a "$REPORT"
    fi
    echo "" | tee -a "$REPORT"
}

function check_tf {
    local parent=$1
    local child=$2

    if [ -z "$child" ]; then
        echo "[TF] Skip empty child frame." | tee -a "$REPORT"
        return
    fi

    echo "[TF] Checking transform: $parent -> $child" | tee -a "$REPORT"

    timeout 5 ros2 run tf2_ros tf2_echo "$parent" "$child" >/tmp/tf_check_output.txt 2>&1

    if grep -q "Translation:" /tmp/tf_check_output.txt; then
        echo "  [OK] TF exists: $parent -> $child" | tee -a "$REPORT"
        grep -m1 "Translation:" /tmp/tf_check_output.txt | tee -a "$REPORT"
        grep -m1 "Rotation:" /tmp/tf_check_output.txt | tee -a "$REPORT"
    else
        echo "  [FAIL] TF not available: $parent -> $child" | tee -a "$REPORT"
        echo "  [HINT] You may need static_transform_publisher or URDF." | tee -a "$REPORT"
    fi

    echo "" | tee -a "$REPORT"
}

# ============================================================
# 1. Basic ROS environment
# ============================================================

section "Basic ROS Environment"

echo "[ROS_DISTRO] $ROS_DISTRO" | tee -a "$REPORT"
echo "[ROS_DOMAIN_ID] $ROS_DOMAIN_ID" | tee -a "$REPORT"

if command -v ros2 >/dev/null 2>&1; then
    echo "[OK] ros2 command found." | tee -a "$REPORT"
else
    echo "[FAIL] ros2 command not found. Please source ROS 2 environment first." | tee -a "$REPORT"
    exit 1
fi

echo "" | tee -a "$REPORT"
echo "[NODES]" | tee -a "$REPORT"
ros2 node list 2>/dev/null | tee -a "$REPORT"

# ============================================================
# 2. Topic existence and type
# ============================================================

section "Topic Existence and Message Type"

check_topic "LiDAR" "$LIDAR_TOPIC" "sensor_msgs/msg/PointCloud2"
check_topic "IMU" "$IMU_TOPIC" "sensor_msgs/msg/Imu"
check_topic "Camera Image" "$CAMERA_TOPIC" "sensor_msgs/msg/Image"
check_topic "Camera Info" "$CAMERA_INFO_TOPIC" "sensor_msgs/msg/CameraInfo"
check_topic "Odometry" "$ODOM_TOPIC" "nav_msgs/msg/Odometry"
check_topic "TF" "/tf" "tf2_msgs/msg/TFMessage"
check_topic "TF Static" "/tf_static" "tf2_msgs/msg/TFMessage"

# ============================================================
# 3. Frequency check
# ============================================================

section "Topic Frequency Check"

check_rate "LiDAR" "$LIDAR_TOPIC" 5
check_rate "IMU" "$IMU_TOPIC" 20
check_rate "Camera Image" "$CAMERA_TOPIC" 10
check_rate "Camera Info" "$CAMERA_INFO_TOPIC" 1
check_rate "Odometry" "$ODOM_TOPIC" 10

# ============================================================
# 4. Frame ID check
# ============================================================

section "Frame ID Check"

LIDAR_FRAME=$(get_frame_id "$LIDAR_TOPIC")
IMU_FRAME=$(get_frame_id "$IMU_TOPIC")
CAMERA_FRAME=$(get_frame_id "$CAMERA_TOPIC")
CAMERA_INFO_FRAME=$(get_frame_id "$CAMERA_INFO_TOPIC")
ODOM_FRAME=$(get_frame_id "$ODOM_TOPIC")
BASE_FRAME=$(get_odom_child_frame "$ODOM_TOPIC")

echo "[LiDAR frame_id]       $LIDAR_FRAME" | tee -a "$REPORT"
echo "[IMU frame_id]         $IMU_FRAME" | tee -a "$REPORT"
echo "[Camera image frame]   $CAMERA_FRAME" | tee -a "$REPORT"
echo "[Camera info frame]    $CAMERA_INFO_FRAME" | tee -a "$REPORT"
echo "[Odom frame_id]        $ODOM_FRAME" | tee -a "$REPORT"
echo "[Odom child_frame_id]  $BASE_FRAME" | tee -a "$REPORT"

if [ -z "$BASE_FRAME" ]; then
    BASE_FRAME="base_link"
    echo "[WARN] Could not read odom child_frame_id. Use base_link as default." | tee -a "$REPORT"
fi

if [ -z "$ODOM_FRAME" ]; then
    ODOM_FRAME="odom"
    echo "[WARN] Could not read odom frame_id. Use odom as default." | tee -a "$REPORT"
fi

# ============================================================
# 5. TF connectivity check
# ============================================================

section "TF Connectivity Check"

check_tf "$ODOM_FRAME" "$BASE_FRAME"
check_tf "$BASE_FRAME" "$LIDAR_FRAME"
check_tf "$BASE_FRAME" "$IMU_FRAME"
check_tf "$BASE_FRAME" "$CAMERA_FRAME"

# ============================================================
# 6. Generate TF tree
# ============================================================

section "TF Tree Generation"

if ros2 pkg list 2>/dev/null | grep -qx "tf2_tools"; then
    echo "[INFO] Generating TF tree using view_frames..." | tee -a "$REPORT"
    timeout 10 ros2 run tf2_tools view_frames >/tmp/view_frames_output.txt 2>&1
    cat /tmp/view_frames_output.txt | tee -a "$REPORT"
    echo "[INFO] If successful, frames.pdf may be generated in current directory." | tee -a "$REPORT"
else
    echo "[WARN] tf2_tools not found. Install it if needed:" | tee -a "$REPORT"
    echo "       sudo apt install ros-\$ROS_DISTRO-tf2-tools" | tee -a "$REPORT"
fi

# ============================================================
# 7. Diagnostic suggestions
# ============================================================

section "Automatic Diagnostic Suggestions"

echo "[SUMMARY]" | tee -a "$REPORT"

# LiDAR diagnosis
if topic_exists "$LIDAR_TOPIC"; then
    echo "  [OK] LiDAR topic exists: $LIDAR_TOPIC" | tee -a "$REPORT"
else
    echo "  [FAIL] LiDAR topic missing. Check rslidar_sdk launch, network IP, UDP port, and Robosense driver." | tee -a "$REPORT"
fi

if [ -z "$LIDAR_FRAME" ]; then
    echo "  [WARN] LiDAR frame_id is empty. Check Robosense config frame_id." | tee -a "$REPORT"
else
    echo "  [INFO] LiDAR frame_id = $LIDAR_FRAME" | tee -a "$REPORT"
fi

# IMU diagnosis
if topic_exists "$IMU_TOPIC"; then
    echo "  [OK] IMU topic exists: $IMU_TOPIC" | tee -a "$REPORT"
else
    echo "  [FAIL] IMU topic missing. Check hipnuc_imu launch, serial port, permission, or CAN interface." | tee -a "$REPORT"
fi

if [ -z "$IMU_FRAME" ]; then
    echo "  [WARN] IMU frame_id is empty. DLIO may fail. Set imu frame_id in IMU driver." | tee -a "$REPORT"
else
    echo "  [INFO] IMU frame_id = $IMU_FRAME" | tee -a "$REPORT"
fi

# Camera diagnosis
if topic_exists "$CAMERA_TOPIC"; then
    echo "  [OK] Camera image topic exists: $CAMERA_TOPIC" | tee -a "$REPORT"
else
    echo "  [FAIL] Camera image topic missing. Check RealSense launch." | tee -a "$REPORT"
fi

if topic_exists "$CAMERA_INFO_TOPIC"; then
    echo "  [OK] Camera info topic exists: $CAMERA_INFO_TOPIC" | tee -a "$REPORT"
else
    echo "  [FAIL] Camera info missing. WildOS / projection / triangulation may be affected." | tee -a "$REPORT"
fi

# Odom diagnosis
if topic_exists "$ODOM_TOPIC"; then
    echo "  [OK] Odom topic exists: $ODOM_TOPIC" | tee -a "$REPORT"
else
    echo "  [FAIL] Odom topic missing. Check Scout base driver and CAN setup." | tee -a "$REPORT"
fi

if [ "$BASE_FRAME" != "base_link" ]; then
    echo "  [WARN] Odom child_frame_id is $BASE_FRAME, not base_link. Make sure all configs use the same base frame." | tee -a "$REPORT"
else
    echo "  [OK] Base frame looks standard: base_link" | tee -a "$REPORT"
fi

echo "" | tee -a "$REPORT"
echo "[NEXT STEP ADVICE]" | tee -a "$REPORT"
echo "  1. If all topics exist and frequencies are normal, check TF tree in RViz." | tee -a "$REPORT"
echo "  2. If base_link -> LiDAR/IMU/Camera TF is missing, add static TF or URDF." | tee -a "$REPORT"
echo "  3. After TF is correct, test DLIO with LiDAR + IMU." | tee -a "$REPORT"
echo "  4. After odometry is stable, test Nav2 independently." | tee -a "$REPORT"
echo "  5. After Nav2 works, connect WildOS / visual_navigation." | tee -a "$REPORT"

echo "" | tee -a "$REPORT"
echo "============================================================" | tee -a "$REPORT"
echo " Diagnostic finished." | tee -a "$REPORT"
echo " Report saved to: $REPORT" | tee -a "$REPORT"
echo "============================================================" | tee -a "$REPORT"
