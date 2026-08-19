# 3. TF và điều kiện môi trường

## 3.1 Xem transform giữa odom và base_link

```bash
ros2 run tf2_ros tf2_echo odom base_link
```

## 3.2 Tạo sơ đồ TF tree

```bash
ros2 run tf2_tools view_frames
```

## 3.3 Xem map / odom / base_link

```bash
ros2 topic echo /tf --once
```

## 3.4 Kiểm tra frame đang có

```bash
ros2 run tf2_ros tf2_monitor
```

## 3.5 Kiểm tra transform cụ thể

```bash
ros2 run tf2_ros tf2_echo map base_link
```

## 3.6 Kiểm tra mọi frame trong RViz

```bash
ros2 launch turtlebot4_viz view_navigation.launch.py
```

## 3.7 Tách các bước ban đầu khi chạy robot

```bash
ros2 topic list
ros2 run tf2_ros tf2_echo odom base_link
ros2 topic hz /scan
```
