# 7 — Auto Apply TurtleBot4 Settings

Tự động apply tất cả settings sau khi `turtlebot4-setup` lưu file — không cần thao tác thủ công.

**Files được watch:**
- `/etc/netplan/50-wifis.yaml` → WiFi
- `/etc/turtlebot4/setup.bash` → ROS env (domain ID, RMW, namespace, discovery server)
- `/etc/turtlebot4/discovery.sh` → Fast DDS discovery server

---

## Cài đặt lần đầu

```bash
# Từ máy tính, copy installer lên robot
scp /path/to/install-tb4-auto-apply.sh ubuntu@<ROBOT_IP>:~/

# SSH vào robot và chạy
ssh ubuntu@<ROBOT_IP>
sudo bash ~/install-tb4-auto-apply.sh
```

---

## Kiểm tra sau khi cài

```bash
# Service có đang watch không
sudo systemctl status tb4-auto-apply.path --no-pager

# Log lần chạy gần nhất
sudo journalctl -u tb4-auto-apply.service -n 50 --no-pager
```

---

## Test trigger thủ công

```bash
sudo touch /etc/netplan/50-wifis.yaml
sleep 5
sudo journalctl -u tb4-auto-apply.service -n 50 --no-pager
```

---

## Xem log realtime

```bash
sudo journalctl -u tb4-auto-apply.service -f
```

---

## Gỡ cài đặt

```bash
sudo systemctl disable --now tb4-auto-apply.path
sudo systemctl disable --now tb4-auto-apply.service
sudo rm -f /etc/systemd/system/tb4-auto-apply.path
sudo rm -f /etc/systemd/system/tb4-auto-apply.service
sudo rm -f /usr/local/bin/tb4-auto-apply.sh
sudo systemctl daemon-reload
```

---

## Troubleshoot

```bash
# Xem connections WiFi hiện tại
nmcli -t -f NAME,TYPE connection show

# Xem IP hiện tại
ip addr show wlan0

# Xem gateway
ip route show default

# Kiểm tra turtlebot4 service sau khi apply
sudo systemctl status turtlebot4.service --no-pager

# Kiểm tra DDS config Create3
curl http://192.168.186.2/ros-config -s | grep -oP '(?<=value=")[^"]*' | head -10
```
