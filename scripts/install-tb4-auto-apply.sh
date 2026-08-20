#!/usr/bin/env bash
# install-tb4-auto-apply.sh
# Chạy một lần trên robot: sudo bash install-tb4-auto-apply.sh
# Tự nhúng script chính vào /usr/local/bin/ — không cần file phụ.
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Run with sudo: sudo bash $0"; exit 1; }

SCRIPT_DST="/usr/local/bin/tb4-auto-apply.sh"
SERVICE_FILE="/etc/systemd/system/tb4-auto-apply.service"
PATH_FILE="/etc/systemd/system/tb4-auto-apply.path"

# ── Dừng và xóa service cũ nếu có (tên khác) ────────────────────────────────
for old in tb4-apply-wifi tb4-auto-apply-settings tb4-auto-wifi; do
  for ext in path service; do
    unit="${old}.${ext}"
    if systemctl list-unit-files | grep -q "^${unit}"; then
      systemctl disable --now "$unit" 2>/dev/null || true
      rm -f "/etc/systemd/system/$unit"
      echo "✓ Removed old unit: $unit"
    fi
  done
done

# ── Nhúng script chính ───────────────────────────────────────────────────────
cat > "$SCRIPT_DST" <<'APPLY_SCRIPT'
#!/usr/bin/env bash
# /usr/local/bin/tb4-auto-apply.sh
# Tự động apply TẤT CẢ settings sau khi turtlebot4-setup lưu file.
#
# Files được watch (turtlebot4-setup ghi vào đây):
#   /etc/netplan/50-wifis.yaml       → WiFi
#   /etc/turtlebot4/setup.bash       → ROS env (domain ID, RMW, namespace, discovery)
#   /etc/turtlebot4/discovery.sh     → Fast DDS discovery server config
#
# Flow: WiFi → Discovery server → Restart turtlebot4.service
# (restart service là đủ vì turtlebot4-start source /etc/turtlebot4/setup.bash)
set -euo pipefail

LOG_TAG="tb4-auto-apply"
YAML_FILE="/etc/netplan/50-wifis.yaml"
SETUP_FILE="/etc/turtlebot4/setup.bash"
DISCOVERY_SH="/etc/turtlebot4/discovery.sh"

log()  { echo "[$LOG_TAG] $*"; logger -t "$LOG_TAG" "$*"; }
warn() { log "WARN: $*"; }
normalize() { echo "${1,,}" | tr -s '[:space:]' ' ' | sed 's/^ //; s/ $//'; }

# ── LOCK — ngăn 2 instance chạy song song (NM ghi file → path trigger lại) ──
LOCK_FILE="/run/tb4-auto-apply.lock"
COOLDOWN_FILE="/run/tb4-auto-apply.cooldown"

# Cooldown 60s — nếu vừa chạy xong thì bỏ qua trigger tiếp theo
if [[ -f "$COOLDOWN_FILE" ]]; then
  LAST=$(cat "$COOLDOWN_FILE" 2>/dev/null || echo 0)
  NOW=$(date +%s)
  DIFF=$(( NOW - LAST ))
  if (( DIFF < 60 )); then
    log "Cooldown còn $((60 - DIFF))s — bỏ qua trigger này"
    exit 0
  fi
fi

# Flock — nếu đang có instance khác chạy thì thoát ngay
exec 9>"$LOCK_FILE"
flock -n 9 || { log "Instance khác đang chạy — thoát"; exit 0; }

