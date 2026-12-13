# Secure WireGuard VPN Network with Automated Configuration on Ubuntu Linux

Bài tập lớn: **Thiết kế và triển khai mạng WireGuard VPN an toàn với cấu hình tự động trên Ubuntu Linux**.
Môi trường: Ubuntu 26.04.1 LTS chạy trên VirtualBox.

## 1. Giới thiệu

Dự án dựng một mạng riêng ảo (VPN) bằng WireGuard gồm 1 server và nhiều client, kèm bộ script shell tự động hóa việc cài đặt, quản lý client, đổi tham số cấu hình và kiểm tra trạng thái. Trên nền VPN, dự án triển khai thêm:

- Firewall UFW (mặc định chặn) và NAT cho chế độ full-tunnel.
- DNS nội bộ bằng dnsmasq (miền `vpn.lan`).
- Cứng hóa SSH (chỉ dùng khóa, cấm root, giới hạn thử mật khẩu).
- Sửa 2 hàm của mã nguồn mở `wireguard-tools` và biên dịch lại.
- Kubernetes nhẹ (k3s) chạy một dịch vụ Nginx, truy cập được qua VPN.

## 2. Kiến trúc

```
                      Internet
                         |
              (NAT VirtualBox, enp0s3)
                         |
  +--------------------------------------------+
  | wg-server   192.168.56.10   VPN 10.8.0.1   |
  | WireGuard, NAT, UFW, dnsmasq, SSH          |
  +----------------------+---------------------+
                         |
        Đường hầm WireGuard 10.8.0.0/24 (UDP 51820)
        +----------------+----------------+
        |                |                |
   wg-client1       wg-client2        k8s-node (k3s)
   10.8.0.2         10.8.0.3          10.8.0.4
   .56.11           .56.12            .56.20

   Mạng lab (host-only): 192.168.56.0/24
```

| Máy | Hostname | IP lab | IP VPN | Vai trò |
|---|---|---|---|---|
| VM 1 | `wg-server` | 192.168.56.10 | 10.8.0.1 | WireGuard server, NAT, UFW, DNS, SSH |
| VM 2 | `wg-client1` | 192.168.56.11 | 10.8.0.2 | Client |
| VM 3 | `wg-client2` | 192.168.56.12 | 10.8.0.3 | Client |
| VM 4 | `k8s-node` | 192.168.56.20 | 10.8.0.4 | Client VPN và node Kubernetes (k3s) |

Mỗi VM có 2 card mạng: Adapter 1 là NAT (ra Internet, `enp0s3`), Adapter 2 là Host-only (mạng lab, `enp0s8`).
Cả bốn máy đều có địa chỉ `10.0.2.15` trên card NAT, vì vậy `Endpoint` của client phải dùng IP host-only `192.168.56.10`.

## 3. Cấu trúc thư mục

```
wg-project/
├── scripts/          Script cho server WireGuard, DNS, SSH, firewall, biên dịch wireguard-tools
├── cloud/
│   ├── scripts/      install_k3s.sh, k8s_manage.sh (chạy trên k8s-node)
│   └── manifests/    web.yaml (Namespace, ConfigMap, Deployment, Service)
├── configs/          Cấu hình mẫu (đã loại bỏ khóa)
├── docs/             File .patch của wireguard-tools (báo cáo và ảnh minh chứng bổ sung sau)
└── opensource/       Mã nguồn wireguard-tools (không đưa vào Git)
```

## 4. Đối chiếu yêu cầu đề bài

| Yêu cầu | Nội dung đã làm | Vị trí |
|---|---|---|
| 1. Tham khảo server-world, viết script cấu hình tự động, sửa tham số bằng shell | WireGuard, DNS, SSH, firewall | `scripts/` |
| 2 và 5. Mã nguồn mở, sửa hàm, biên dịch lại | `wireguard-tools`: thêm nhãn `[ACTIVE]`/`[STALE]` cho handshake và chuỗi `(custom build)` | `scripts/build_wg_tools.sh`, `docs/*.patch` |
| 3. Ảo hóa, cloud/container | k3s trên VM riêng, chạy Nginx, scale, rolling update, rollback | `cloud/` |
| 4. Nghiên cứu dịch vụ server, script đổi tham số | dnsmasq (`dns_manage.sh`), SSH (`ssh_param.sh`), WireGuard (`set_param.sh`) | `scripts/` |

## 5. Hướng dẫn sử dụng

