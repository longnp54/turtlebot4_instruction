# TurtleBot4 Command Guide

Tài liệu này được chia theo từng chủ đề để bạn dễ theo dõi và sử dụng.

## Mục lục

1. [Connect and access robot](01-connect-and-access-robot.md)
2. [ROS 2 checks](02-ros2-checks.md)
3. [TF and environment](03-tf-and-environment.md)
4. [Navigation, SLAM and RViz](04-navigation-slam-rviz.md)
5. [Simulation and teleop](05-simulation-and-teleop.md)
6. [Wi‑Fi and Netplan](06-wifi-and-netplan.md)
7. [Auto Wi‑Fi setup](07-auto-wifi-setup.md) — script: [install-tb4-auto-wifi.sh](../scripts/install-tb4-auto-wifi.sh)
8. [Auto apply settings](08-auto-apply-settings.md) — script: [install-tb4-auto-apply-settings.sh](../scripts/install-tb4-auto-apply-settings.sh)

## Thứ tự làm việc gợi ý

1. Kết nối Wi‑Fi và SSH vào robot
2. Kiểm tra trạng thái ROS 2 và topic
3. Kiểm tra TF tree
4. Khởi động SLAM hoặc Nav2
5. Chạy RViz và teleop
6. Nâng cấp/khắc phục mạng Wi‑Fi nếu cần

## Ghi chú nhanh

- Nếu Wi‑Fi không kết nối, kiểm tra profile, khởi động lại NetworkManager và chạy `netplan try` / `netplan apply`.
- Nếu không thấy sóng 5GHz, kiểm tra biến `REGDOMAIN=VN` và quét lại Wi‑Fi bằng `nmcli dev wifi rescan`.
- Nếu ROS không có topic, kiểm tra dịch vụ `turtlebot4` và trạng thái mạng.
- Khi cần điều khiển robot, ưu tiên dùng `teleop_keyboard` sau khi `SLAM`/`NAV2` đã chạy.