# ═══════════════════════════════════════════════════════════════════════════════
# PHẦN 1 — WIFI
# ═══════════════════════════════════════════════════════════════════════════════
apply_wifi() {
  if [[ ! -f "$YAML_FILE" ]]; then
    warn "Không tìm thấy $YAML_FILE — bỏ qua WiFi"
    return 0
  fi

  # Chỉ chmod khi cần — chmod trên file đang được PathModified watch
  # sẽ emit IN_ATTRIB và trigger lại chính script này (infinite loop)
  [[ "$(stat -c %a "$YAML_FILE")" == "600" ]] || chmod 600 "$YAML_FILE"

  RAW=$(python3 - "$YAML_FILE" <<'PY'
import json, sys
from pathlib import Path
import yaml

data = yaml.safe_load(Path(sys.argv[1]).read_text(encoding="utf-8")) or {}
wlan = data.get("network", {}).get("wifis", {}).get("wlan0", {})
aps  = wlan.get("access-points", {})
if not aps:
    raise SystemExit("No access-points in YAML")

ssid     = next(iter(aps.keys()))
ap_cfg   = aps[ssid] or {}
band     = ap_cfg.get("band", "")
password = ap_cfg.get("password", "")
addrs    = wlan.get("addresses", [])
ip       = addrs[0] if addrs else ""
dhcp4    = wlan.get("dhcp4", True)
routes   = wlan.get("routes", [])
gateway  = routes[0].get("via", "") if routes else ""

print(json.dumps({
    "ssid": ssid, "band": band, "password": password,
    "dhcp4": str(bool(dhcp4)).lower(), "ip": ip, "gateway": gateway,
}))
PY
) || { warn "Parse YAML thất bại — bỏ qua WiFi"; return 0; }

  get_field() { python3 -c "import json,sys; print(json.loads(sys.stdin.read())[\"$1\"])" <<< "$RAW"; }
  SSID=$(get_field ssid)
  BAND=$(get_field band)
  PASSWORD=$(get_field password)
  DHCP=$(get_field dhcp4)
  IP=$(get_field ip)
  GATEWAY=$(get_field gateway)

  [[ -n "$SSID" ]] || { warn "SSID rỗng — bỏ qua WiFi"; return 0; }

  # Gateway fallback: đọc từ routing table, không hardcode
  if [[ -z "$GATEWAY" ]]; then
    GATEWAY=$(ip route show default 2>/dev/null | awk '/default/ {print $3; exit}')
    [[ -n "$GATEWAY" ]] && log "Gateway lấy từ system: $GATEWAY"
  fi

  log "WiFi: SSID='$SSID' BAND='$BAND' DHCP=$DHCP IP='$IP' GW='$GATEWAY'"

  # ── VALIDATE TRƯỚC — chưa đụng vào connections hiện có ─────────────────────
  # turtlebot4-setup cho phép nhập IP không có /prefix → YAML chứa IP trần.
  # nmcli cần dạng CIDR. Tự thêm prefix thay vì fallback DHCP (mất static IP).
  if [[ "$DHCP" != "true" && -n "$IP" ]]; then
    if [[ "$IP" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
      # IP trần, thiếu prefix — ưu tiên: (1) prefix từ wlan0 đang chạy,
      # (2) suy ra từ gateway nếu có, (3) fallback /20 cho subnet UET 10.11.x.x
      CUR_PREFIX=$(ip -4 addr show wlan0 2>/dev/null | awk '/inet /{split($2,a,"/"); print a[2]; exit}')
      if [[ -z "$CUR_PREFIX" && -n "$GATEWAY" ]]; then
        # Gateway 10.11.48.1 → subnet 10.11.x.x/20 — tính prefix từ gateway
        # Đây là heuristic, không phải tính toán chính xác
        case "$GATEWAY" in
          10.11.*) CUR_PREFIX=20 ;;
          192.168.*) CUR_PREFIX=24 ;;
          172.16.*|172.17.*|172.18.*|172.19.*|172.2*|172.3*) CUR_PREFIX=16 ;;
        esac
        [[ -n "$CUR_PREFIX" ]] && log "Suy ra prefix /$CUR_PREFIX từ gateway $GATEWAY"
      fi
      IP="${IP}/${CUR_PREFIX:-20}"
      log "IP thiếu prefix — tự thêm: $IP"
    elif [[ ! "$IP" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}/[0-9]{1,2}$ ]]; then
      # Không phải IP hợp lệ dạng nào cả → DHCP để giữ kết nối
      warn "IP '$IP' không hợp lệ — fallback DHCP để giữ kết nối"
      DHCP="true"
      IP=""
    fi
  fi

  # Lấy SSID thật từ danh sách NM đang có — KHÔNG rescan thủ công
  # (tránh driver spam chanspec fail -52 trên 5GHz khi regulatory chưa đúng)
  sleep 2

  NORM=$(normalize "$SSID")
  REAL_SSID=""
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    [[ "$(normalize "$line")" == "$NORM" ]] && { REAL_SSID="$line"; break; }
  done < <(nmcli -t -f SSID dev wifi list 2>/dev/null | awk 'NF')
  [[ -n "$REAL_SSID" ]] && { log "Real SSID: '$REAL_SSID'"; SSID="$REAL_SSID"; }

  # Build TOÀN BỘ args trước khi xóa — mọi lỗi từ đây trở lên đều vô hại
  ARGS=(type wifi ifname wlan0 con-name "$SSID" ssid "$SSID" connection.autoconnect yes)

  # Band: KHÔNG lock band — để NM/driver tự chọn channel phù hợp regulatory
  # Locking band a (5GHz) gây chanspec fail -52 nếu driver chưa có regulatory đúng
  # YAML vẫn ghi band để tham khảo nhưng script bỏ qua, không truyền vào nmcli
  if [[ -n "$BAND" ]]; then
    log "Band '$BAND' trong YAML — bỏ qua band lock để tránh chanspec fail -52"
  fi

  [[ -n "$PASSWORD" ]] && ARGS+=(wifi-sec.key-mgmt wpa-psk wifi-sec.psk "$PASSWORD")

  if [[ "$DHCP" == "true" ]]; then
    ARGS+=(ipv4.method auto)
  elif [[ -z "$IP" ]]; then
    warn "dhcp4=false nhưng không có IP — fallback DHCP"
    ARGS+=(ipv4.method auto)
  else
    ARGS+=(ipv4.method manual ipv4.addresses "$IP" ipv4.dns "8.8.8.8,8.8.4.4")
    # Gateway chỉ thêm khi có — ipv4.gateway "" làm nmcli lỗi
    [[ -n "$GATEWAY" ]] && ARGS+=(ipv4.gateway "$GATEWAY")
  fi

  # ── ĐIỂM KHÔNG QUAY ĐẦU — xóa cũ và tạo mới liền nhau, window tối thiểu ────
  while IFS=: read -r name type; do
    [[ "$type" == "802-11-wireless" ]] || continue
    log "Xóa connection cũ: $name"
    nmcli connection delete "$name" >/dev/null 2>&1 || true
  done < <(nmcli -t -f NAME,TYPE connection show 2>/dev/null)

  # Dọn file 90-NM-*.yaml do NetworkManager tự sinh
  rm -f /etc/netplan/90-NM-*.yaml 2>/dev/null || true

  log "Tạo connection mới"
  if ! nmcli connection add "${ARGS[@]}" >/dev/null; then
    # Tạo thất bại sau khi đã xóa = robot không có profile WiFi nào.
    # Tạo profile DHCP tối giản để còn đường kết nối lại.
    warn "nmcli connection add thất bại — tạo profile DHCP khẩn cấp"
    nmcli connection add type wifi ifname wlan0 con-name "$SSID" ssid "$SSID" \
      ipv4.method auto connection.autoconnect yes >/dev/null 2>&1 || true
  fi

  nmcli radio wifi off >/dev/null 2>&1 || true
  sleep 1
  nmcli radio wifi on  >/dev/null 2>&1 || true

  # Chờ NM tự scan background — KHÔNG gọi rescan thủ công
  # rescan thủ công làm driver thử toàn bộ 5GHz channel → spam chanspec fail -52
  log "Chờ NM scan thấy SSID (tối đa 20s)..."
  sleep 20

  if ! nmcli connection up "$SSID" >/dev/null 2>&1; then
    warn "connection up thất bại — thử lại sau 5s"
    sleep 5
    nmcli connection up "$SSID" >/dev/null 2>&1 \
      || warn "connection up thất bại lần 2 — autoconnect sẽ xử lý"
  fi

  log "WiFi apply xong."
}