Tất cả lệnh dưới đây chạy trên máy được ghi chú, có `sudo` khi cần. Hãy chụp snapshot VM trước mỗi bước lớn.

### 5.1. WireGuard server (trên `wg-server`)

```bash
cd scripts
sudo ./install_wg.sh                    # cài đặt, bật IP forwarding, tạo wg0, mở cổng UFW (chạy lại an toàn)
sudo ./add_client.sh client1            # tạo client, tự cấp IP trống; file .conf nằm trong /etc/wireguard/clients/client1/
sudo ./remove_client.sh client1         # xóa client
sudo ./status_check.sh                  # dịch vụ, IP forward, cổng nghe, trạng thái peer
```

Chép file `.conf` của client sang máy client thành `/etc/wireguard/wg0.conf` (quyền `600`), rồi:

```bash
sudo systemctl enable --now wg-quick@wg0
```

### 5.2. Đổi tham số cấu hình

```bash
sudo ./set_param.sh port 51821          # cổng WireGuard (1024 đến 65535)
sudo ./set_param.sh mtu 1380            # MTU (1280 đến 1500)
sudo ./set_param.sh endpoint <ip>       # Endpoint cho client tạo MỚI
sudo ./set_param.sh dns 10.8.0.1        # DNS cho client tạo MỚI
sudo ./set_param.sh tunnel full         # full-tunnel (hoặc split) cho client tạo MỚI
```

Trên client đã có sẵn, chuyển chế độ bằng `client_tunnel.sh <full|split>`.

### 5.3. Firewall

```bash
sudo ./harden_firewall.sh               # đặt lại UFW: chặn mặc định; mở SSH (từ mạng lab), 51820/udp và các tuyến wg0
```

Biến môi trường `MGMT_NET` (mặc định `192.168.56.0/24`) quy định mạng được phép SSH.

### 5.4. DNS nội bộ (dnsmasq)

```bash
sudo ./install_dns.sh                   # dnsmasq nghe trên 10.8.0.1, miền vpn.lan
sudo ./dns_manage.sh add nas 10.8.0.50  # thêm bản ghi nas.vpn.lan
sudo ./dns_manage.sh del nas
sudo ./dns_manage.sh forwarder 1.1.1.1  # đổi DNS chuyển tiếp
sudo ./dns_manage.sh list
sudo ./dns_manage.sh cache 500
```

### 5.5. Cứng hóa SSH

Tạo khóa trên máy thật và cài vào server (`ssh-keygen -t ed25519`, `ssh-copy-id ...`), thử đăng nhập bằng khóa trong một phiên mới, rồi mới tắt mật khẩu.

```bash
sudo ./ssh_param.sh init                # cấm root, MaxAuthTries 3, LoginGraceTime 30, tắt X11
sudo ./ssh_param.sh password no         # chỉ đăng nhập bằng khóa (từ chối nếu chưa có authorized_keys)
sudo ./ssh_param.sh port 2222           # đổi cổng (xử lý cả ssh.socket và cập nhật UFW)
sudo ./ssh_param.sh show
```

### 5.6. Sửa và biên dịch lại wireguard-tools

```bash
./build_wg_tools.sh deps                # cài trình biên dịch
./build_wg_tools.sh fetch               # tải mã nguồn vào opensource/wireguard-tools
./build_wg_tools.sh build               # biên dịch (CC rồi LD)
./build_wg_tools.sh install             # cài bản wg vào /usr/local/bin, không đè bản hệ thống
./build_wg_tools.sh verify              # so sánh sha256, kiểm tra thứ tự wg trong PATH
./build_wg_tools.sh uninstall           # quay về bản hệ thống
```

Áp dụng bản vá có sẵn (chạy từ thư mục gốc repo, sau khi đã `fetch`): `git -C opensource/wireguard-tools am "$PWD"/docs/0001-*.patch`. Sau khi cài hoặc gỡ cần chạy `hash -r`.
Bản vá thêm nhãn `[ACTIVE]` hoặc `[STALE]` (ngưỡng 180 giây) cạnh dòng `latest handshake` trong `wg show`.

### 5.7. Kubernetes (k3s) trên `k8s-node`

