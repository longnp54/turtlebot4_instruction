# 2. Kiểm tra ROS 2

## 2.1 Liệt kê topic

```bash
ros2 topic list
```

## 2.2 Kiểm tra tần suất topic

```bash
ros2 topic hz /scan
```

## 2.3 Đọc một thông điệp

```bash
ros2 topic echo /scan --once
```

## 2.4 Xem node đang chạy

```bash
ros2 node list
```

## 2.5 Xem service đang có

```bash
ros2 service list
```

## 2.6 Kiểm tra trạng thái package ROS 2

```bash
ros2 pkg list
```

## 2.7 Kiểm tra biến môi trường ROS

```bash
echo $ROS_DISTRO
echo $ROS_DOMAIN_ID
```

## 2.8 Xem log của node

```bash
ros2 topic echo /rosout --once
```
