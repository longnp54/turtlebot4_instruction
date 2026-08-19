# 5. Mô phỏng và điều khiển thủ công

## 5.1 Chạy Gazebo TurtleBot4

```bash
ros2 launch turtlebot4_gz_bringup turtlebot4_gz.launch.py
```

## 5.2 Điều khiển thủ công bằng bàn phím

```bash
ros2 run turtlebot4_navigation teleop_keyboard
```

## 5.3 Kiểm tra topic trong mô phỏng

```bash
ros2 topic list
ros2 topic hz /scan
```

## 5.4 Xem hình ảnh trong mô phỏng

```bash
ros2 topic list | grep image
```

## 5.5 Khởi động RViz trong mô phỏng

```bash
ros2 launch turtlebot4_viz view_navigation.launch.py
```

## 5.6 Luồng làm việc mô phỏng gợi ý

```bash
ros2 launch turtlebot4_gz_bringup turtlebot4_gz.launch.py
ros2 launch turtlebot4_viz view_navigation.launch.py
ros2 run turtlebot4_navigation teleop_keyboard
```