# ═══════════════════════════════════════════════════════════════════════════════
# PHẦN 2 — ROS ENV + DISCOVERY SERVER
# turtlebot4-start source /etc/turtlebot4/setup.bash khi start
# → restart service là đủ để pick up mọi thay đổi
# ═══════════════════════════════════════════════════════════════════════════════
apply_ros_settings() {
  if [[ ! -f "$SETUP_FILE" ]]; then
    warn "Không tìm thấy $SETUP_FILE — bỏ qua ROS settings"
    return 0
  fi

  DISCOVERY_SERVER=$(grep -oP '(?<=ROS_DISCOVERY_SERVER=")[^"]*' "$SETUP_FILE" 2>/dev/null || echo "")

  if [[ -n "$DISCOVERY_SERVER" ]]; then
    log "Discovery server được set: $DISCOVERY_SERVER"
    # Chạy như transient systemd unit — background process thường sẽ bị
    # kill khi oneshot service exit (KillMode=control-group)
    if ! systemctl is-active tb4-discovery.service &>/dev/null; then
      log "Khởi động Fast DDS discovery server (transient unit)"
      systemd-run --unit=tb4-discovery bash "$DISCOVERY_SH" 2>/dev/null \
        || warn "systemd-run thất bại"
    fi
  else
    log "Discovery server rỗng — dừng nếu đang chạy"
    systemctl stop tb4-discovery.service 2>/dev/null || true
  fi

  log "ROS settings apply xong."
}

