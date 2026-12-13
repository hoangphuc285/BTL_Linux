#!/usr/bin/env bash
set -euo pipefail

NODE_IP="${NODE_IP:-192.168.56.20}"
VPN_IP="${VPN_IP:-10.8.0.4}"
LAB_IF="${LAB_IF:-enp0s8}"
SAN_NAME="${SAN_NAME:-k8s.vpn.lan}"
INSTALLER=/tmp/k3s-install.sh

usage() { echo "Dùng: $0 <preflight|fetch|install|kubeconfig|status|uninstall>"; exit 1; }
need_root() { [[ $EUID -eq 0 ]] || { echo "Hãy chạy bằng sudo."; exit 1; }; }

case "${1:-}" in
  preflight)
    echo "RAM khả dụng : $(free -m | awk '/Mem:/{print $7}') MB (nên từ 1500 MB)"
    echo "Số dòng swap : $(swapon --show --noheadings | wc -l) (phải là 0)"
    echo "IP card $LAB_IF: $(ip -br a show "$LAB_IF" | awk '{print $3}')"
    echo "Ra Internet qua: $(ip route get 1.1.1.1 | awk '{for(i=1;i<=NF;i++) if($i=="dev") print $(i+1)}')"
    curl -sI --max-time 10 https://get.k3s.io | head -1 || echo "Không truy cập được get.k3s.io"
    echo "UFW          : $(sudo ufw status 2>/dev/null | head -1 || echo không có)" ;;
  fetch)
    curl -sfL https://get.k3s.io -o "$INSTALLER"
    sha256sum "$INSTALLER"; wc -l "$INSTALLER"
    echo "Hãy đọc nhanh: less $INSTALLER (thoát bằng q), rồi chạy: sudo $0 install" ;;
  install)
    need_root
    [[ -f "$INSTALLER" ]] || { echo "Chưa có $INSTALLER, chạy '$0 fetch' trước."; exit 1; }
    INSTALL_K3S_EXEC="server --node-ip $NODE_IP --advertise-address $NODE_IP --flannel-iface $LAB_IF --tls-san $VPN_IP --tls-san $SAN_NAME --disable traefik" sh "$INSTALLER"
    k3s --version ;;
  kubeconfig)
    mkdir -p "$HOME/.kube"
    sudo cp /etc/rancher/k3s/k3s.yaml "$HOME/.kube/config"
    sudo chown "$USER":"$USER" "$HOME/.kube/config"; chmod 600 "$HOME/.kube/config"
    grep -q 'KUBECONFIG=' "$HOME/.bashrc" || echo 'export KUBECONFIG=$HOME/.kube/config' >> "$HOME/.bashrc"
    echo "Xong. Chạy: source ~/.bashrc" ;;
  status)
    echo "Dịch vụ k3s: $(systemctl is-active k3s)"
    kubectl get nodes -o wide
    kubectl get pods -A
    free -h | head -2 ;;
  uninstall)
    need_root; /usr/local/bin/k3s-uninstall.sh ;;
  *) usage ;;
esac
