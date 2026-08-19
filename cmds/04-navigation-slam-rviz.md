# 4. Điều hướng, SLAM và RViz

## 4.1 Khởi động SLAM

```bash
ros2 launch turtlebot4_navigation slam.launch.py
```

## 4.2 Khởi động NAV2

```bash
ros2 launch turtlebot4_navigation nav2.launch.py
```

## 4.3 Mở RViz điều hướng

```bash
ros2 launch turtlebot4_viz view_navigation.launch.py
```

## 4.4 Điều khiển thủ công bằng bàn phím

```bash
ros2 run turtlebot4_navigation teleop_keyboard
```

## 4.5 Khởi động navigation cùng RViz

```bash
ros2 launch turtlebot4_navigation nav2.launch.py
ros2 launch turtlebot4_viz view_navigation.launch.py
```

## 4.6 Tạo map bằng SLAM

```bash
ros2 launch turtlebot4_navigation slam.launch.py
ros2 launch turtlebot4_viz view_navigation.launch.py
ros2 run turtlebot4_navigation teleop_keyboard
```

## 4.7 Lưu map (nếu cần dùng package mapping)

```bash
ros2 service list | grep map
```

> Lưu ý: Tùy phiên bản package, tên service lưu map có thể khác nhau. Hãy kiểm tra trực tiếp bằng `ros2 service list`.