# ═══════════════════════════════════════════════════════════════════════════════
# PHẦN 3 — RESTART SERVICE + CREATE3 APP
# ═══════════════════════════════════════════════════════════════════════════════
restart_services() {
  if systemctl list-unit-files | grep -q "^turtlebot4.service"; then
    log "Restarting turtlebot4.service"
    systemctl restart turtlebot4.service || warn "restart thất bại"
  fi

  # Create3 đôi khi không tự re-establish DDS session với create3_republisher
  # sau khi graph phía Pi thay đổi (restart service/đổi mạng) → LED COM/BATT
  # tắt, topics có tên nhưng không có data. Restart app Create3 để fix.
  restart_create3_app
}

restart_create3_app() {
  local create3_ip="192.168.186.2"

  # Chỉ restart khi Create3 reachable — không reachable là vấn đề khác
  # (USB/boot), restart-app không giúp gì
  if ! ping -c 1 -W 2 "$create3_ip" >/dev/null 2>&1; then
    warn "Create3 ($create3_ip) không reachable — bỏ qua restart app"
    return 0
  fi

  # Chờ turtlebot4.service ổn định trước khi đá Create3
  sleep 15

  log "Restarting Create3 application"
  # Retry 3 lần cách 10s — ngay sau khi WiFi off/on + restart service,
  # HTTP server của Create3 có thể chưa sẵn sàng dù ping đã thông
  local attempt
  for attempt in 1 2 3; do
    if curl -X POST "http://$create3_ip/api/restart-app" -s -m 10 >/dev/null 2>&1; then
      log "Create3 restart-app OK (lần $attempt) — chờ ~30-60s để app boot lại (nghe chime)"
      return 0
    fi
    [[ "$attempt" -lt 3 ]] && { log "restart-app lần $attempt thất bại — thử lại sau 10s"; sleep 10; }
  done
  warn "Create3 restart-app thất bại sau 3 lần — kiểm tra thủ công: curl -X POST http://$create3_ip/api/restart-app"
}

# ── MAIN ─────────────────────────────────────────────────────────────────────
log "=== bắt đầu ==="
apply_wifi
apply_ros_settings
restart_services
log "=== hoàn tất ==="
# Ghi timestamp cooldown — ngăn trigger loop trong 60s tiếp theo
date +%s > "$COOLDOWN_FILE"
APPLY_SCRIPT

chmod 755 "$SCRIPT_DST"
echo "✓ Installed: $SCRIPT_DST"

# ── Service unit ─────────────────────────────────────────────────────────────
cat > "$SERVICE_FILE" <<'EOF'
[Unit]
Description=Apply all TurtleBot4 settings after turtlebot4-setup saves

[Service]
Type=oneshot
ExecStart=/usr/local/bin/tb4-auto-apply.sh
User=root
# Full cycle (wifi scan + restart turtlebot4 + restart Create3) mất ~2 phút.
# Default 90s sẽ TERM script giữa chừng → có thể chết đúng lúc xóa-chưa-tạo WiFi.
TimeoutStartSec=300
StandardOutput=journal
StandardError=journal
EOF

# ── Path unit ────────────────────────────────────────────────────────────────
cat > "$PATH_FILE" <<'EOF'
[Unit]
Description=Watch TurtleBot4 config files for changes

[Path]
PathModified=/etc/netplan/50-wifis.yaml
PathModified=/etc/turtlebot4/setup.bash
PathModified=/etc/turtlebot4/discovery.sh

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now tb4-auto-apply.path

echo ""
echo "=== Cài đặt hoàn tất ==="
echo "Files được watch:"
echo "  /etc/netplan/50-wifis.yaml"
echo "  /etc/turtlebot4/setup.bash"
echo "  /etc/turtlebot4/discovery.sh"
echo ""
echo "Test:"
echo "  sudo touch /etc/netplan/50-wifis.yaml"
echo "  sleep 5"
echo "  sudo journalctl -u tb4-auto-apply.service -n 50 --no-pager"