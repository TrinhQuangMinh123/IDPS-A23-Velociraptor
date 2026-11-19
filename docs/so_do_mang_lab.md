# Sơ đồ mạng lab Velolab (A23, nhóm 3)

- Toàn bộ lab chạy trên VMware Workstation của một laptop, Velociraptor v0.77.3, domain AD `velolab.local`.
- Đây là mạng đã dùng cho KS1–KS5 (chạy ngày 2026-11-17) và các KB trước đó.
- Nguồn đúng nếu có lệch: `docs/design.md` §1 và `infra/lab.env`.

## 1. Năm vùng mạng

- **WAN** (VMnet8, NAT của VMware, dải `10.81.11.x`): Kali, card WAN của FW01, đường ra internet.
- **USER** `10.10.10.0/24`: máy trạm nhân viên.
- **SERVER** `10.10.20.0/24`: máy chủ nội bộ.
- **DMZ** `10.10.30.0/24`: máy chủ công khai ra ngoài.
- **SOC** `10.10.99.0/24`: máy của đội giám sát.
- Bốn vùng trong là LAN segment `velolab-*`: IP tĩnh, không DHCP, gateway `.1` là FW01, mọi luồng giữa các vùng đều phải đi qua FW01.
- Máy cùng một vùng (ví dụ WIN-01 và WIN-02) nói chuyện trực tiếp với nhau, FW01 không lọc luồng này.

## 2. Từng máy

### FW01: tường lửa, router (5 card)
- Debian 13, IP `.1` ở cả 4 vùng trong, WAN `10.81.11.130`.
- nftables: tách vùng, DNAT `WAN:80 -> WEB01:80`, chặn egress, log gói bị drop với prefix `VELOLAB-`.
- chrony: nguồn giờ NTP chung cho cả lab, để mốc thời gian của các máy so được với nhau.
- Không cài client VR; KS4 thu dữ liệu của FW01 bằng offline collector.

### VR-SRV `10.10.99.10` (SOC): server Velociraptor
- Ubuntu 24.04.
- Cổng `8000`: nhận kết nối của mọi client. Cổng `8889`: GUI, chỉ mở trong SOC (từ laptop xem qua đường hầm SSH, `./infra/t11_vr_server.sh gui`).
- Gửi cảnh báo ra Discord qua webhook (`443` ra internet).

### DC01 `10.10.20.10` (SERVER): domain controller
- Windows Server 2022 Core, AD DS + DNS, Sysmon, client VR, label `Windows-DC`.
- KS1: mục tiêu bị nhảy ngang từ WIN-01, chứa thư mục mồi `C:\Velolab\share` (200 file).

### DB01 `10.10.20.20` (SERVER): database
- Ubuntu 24.04, MariaDB, client VR, label `Linux-DB`.
- Chỉ nhận `3306` từ WEB01; KS5 là đích bị lan tới từ web shell.

### WIN-01 `10.10.10.11` (USER): máy nạn nhân
- Windows 10 Pro, join domain, Sysmon, client VR, label `Windows-User`.
- Máy bị tấn công trong mọi kịch bản Windows (KS1 điểm vào, KS3 bị cài 5 mục ẩn, KS4 bị thu pháp chứng).

### WIN-02 `10.10.10.12` (USER): máy đối chứng sạch
- Nhân bản từ WIN-01, cùng label nên nhận cùng luật giám sát.
- Giữ sạch: hunt nào cũng phải ra "WIN-01 có, WIN-02 không"; KS3 dùng làm máy chuẩn để lọc stacking.

### WEB01 `10.10.30.10` (DMZ): web server công khai
- Ubuntu 24.04, Apache + PHP + DVWA, auditd, client VR, label `Linux-Web`.
- Bên ngoài vào qua DNAT của FW01; KS2 (thư viện giả + IOC) và KS5 (web shell) đều nhắm vào đây.

### Kali `10.81.11.50` (WAN): kẻ tấn công bên ngoài
- IP do DHCP VMnet8 cấp, không thuộc 4 vùng trong, không cài client VR.
- Gửi request thăm dò (KS2), upload web shell (KS5), đóng vai C2 giả (KB10).

### Laptop host / WSL: máy điều khiển
- Chạy các script `infra/*.sh`; SSH vào FW01 rồi nhảy vào các máy Linux; điều khiển máy Windows qua VMware Tools (`vmrun`).
- Không nằm trong sơ đồ tấn công, chỉ là bàn điều khiển của nhóm.

## 3. Luồng được phép qua FW01

- USER, SERVER, DMZ -> `VR-SRV:8000`: client giữ kết nối thường trực, chờ server giao việc.
- USER -> DC01: DNS, Kerberos, LDAP, SMB `445`, RPC `135` + dải động (đủ cho đăng nhập domain, và cũng là đường WMI nhảy ngang ở KS1).
- USER -> WAN: chỉ `80`, `443` (cổng khác như `4444` bị chặn, KB10 dựa vào đây).
- WAN `:80` -> DNAT -> `WEB01:80`: không SNAT nên `access.log` giữ IP thật của Kali.
- WEB01 -> `DB01:3306`: DMZ không đi được tới đâu khác trong mạng nội bộ, không ra internet.
- VR-SRV -> internet `443` (Discord), `80`/`53` (apt, DNS); DC01 -> WAN `53` (chuyển tiếp DNS).
- Mọi máy -> FW01 UDP `123` (NTP).
- Còn lại: drop và ghi log. Forward không mở ICMP nên đừng dùng `ping`, kiểm bằng `Test-NetConnection <IP> -Port <cổng>` hoặc `nc -zv -w 3 <IP> <cổng>`.

## 4. Máy nào bật cho kịch bản nào

- **Buổi A, Windows** (KS3 -> KS1 -> KS4, ~10,5 GB RAM): FW01, VR-SRV, DC01, WIN-01, WIN-02.
- **Buổi B, Linux** (KS2, KS5, ~12 GB RAM): FW01, VR-SRV, WEB01, DB01, Kali; tắt 3 máy Windows.
- Máy luôn phải bật: FW01 (không có nó thì client không tới được server) và VR-SRV.

## 5. Chuỗi quan hệ trong từng kịch bản

- **KS1**: WIN-01 -> (WMI) -> DC01 -> `vssadmin delete shadows` -> VR-SRV báo Discord -> cô lập DC01 và WIN-01.
- **KS2**: Kali -> FW01 DNAT -> WEB01 (request mang IOC) -> 3 hunt song song trên các máy Linux -> thêm IOC vào luật Apache -> Discord.
- **KS3**: không có cảnh báo; hunt 6 artifact trên 3 máy Windows, so với WIN-02 để tìm lại 5 mục ẩn trên WIN-01, DC01.
- **KS4**: sau KS1, thu dữ liệu dễ mất và gói triage từ WIN-01, DC01; dựng lại timeline chỉ từ dữ liệu đã lưu trên VR-SRV; FW01 thu bằng offline collector.
- **KS5**: Kali -> web shell trên WEB01 -> đọc cấu hình DVWA -> dump DB01 qua `3306`.
