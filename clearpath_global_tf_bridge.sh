#!/usr/bin/env bash
set -e

source /opt/ros/jazzy/setup.bash

# 如果你的 Clearpath 仿真工作空间是 ~/sim_ws，就自动 source
if [ -f "$HOME/sim_ws/install/setup.bash" ]; then
  source "$HOME/sim_ws/install/setup.bash"
fi

python3 - <<'PY'
import rclpy
from rclpy.node import Node
from rclpy.qos import QoSProfile, HistoryPolicy, ReliabilityPolicy, DurabilityPolicy
from std_msgs.msg import String
from tf2_msgs.msg import TFMessage


class ClearpathTFBridge(Node):
    def __init__(self):
        super().__init__('clearpath_global_tf_bridge')

        robot_ns = '/a300_0000'

        tf_qos = QoSProfile(
            history=HistoryPolicy.KEEP_LAST,
            depth=100,
            reliability=ReliabilityPolicy.RELIABLE,
            durability=DurabilityPolicy.VOLATILE
        )

        tf_static_qos = QoSProfile(
            history=HistoryPolicy.KEEP_LAST,
            depth=100,
            reliability=ReliabilityPolicy.RELIABLE,
            durability=DurabilityPolicy.TRANSIENT_LOCAL
        )

        # robot_state_publisher 只在 Clearpath namespace 下发布 URDF。
        # 转发到全局 topic，使无 namespace 启动的 RViz 能使用
        # 默认 robot_description topic 显示机器人模型。
        robot_description_qos = QoSProfile(
            history=HistoryPolicy.KEEP_LAST,
            depth=1,
            reliability=ReliabilityPolicy.RELIABLE,
            durability=DurabilityPolicy.TRANSIENT_LOCAL
        )

        self.tf_pub = self.create_publisher(
            TFMessage,
            '/tf',
            tf_qos
        )

        self.tf_static_pub = self.create_publisher(
            TFMessage,
            '/tf_static',
            tf_static_qos
        )

        self.robot_description_pub = self.create_publisher(
            String,
            '/robot_description',
            robot_description_qos
        )
        self.robot_description_msg = None
        self.robot_description_subscriber_count = 0

        self.tf_sub = self.create_subscription(
            TFMessage,
            f'{robot_ns}/tf',
            self.tf_callback,
            tf_qos
        )

        self.tf_static_sub = self.create_subscription(
            TFMessage,
            f'{robot_ns}/tf_static',
            self.tf_static_callback,
            tf_static_qos
        )

        self.robot_description_sub = self.create_subscription(
            String,
            f'{robot_ns}/robot_description',
            self.robot_description_callback,
            robot_description_qos
        )
        # Clearpath 默认 RViz 配置使用 Volatile QoS。缓存 URDF 并在
        # 新 RViz 订阅者连入时重发一次，避免受启动顺序影响。
        self.robot_description_timer = self.create_timer(
            0.5,
            self.publish_robot_description_to_new_subscribers
        )

        self.get_logger().info(f'Bridge started: {robot_ns}/tf -> /tf')
        self.get_logger().info(f'Bridge started: {robot_ns}/tf_static -> /tf_static')
        self.get_logger().info(
            f'Bridge started: {robot_ns}/robot_description -> /robot_description'
        )

    def tf_callback(self, msg):
        self.tf_pub.publish(msg)

    def tf_static_callback(self, msg):
        self.tf_static_pub.publish(msg)

    def robot_description_callback(self, msg):
        self.robot_description_msg = msg
        self.robot_description_pub.publish(msg)

    def publish_robot_description_to_new_subscribers(self):
        subscriber_count = self.robot_description_pub.get_subscription_count()
        if (
            self.robot_description_msg is not None
            and subscriber_count > self.robot_description_subscriber_count
        ):
            self.robot_description_pub.publish(self.robot_description_msg)
        self.robot_description_subscriber_count = subscriber_count


def main():
    rclpy.init()
    node = ClearpathTFBridge()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    node.destroy_node()
    rclpy.shutdown()


if __name__ == '__main__':
    main()
PY
