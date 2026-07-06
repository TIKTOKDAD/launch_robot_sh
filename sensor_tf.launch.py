from launch import LaunchDescription
from launch_ros.actions import Node


def generate_launch_description():
    return LaunchDescription([
        Node(
            package='tf2_ros',
            executable='static_transform_publisher',
            name='base_to_camera_tf',
            arguments=[
                '--x', '0.21',
                '--y', '0.00',
                '--z', '0.03',
                '--roll', '0',
                '--pitch', '0',
                '--yaw', '0',
                '--frame-id', 'base_link',
                '--child-frame-id', 'camera_link',
            ],
        ),

        # Node(
        #     package='tf2_ros',
        #     executable='static_transform_publisher',
        #     name='base_to_rslidar_tf',
        #     arguments=[
        #         '--x', '0.08',
        #         '--y', '0.00',
        #         '--z', '0.23',
        #         '--roll', '0',
        #         '--pitch', '0',
        #         '--yaw', '0',
        #         '--frame-id', 'base_link',
        #         '--child-frame-id', 'rslidar',
        #     ],
        # ),

        # Node(
        #     package='tf2_ros',
        #     executable='static_transform_publisher',
        #     name='base_to_imu_tf',
        #     arguments=[
        #         '--x', '-0.105',
        #         '--y', '0.00',
        #         '--z', '0.03',
        #         '--roll', '0',
        #         '--pitch', '0',
        #         '--yaw', '0',
        #         '--frame-id', 'base_link',
        #         '--child-frame-id', 'imu_link',
        #     ],
        # ),
    ])
