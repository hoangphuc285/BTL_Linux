#!/usr/bin/env bash
set -euo pipefail
NS=vpn-demo
DIR="$(cd "$(dirname "$0")/.." && pwd)/manifests"

usage() {
  echo "Dùng: $0 <lệnh>"
  echo "  apply            triển khai từ manifests/web.yaml"
  echo "  status           xem deployment, pod, service"
  echo "  scale <1-5>      đổi số bản sao"
  echo "  update <tag>     rolling update image nginx (ví dụ 1.28-alpine)"
  echo "  history          lịch sử các lần triển khai"
  echo "  rollback         quay về phiên bản trước"
  echo "  page <văn bản>   đổi nội dung trang web (ConfigMap) rồi khởi động lại pod"
  echo "  logs             log của các pod"
  echo "  delete           xóa toàn bộ namespace $NS"
  exit 1
}
wait_ready() { kubectl -n "$NS" rollout status deploy/web --timeout=180s; }

case "${1:-}" in
  apply)   kubectl apply -f "$DIR/web.yaml"; wait_ready ;;
  status)  kubectl -n "$NS" get deploy,pods,svc -o wide ;;
  scale)
    [[ "${2:-}" =~ ^[1-5]$ ]] || { echo "Số bản sao phải từ 1 đến 5."; exit 1; }
    kubectl -n "$NS" scale deploy/web --replicas="$2"; wait_ready ;;
  update)
    [[ "${2:-}" =~ ^[a-zA-Z0-9._-]{1,64}$ ]] || { echo "Tag không hợp lệ."; exit 1; }
    kubectl -n "$NS" set image deploy/web nginx="nginx:$2"
    kubectl -n "$NS" annotate deploy/web kubernetes.io/change-cause="update nginx:$2" --overwrite
    wait_ready ;;
  history)  kubectl -n "$NS" rollout history deploy/web ;;
  rollback) kubectl -n "$NS" rollout undo deploy/web; wait_ready ;;
  page)
    [[ -n "${2:-}" && "$2" != *[\<\>\&\"\'\`\$]* ]] || { echo "Nhập văn bản, không chứa < > & \" ' \` \$"; exit 1; }
    kubectl -n "$NS" create configmap web-content --from-literal=index.html="<h1>$2</h1>" --dry-run=client -o yaml | kubectl apply -f -
    kubectl -n "$NS" rollout restart deploy/web; wait_ready ;;
  logs)    kubectl -n "$NS" logs -l app=web --prefix --tail=5 ;;
  delete)  kubectl delete namespace "$NS" ;;
  *) usage ;;
esac