```bash
cd cloud/scripts
./install_k3s.sh preflight              # kiểm tra RAM, swap, mạng
./install_k3s.sh fetch                  # tải script cài k3s về /tmp để đọc trước khi chạy
sudo ./install_k3s.sh install           # cài k3s (tắt traefik, dùng IP host-only)
./install_k3s.sh kubeconfig && source ~/.bashrc
./install_k3s.sh status

./k8s_manage.sh apply                   # triển khai Nginx (namespace vpn-demo), NodePort 30080
./k8s_manage.sh scale 4                 # đổi số bản sao
./k8s_manage.sh update 1.28-alpine      # rolling update image
./k8s_manage.sh history
./k8s_manage.sh rollback
./k8s_manage.sh page "Xin chao"         # đổi nội dung trang (ConfigMap) rồi khởi động lại pod
./k8s_manage.sh delete
```

Truy cập từ client qua VPN: `curl http://10.8.0.4:30080` hoặc `curl http://k8s.vpn.lan:30080`
(bản ghi tạo bằng `sudo ./dns_manage.sh add k8s 10.8.0.4` trên server).

Để NodePort chỉ mở trên địa chỉ VPN, thêm vào `/etc/rancher/k3s/config.yaml` rồi `sudo systemctl restart k3s`:

```yaml
kube-proxy-arg:
  - "nodeport-addresses=10.8.0.4/32"
```

## 6. Danh sách script

| Script | Chạy trên | Chức năng |
|---|---|---|
| `common.sh` | server | Biến và hàm dùng chung (backup, nạp lại bằng `wg syncconf`, ghi `server.env`) |
| `install_wg.sh` | server | Cài đặt và dựng WireGuard server |
| `add_client.sh`, `remove_client.sh` | server | Thêm và xóa client |
| `set_param.sh` | server | Đổi cổng, MTU, endpoint, DNS, chế độ tunnel |
| `status_check.sh` | server | Kiểm tra trạng thái |
| `client_tunnel.sh` | client | Chuyển client giữa full-tunnel và split-tunnel |
| `harden_firewall.sh` | server | Thiết lập UFW |
| `install_dns.sh`, `dns_manage.sh` | server | Cài đặt và quản lý DNS nội bộ |
| `ssh_param.sh` | server | Cứng hóa và đổi tham số SSH |
| `build_wg_tools.sh` | server | Tải, biên dịch, cài, gỡ, kiểm tra wireguard-tools |
| `cloud/scripts/install_k3s.sh` | k8s-node | Cài và kiểm tra k3s |
| `cloud/scripts/k8s_manage.sh` | k8s-node | Triển khai và quản lý dịch vụ Nginx trên k3s |

Nguyên tắc chung của các script: có kiểm tra quyền root và đầu vào, tạo bản sao lưu `.bak.<thời gian>` trước khi sửa cấu hình, kiểm tra cú pháp (`sshd -t`, `dnsmasq --test`) trước khi áp dụng và tự khôi phục khi lỗi, có thể chạy lại nhiều lần (idempotent).

## 7. Bảo mật

- Khóa riêng và file cấu hình chứa khóa có quyền `600`, thư mục `/etc/wireguard` thuộc root.
- Mỗi client có thêm preshared key.
- **Không commit** khóa, `wg0.conf`, thư mục `clients/`, `server.env`, file `*.bak.*` (đã có trong `.gitignore`). Trước khi commit, chạy `git status --short` để soát.
- UFW mặc định chặn incoming và routed; DNS chỉ mở trên giao diện `wg0`; SSH chỉ cho phép từ mạng lab và có giới hạn tần suất.
- Trong VirtualBox, IP công cộng không đổi khi bật VPN (mọi VM ra Internet qua NAT của máy thật), nên bằng chứng full-tunnel là bảng định tuyến (`ip route get`), `tracepath` và `tcpdump`.

## 8. Lưu ý khi vận hành

- dnsmasq dùng `bind-dynamic` thay vì ràng buộc thứ tự với `wg-quick@wg0`. Cách dùng drop-in systemd (`After`/`Requires`) từng gây vòng lặp thứ tự khởi động với `nss-lookup.target`, khiến WireGuard không tự chạy sau reboot.
- MTU nên đồng bộ giữa server và client.
- Nhãn `[STALE]` chỉ đáng tin khi peer có `PersistentKeepalive`; peer chưa từng handshake không có nhãn.
- Nếu VM có RAM thấp, tắt bớt client khi chạy Kubernetes (k3s cần khoảng 2 GB trở lên).

## 9. Tác giả và giấy phép

- Sinh viên thực hiện: (điền họ tên, MSSV, lớp)
- Giảng viên: (điền)
- Mã nguồn `wireguard-tools` thuộc dự án WireGuard, giấy phép GPLv2; bản vá trong `docs/` kế thừa giấy phép này.
