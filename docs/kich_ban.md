# Các kịch bản thử nghiệm Velociraptor - Nhóm 3, đề tài A23

Mã viết tắt: YC1-YC5 là năm yêu cầu của đề, GY1-GY4 là bốn góp ý của thầy.

## Tổng quan

- **Mục tiêu:** từ một demo trong slide mở rộng thành KB0-KB11, mỗi kịch bản chứng minh một nhóm tính năng
  (đáp GY1 "thêm kịch bản để thể hiện rõ tính năng").
- **Mô hình:** FW01 tách bốn vùng USER (WIN-01, WIN-02), SERVER (DC01, DB01), DMZ (WEB01), SOC
  (VR-SRV); Kali ở WAN đóng vai kẻ tấn công.
- **Máy đối chứng:** WIN-02 là máy sạch; hunt nào cũng phải ra "WIN-01 có, WIN-02 không".
- **Ba buổi chạy** (theo RAM của host): buổi 1 các KB Windows, buổi 2 các KB Linux (WEB01, DB01),
  buổi 3 bật đủ bảy máy cho KB7.

## KB0. Dựng nền, enroll và đo mức nghỉ

- **Làm gì:** enroll client, gán label theo vai trò máy, bật `Generic.Client.Stats`, bật cảnh báo qua Discord.
- **Vì sao:**
  - YC2: triển khai giải pháp client-server.
  - CPU/RAM của client lúc nghỉ là mốc để so sánh ở KB3.

## KB1. VQL từ câu lệnh đầu tiên tới custom artifact

- **Làm gì:**
  - Chạy VQL từng bước trong notebook: plugin, lọc, `LET` so với `LET <=`, `foreach`, `grok()`.
  - Mổ xẻ từng dòng artifact có sẵn `Linux.Events.SSHBruteforce`.
  - Viết và chạy custom artifact `Custom.Velolab.FindPowerShell`.
- **Vì sao:**
  - GY2: thầy yêu cầu trình bày rõ VQL, kể cả artifact có sẵn.
  - YC3: VQL là nguyên lý cốt lõi, mọi tính năng khác đều chạy trên nó.

## KB2. Persistence qua khoá Run trên WIN-01

- **Làm gì:**
  - Atomic T1547.001 ghi khoá Run → Sysmon EID 13 → `sigma()` bắt → server → Discord.
  - Hunt khoá Run và YARA trên mọi máy Windows.
  - Cách ly WIN-01 rồi gỡ cách ly.
- **Vì sao:**
  - Đây là kịch bản sáu bước đã trình bày trong slide.
  - Gom đủ chuỗi phát hiện → điều tra → phản ứng trên Windows.

## KB3. Đo tốc độ xử lý của event monitoring

- **Làm gì:**
  - 3a: đo độ trễ từng chặng T0 → T3 dưới bốn cấu hình (mặc định, đọc EVTX dày hơn, gửi lô sớm hơn, ETW).
  - 3b: dồn sự kiện liên tục, đo thông lượng và CPU của client.
  - 3c: lặp 3a với nguồn log Apache trên Linux để so.
- **Vì sao:**
  - GY3: thầy yêu cầu đo tốc độ xử lý để làm rõ tính năng event monitoring.
  - Chỉ ra tham số nào giảm được độ trễ và đổi lại tốn gì.

## KB4. Upload web shell lên WEB01

- **Làm gì:**
  - Kali upload web shell qua DVWA rồi gọi lệnh.
  - Phát hiện bằng custom VQL đọc `access.log` của Apache và auditd `execve`.
  - Hunt YARA thư mục web, thu bằng chứng, cách ly WEB01 bằng nftables.
- **Vì sao:**
  - GY4: thầy yêu cầu thêm log webserver.
  - Chứng minh custom artifact cho nguồn log chưa có luật sẵn, và phản ứng trên Linux.

## KB5. Từ web shell sang database DB01

- **Làm gì:**
  - Qua web shell đọc mật khẩu database, thử sai vài lần, rồi dump DB01.
  - Phát hiện qua MariaDB general log và dựng dòng thời gian liên máy WEB01 → DB01 trong notebook.
