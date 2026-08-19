# 6. Mạng Wi‑Fi và Netplan

## 6.1 Kiểm tra trạng thái mạng

```bash
ip a
ip a show wlan0
nmcli device status
nmcli connection show
nmcli dev wifi list
iwconfig
sudo journalctl -u NetworkManager -n 50 --no-pager
```

## 6.2 Kết nối và xử lý profile Wi‑Fi

```bash
sudo nmcli dev wifi connect "TÊN_WIFI" password "MẬT_KHẨU" ifname wlan0
sudo nmcli connection up "TÊN_PROFILE"
sudo nmcli connection down "TÊN_PROFILE"
sudo nmcli connection delete "TÊN_PROFILE"
sudo nmcli connection modify "TÊN_PROFILE" 802-11-wireless-security.key-mgmt wpa-psk
sudo nmcli connection modify "TÊN_PROFILE" 802-11-wireless-security.psk "MẬT_KHẨU"
```

## 6.3 Tự động kết nối và độ ưu tiên

```bash
sudo nmcli connection modify "TÊN_PROFILE" connection.autoconnect yes
sudo nmcli connection modify "TÊN_PROFILE" connection.autoconnect-priority 10
sudo nmcli connection modify "TÊN_PROFILE" 802-11-wireless.device-interface wlan0
```

## 6.4 Quản lý file Netplan

```bash
ls /etc/netplan/
sudo nano /etc/netplan/50-wifis.yaml
sudo chmod 600 /etc/netplan/50-wifis.yaml
sudo netplan try
sudo netplan apply
```

## 6.5 Sửa lỗi sóng 5GHz, mã vùng và dịch vụ mạng

```bash
sudo nmcli dev wifi rescan
sudo iw reg set VN
sudo nano /etc/default/crda
# Sửa thành: REGDOMAIN=VN
sudo nmcli radio wifi off && sudo nmcli radio wifi on
sudo systemctl restart NetworkManager
sudo nmtui
```

## 6.6 Ghi chú xử lý sự cố Wi‑Fi

- Nếu Wi‑Fi không kết nối, kiểm tra profile, khởi động lại NetworkManager và chạy `netplan try` / `netplan apply`.
- Nếu không thấy 5GHz, kiểm tra mã vùng `REGDOMAIN=VN` và quét lại sóng bằng `nmcli dev wifi rescan`.
- Nếu robot không kết nối mạng ổn định, kiểm tra lại file Netplan và profile Wi‑Fi.
