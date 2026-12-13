#!/usr/bin/env bash
[[ $EUID -eq 0 ]] || { echo "Hãy chạy bằng sudo."; exit 1; }
CONF=/etc/wireguard/wg0.conf
case "${1:-}" in
  full)  A="0.0.0.0/0, ::/0" ;;
  split) A="10.8.0.0/24" ;;
  *) echo "Dùng: $0 <full|split>"; exit 1 ;;
esac
cp -a "$CONF" "$CONF.bak.$(date +%Y%m%d-%H%M%S)"
sed -i "s|^AllowedIPs = .*|AllowedIPs = $A|" "$CONF"
systemctl restart wg-quick@wg0
echo "Chế độ: $1"; ip route get 1.1.1.1 | head -1