- **Vì sao:**
  - GY4: thầy yêu cầu thêm log database.
  - Cho thấy liên kết sự kiện giữa hai máy và chặng mạng DMZ → SERVER.

## KB6. SSH brute force vào WEB01

- **Làm gì:**
  - Kali dò mật khẩu SSH bằng wordlist nhỏ.
  - `Linux.Events.SSHBruteforce` cảnh báo live, `Linux.Syslog.SSHLogin` điều tra ngược.
- **Vì sao:**
  - GY4: thầy yêu cầu thêm log Linux (`auth.log`, journald).
  - Dùng lại artifact đã mổ xẻ ở KB1, thấy luật chạy thật.

## KB7. Hunt toàn mạng đa hệ điều hành

- **Làm gì:**
  - 7a: một hunt YARA trên mọi máy Windows và Linux, không lọc label; WIN-02 tắt mười phút đầu
    rồi bật lên để thấy hunt giao việc cho máy offline.
  - 7b: triage Sigma trên log cũ (Hayabusa cho Windows, `Linux.Sigma.Triage` cho Linux).
- **Vì sao:**
  - Hunts là một trong bốn tính năng chính trong slide.
  - GY3: đo thời gian hunt của máy online ngay so với máy bật muộn.
  - Phần 7c (so `sigma()` với `hayabusa.exe`) bỏ ngày 2026-11-13: trùng tính năng, GY3 đã đáp
    bằng KB3.

## KB8 (tuỳ chọn). Offline collector

- **Làm gì:** tạo collector Linux, chạy trên FW01 (máy duy nhất không cài client), mang ZIP về
  import vào server.
- **Vì sao:** chứng minh thu thập được cả trên máy không cài client (YC2), không phải dựng thêm máy.

## KB9. So sánh với Wazuh — trên tài liệu, không dựng lab

- **Làm gì:** so hai công cụ theo ba trục, vế Velociraptor lấy số đã đo được của lab, vế Wazuh
  đọc từ tài liệu bản 4.14:
  - Độ trễ cảnh báo (số của KB3: 91,17 s mặc định, 4,01 s sau khi chỉnh).
  - Lượng dữ liệu đổ về server (đếm sự kiện trên client so với hàng tới server ở buổi 1).
  - Khả năng hỏi tuỳ ý trạng thái máy sau sự cố (hunt YARA của KB2).
- **Vì sao:**
  - YC5 chỉ yêu cầu "tìm hiểu các giải pháp liên quan", không yêu cầu triển khai.
  - Chốt 2026-11-13: không cài Wazuh, tiết kiệm một máy 8 GB RAM và ~20 GB đĩa; đổi lại phải nói
    rõ trong báo cáo phần nào là số đo, phần nào là tài liệu.

## KB10. Kết nối C2 ra ngoài và phản ứng

- **Làm gì:**
  - Atomic tạo kết nối từ WIN-01 ra Kali, thử cổng 4444 (FW01 chặn) và 443 (lọt).
  - Phát hiện bằng Sysmon EID 3, hunt cây tiến trình.
  - Dừng tiến trình rồi cách ly máy.
- **Vì sao:**
  - Gắn mô hình mạng (luật egress của FW01) với thử nghiệm (YC1, YC4).
  - Thêm một kiểu phản ứng: dừng tiến trình.

## KB11. Truy cập bộ nhớ LSASS

- **Làm gì:**
  - Atomic T1003.001 dump LSASS.
  - Phát hiện bằng Sysmon EID 10 và luật Hayabusa, hunt YARA tìm file dump.
- **Vì sao:**
  - Proposal đã hứa (UC4).
  - Cho thấy EDR bổ sung cho antivirus: Defender chặn hành vi nhưng Velociraptor vẫn thấy dấu vết.

## Thứ tự chạy

- **Đã xong 2026-10-22:** KB0 → KB1 → KB3a, KB3b (đo khi mạng còn sạch).
- **Buổi 1 - Windows:** KB2 → KB10 → KB11 → KB8.
- **Buổi 2 - Linux:** KB3c → KB4 → KB5 → KB6.
- **Buổi 3 - cả mạng:** KB7a → KB7b.
- **Bàn giấy:** KB9 viết cùng lúc với báo cáo.
