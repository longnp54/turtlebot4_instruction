# 1. Kết nối và truy cập robot

## 1.1 Kết nối Wi‑Fi

```bash
sudo nmcli connection up "netplan-wlan0-UET-Wifi-Office-Free 5Ghz"
```

## 1.2 SSH vào robot

```bash
ssh ubuntu@192.168.185.3
```

## 1.3 Port forwarding cho Create 3 web server

```bash
ssh -L 8080:192.168.186.2:80 ubuntu@<ROBOT_IP>
```

Mở trên máy PC:

```text
http://localhost:8080
```

## 1.4 Khởi động lại dịch vụ TurtleBot4

```bash
sudo systemctl restart turtlebot4
```

## 1.5 Tắt robot

```bash
sudo shutdown now
```

## 1.6 Kiểm tra trạng thái dịch vụ

```bash
sudo systemctl status turtlebot4
```

## 1.7 Kiểm tra IP của robot

```bash
ip a
hostname -I
```

## 1.8 Kiểm tra kết nối mạng từ robot

```bash
ping 8.8.8.8
```
