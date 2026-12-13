<<<<<<< HEAD
# Thiết kế và Triển khai Mạng WireGuard VPN An toàn với Cấu hình Tự động trên Ubuntu Linux

![OS](https://img.shields.io/badge/OS-Ubuntu%2026.04.1%20LTS-E95420?logo=ubuntu&logoColor=white)
![VPN](https://img.shields.io/badge/VPN-WireGuard-88171A?logo=wireguard&logoColor=white)
![Automation](https://img.shields.io/badge/Automation-Bash%20Shell%20(12%20Scripts)-4EAA25?logo=gnu-bash&logoColor=white)
![OpenSource](https://img.shields.io/badge/Custom%20Build-wireguard--tools%20(a58888d)-blue)

Kho mã nguồn và tài liệu thực hành Bài tập lớn môn Hệ điều hành Linux / Quản trị mạng. Dự án xây dựng hạ tầng mạng riêng ảo (VPN) sử dụng **WireGuard** trên nền tảng **Ubuntu 26.04.1 LTS**, tích hợp bộ công cụ tự động hóa bằng **Shell Script**, dịch vụ **DNS nội bộ (`dnsmasq`)**, **cứng hóa bảo mật (SSH & UFW)**, và **tùy biến/biên dịch lại mã nguồn mở `wireguard-tools`**.
=======
# Secure WireGuard VPN Network with Automated Configuration on Ubuntu Linux

Bài tập lớn: **Thiết kế và triển khai mạng WireGuard VPN an toàn với cấu hình tự động trên Ubuntu Linux**.
Môi trường: Ubuntu 26.04.1 LTS chạy trên VirtualBox.
>>>>>>> 20d1dfe (Add k3s deployment scripts and manifests; rewrite README)

## 1. Giới thiệu

<<<<<<< HEAD
## 1. Tiến độ thực hiện dự án

### Đã hoàn thành
- [x] **Giai đoạn 0 – Chuẩn bị môi trường Lab:** Triển khai 3 máy ảo Ubuntu 26.04.1 LTS trên VirtualBox (2 card mạng NAT + Host-only), cấu hình Netplan IP tĩnh, cấp lại `machine-id` và SSH host keys riêng biệt.
- [x] **Giai đoạn 1 – Triển khai WireGuard & Tự động hóa:** Dựng VPN Server và 2 Client; phát triển bộ script quản lý vòng đời client (`add_client.sh`, `remove_client.sh`), đổi tham số động không ngắt kết nối qua `wg syncconf` (`set_param.sh`, `client_tunnel.sh`).
- [x] **Giai đoạn 2 – Định tuyến, NAT & Cứng hóa bảo mật:**
  - Hỗ trợ song song **Split-tunnel** và **Full-tunnel** kèm NAT Masquerade ra Internet.
  - Thiết lập tường lửa **UFW** mặc định chặn (`deny incoming/routed`), chỉ mở các luồng hợp lệ.
  - Triển khai **DNS nội bộ (`dnsmasq`)** cho miền `vpn.lan` trên giao diện `10.8.0.1` với script quản trị riêng (`dns_manage.sh`).
  - **Cứng hóa SSH** (`10-hardening.conf`): chỉ xác thực bằng khóa Ed25519, vô hiệu hóa đăng nhập `root` và mật khẩu, xử lý tự động `ssh.socket` khi đổi cổng.
- [x] **Giai đoạn 3 – Tùy biến & Biên dịch mã nguồn mở (`wireguard-tools`):**
  - Tải mã nguồn gốc (commit `ba8556c`), sửa đổi hàm hiển thị trạng thái bắt tay trong `show.c` (thêm nhãn màu `[ACTIVE]` / `[STALE]` theo ngưỡng 180 giây) và chuỗi phiên bản trong `wg.c`.
  - Biên dịch, cài đặt độc lập vào `/usr/local/bin/wg` thông qua script `build_wg_tools.sh` và xuất bản vá `.patch`.
- [x] **Quản lý phiên bản & Bảo mật kho mã:** Cấu hình `.gitignore` loại trừ tuyệt đối khóa riêng và tệp nhạy cảm; lưu các mốc Snapshot VirtualBox (`06-opensource-wg`).

### Đang thực hiện & Kế hoạch tiếp theo
- [ ] **Hoàn thiện kiểm thử bổ sung:** Xác nhận kiểm thử chống rò rỉ IPv6 khi bật Full-tunnel (`TC18`) và chuyển đổi qua lại chế độ tunnel trên client (`TC19`).
- [ ] **Giai đoạn 4 – Ảo hóa & Container/Cloud:** Triển khai cụm Kubernetes nhẹ (`k3s` hoặc `MicroK8s`), chạy dịch vụ dạng Pod, thực hiện scale và rolling update.
- [ ] **Mở rộng dịch vụ Server:** Bổ sung dịch vụ nội bộ (ví dụ Nginx Web Server chỉ truy cập qua VPN) theo yêu cầu chốt của giảng viên.

---

## 2. Kiến trúc mạng Lab

Hệ thống gồm 3 máy ảo chạy trên VirtualBox, kết nối qua mạng nội bộ Host-only (`192.168.56.0/24`) và tạo đường hầm VPN trên dải `10.8.0.0/24`:

| Máy ảo | Hostname | IP Host-only (`enp0s8`) | IP VPN (`wg0`) | Vai trò |
| :--- | :--- | :--- | :--- | :--- |
| **VM 1** | `wg-server` | `192.168.56.10` | `10.8.0.1/24` | WireGuard Server, NAT Gateway, UFW, DNS (`dnsmasq`), SSH |
| **VM 2** | `wg-client1` | `192.168.56.11` | `10.8.0.2/32` | Client cấu hình ban đầu, kiểm thử chuyển đổi Split / Full-tunnel |
| **VM 3** | `wg-client2` | `192.168.56.12` | `10.8.0.3/32` | Client cấp phát tự động 100% bằng script & kiểm thử trạng thái `[STALE]` |

> **Lưu ý hạ tầng:** Cả 3 VM đều có card NAT (`enp0s3`) dùng chung IP `10.0.2.15` để truy cập Internet, do đó `Endpoint` kết nối VPN được định tuyến qua card Host-only `192.168.56.10:51820`.
=======
Dự án dựng một mạng riêng ảo (VPN) bằng WireGuard gồm 1 server và nhiều client, kèm bộ script shell tự động hóa việc cài đặt, quản lý client, đổi tham số cấu hình và kiểm tra trạng thái. Trên nền VPN, dự án triển khai thêm:

- Firewall UFW (mặc định chặn) và NAT cho chế độ full-tunnel.
- DNS nội bộ bằng dnsmasq (miền `vpn.lan`).
- Cứng hóa SSH (chỉ dùng khóa, cấm root, giới hạn thử mật khẩu).
- Sửa 2 hàm của mã nguồn mở `wireguard-tools` và biên dịch lại.
- Kubernetes nhẹ (k3s) chạy một dịch vụ Nginx, truy cập được qua VPN.

## 2. Kiến trúc
>>>>>>> 20d1dfe (Add k3s deployment scripts and manifests; rewrite README)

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

<<<<<<< HEAD
## 3. Cấu trúc kho lưu trữ

```text
BTL_Linux/
├── cloud/                  # Tài nguyên triển khai Kubernetes/k3s (Giai đoạn 4)
├── configs/                # Tệp cấu hình mẫu đã lược bỏ khóa bí mật
│   └── wg0-server.conf.template
├── docs/             File .patch của wireguard-tools (báo cáo và ảnh minh chứng bổ sung sau)
│   └── 0001-wg-show-add-ACTIVE-STALE-handshake-label-custom-vers.patch
├── opensource/             # Thư mục chứa mã nguồn wireguard-tools cục bộ (bị loại trừ bởi .gitignore)
├── scripts/                # Bộ 12 kịch bản Shell tự động hóa quản trị hệ thống
│   ├── common.sh           # Thư viện hàm dùng chung (backup, wg syncconf, ghi server.env)
│   ├── install_wg.sh       # Cài đặt và khởi tạo WireGuard Server (idempotent)
│   ├── add_client.sh       # Tạo client mới (sinh khóa, PSK, IP tự động, file .conf & mã QR)
│   ├── remove_client.sh    # Thu hồi quyền truy cập và xóa peer an toàn
│   ├── set_param.sh        # Thay đổi động Port, MTU, Endpoint, DNS trên Server
│   ├── client_tunnel.sh    # Chuyển đổi chế độ Split-tunnel <-> Full-tunnel cho Client
│   ├── status_check.sh     # Giám sát tổng thể dịch vụ, IP forwarding, cổng UDP và các Peer
│   ├── harden_firewall.sh  # Thiết lập quy tắc tường lửa UFW mặc định chặn
│   ├── install_dns.sh      # Cài đặt và cấu hình dnsmasq nội bộ (vpn.lan)
│   ├── dns_manage.sh       # Quản lý bản ghi DNS cục bộ, forwarder và cache
│   ├── ssh_param.sh        # Cứng hóa SSH và thay đổi cổng SSH an toàn (hỗ trợ ssh.socket)
│   └── build_wg_tools.sh   # Tự động tải, biên dịch, cài đặt, gỡ và xác minh wireguard-tools
├── .gitignore              # Quy tắc chặn tệp khóa (*.key), cấu hình thật (wg0.conf) và mã nguồn ngoài
└── README.md
```

---

## 4. Hướng dẫn sử dụng bộ Script tự động hóa

Cấp quyền thực thi cho toàn bộ script trong thư mục `scripts/`:

```bash
cd ~/wg-project/scripts
chmod +x *.sh
```

### Các lệnh vận hành thường dùng

```bash
# 1. Cài đặt WireGuard Server & Cứng hóa Firewall
sudo ./install_wg.sh
sudo ./harden_firewall.sh

# 2. Quản lý Client VPN
sudo ./add_client.sh client2          # Tạo cấu hình + mã QR cho client2
sudo ./remove_client.sh client2       # Xóa client2 và tự động backup wg0.conf

# 3. Thay đổi tham số động (không ngắt kết nối các client đang chạy)
sudo ./set_param.sh mtu 1380
sudo ./set_param.sh port 51820

# 4. Quản trị dịch vụ DNS nội bộ (miền vpn.lan)
sudo ./install_dns.sh
sudo ./dns_manage.sh add web 10.8.0.1 # Tạo bản ghi web.vpn.lan -> 10.8.0.1
sudo ./dns_manage.sh list

# 5. Cứng hóa SSH & Kiểm tra trạng thái tổng thể
sudo ./ssh_param.sh show
sudo ./status_check.sh
```

---

## 5. Tùy biến & Biên dịch mã nguồn mở (`wireguard-tools`)

Dự án thực hiện nghiên cứu quy trình biên dịch C (`gcc` $\rightarrow$ file đối tượng `.o` $\rightarrow$ liên kết `wg`) từ kho gốc `git.zx2c4.com/wireguard-tools` (mốc commit `ba8556c`) và phát triển nhánh tùy chỉnh `custom-wg` (commit `a58888d`):

1. **Cải tiến hiển thị trạng thái kết nối (`src/show.c`):** Tính toán thời gian từ lần bắt tay gần nhất (`time(NULL) - peer->last_handshake_time.tv_sec`). Nếu vượt quá ngưỡng **180 giây** (`HANDSHAKE_STALE_SECONDS`), lệnh `wg show` hiển thị cảnh báo **`[STALE]`** (màu đỏ); ngược lại hiển thị **`[ACTIVE]`** (màu xanh).
2. **Định danh phiên bản (`src/wg.c`):** Bổ sung chuỗi `(custom build)` vào kết quả của `wg --version`.

### Quy trình biên dịch và đối chiếu toàn vẹn

```bash
cd ~/wg-project/scripts
./build_wg_tools.sh fetch     # Tải mã nguồn gốc
./build_wg_tools.sh build     # Biên dịch trong subshell (giữ đúng ngữ cảnh Git cho Makefile)
./build_wg_tools.sh install   # Cài đặt vào /usr/local/bin/wg (không ghi đè bản hệ thống)
hash -r                       # Làm mới bộ nhớ đệm đường dẫn của Bash
./build_wg_tools.sh verify    # Kiểm tra phiên bản và mã băm SHA-256
```

| Tiêu chí đối chiếu | Bản gốc hệ thống (`/usr/bin/wg`) | Bản biên dịch tùy chỉnh (`/usr/local/bin/wg`) |
| :--- | :--- | :--- |
| **Phiên bản (`--version`)** | `v1.0.20250521` | `v1.0.20260223-10-ga58888d-dirty (custom build)` |
| **Mã băm SHA-256** | `8f29ae52...95efcd4` | `8d552360...8a1f019` |
| **Đầu ra `wg show`** | Chỉ hiển thị thời gian handshake | Hiển thị kèm nhãn **`[ACTIVE]`** hoặc **`[STALE]`** |
| **Bản vá lưu trữ** | — | `docs/0001-wg-show-add-ACTIVE-STALE-handshake-label-custom-vers.patch` |

---

## 6. Bảo mật & Giải quyết sự cố kỹ thuật tiêu biểu

* **Bảo vệ thông tin nhạy cảm:** Toàn bộ khóa riêng (`*.key`), cấu hình máy chủ (`wg0.conf`), thư mục khóa khách (`clients/`), biến môi trường (`server.env`) và tệp sao lưu (`*.bak.*`) đều được loại trừ qua `.gitignore` và kiểm tra lịch sử Git sạch 100%.
* **Xử lý vòng lặp khởi động `systemd` giữa `dnsmasq` và `wg-quick@wg0`:** Loại bỏ drop-in phụ thuộc cứng gây deadlock với `nss-lookup.target`, chuyển sang sử dụng tham số `bind-dynamic` trong cấu hình `dnsmasq` để dịch vụ tự động lắng nghe trên `10.8.0.1` ngay khi giao diện `wg0` sẵn sàng sau reboot.
* **Khắc phục lỗi mất mã commit khi gọi `make -C`:** Chạy lệnh biên dịch bên trong subshell `(cd "$SRC_DIR/src" && make ...)` trong `build_wg_tools.sh` để biến `$(PWD)` của `Makefile` trỏ đúng vào kho `.git` của `wireguard-tools`.
=======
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
>>>>>>> 20d1dfe (Add k3s deployment scripts and manifests; rewrite README)
