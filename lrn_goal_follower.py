#!/usr/bin/env python3
import math

import rclpy
from rclpy.node import Node
from geometry_msgs.msg import PoseStamped, Twist
from nav_msgs.msg import Odometry


def yaw_from_quaternion(q):
    siny_cosp = 2.0 * (q.w * q.z + q.x * q.y)
    cosy_cosp = 1.0 - 2.0 * (q.y * q.y + q.z * q.z)
    return math.atan2(siny_cosp, cosy_cosp)


def clamp(value, low, high):
    return max(low, min(high, value))


class LRNGoalFollower(Node):
    def __init__(self):
        super().__init__('lrn_goal_follower')

        self.goal = None
        self.odom = None
        self.last_goal_time = None

        self.goal_sub = self.create_subscription(
            PoseStamped,
            '/goal_pose',
            self.goal_callback,
            10
        )

        self.odom_sub = self.create_subscription(
            Odometry,
            '/odom',
            self.odom_callback,
            10
        )

        self.cmd_pub = self.create_publisher(
            Twist,
            '/cmd_vel',
            10
        )

        self.timer = self.create_timer(0.1, self.control_loop)

        # 安全限速，第一次测试建议非常保守
        self.max_v = 0.20       # 最大线速度 m/s
        self.max_w = 0.60       # 最大角速度 rad/s
        self.k_v = 0.25
        self.k_w = 1.2

        self.stop_distance = 0.6
        self.goal_timeout = 1.0

        self.get_logger().info('LRN goal follower started: /goal_pose -> /cmd_vel')

    def goal_callback(self, msg):
        self.goal = msg
        self.last_goal_time = self.get_clock().now()

    def odom_callback(self, msg):
        self.odom = msg

    def publish_stop(self):
        cmd = Twist()
        self.cmd_pub.publish(cmd)

    def control_loop(self):
        if self.goal is None or self.odom is None:
            self.publish_stop()
            return

        now = self.get_clock().now()
        if self.last_goal_time is None:
            self.publish_stop()
            return

        age = (now - self.last_goal_time).nanoseconds * 1e-9
        if age > self.goal_timeout:
            self.get_logger().warn('Goal timeout, stopping robot.')
            self.publish_stop()
            return

        # goal 和 odom 都在 odom 坐标系下
        robot_pos = self.odom.pose.pose.position
        robot_ori = self.odom.pose.pose.orientation
        goal_pos = self.goal.pose.position

        dx = goal_pos.x - robot_pos.x
        dy = goal_pos.y - robot_pos.y
        distance = math.hypot(dx, dy)

        robot_yaw = yaw_from_quaternion(robot_ori)

        # 把 odom 坐标系下的目标点转换到 base_link 方向理解
        x_body = math.cos(robot_yaw) * dx + math.sin(robot_yaw) * dy
        y_body = -math.sin(robot_yaw) * dx + math.cos(robot_yaw) * dy

        target_angle = math.atan2(y_body, x_body)

        cmd = Twist()

        if distance < self.stop_distance:
            self.publish_stop()
            return

        # 角度偏差太大时，先转向，少往前冲
        angle_abs = abs(target_angle)

        v = self.k_v * distance
        w = self.k_w * target_angle

        v = clamp(v, 0.0, self.max_v)
        w = clamp(w, -self.max_w, self.max_w)

        if angle_abs > 0.8:
            v = 0.0
        elif angle_abs > 0.4:
            v *= 0.4

        cmd.linear.x = v
        cmd.angular.z = w

        self.cmd_pub.publish(cmd)


def main():
    rclpy.init()
    node = LRNGoalFollower()

    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    finally:
        node.publish_stop()
        node.destroy_node()
        rclpy.shutdown()


if __name__ == '__main__':
    main()
