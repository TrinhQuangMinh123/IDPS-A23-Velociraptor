# Hướng dẫn tự chạy lại và quay video 5 kịch bản thực tế (KS1–KS5)

> Tài liệu này dùng để bạn tự quay video demo trên GUI Velociraptor, Discord và VMware Console.
> Toàn bộ 4 kịch bản mới (KS1–KS4) và kiểm hồi quy KS5 đã được chạy thử trọn vẹn ngày 2026-11-17;
> các thời gian chờ và lưu ý dưới đây đều đo từ lượt chạy đó.

---

## Quy tắc chung trước khi quay

1. **Bật đường hầm GUI Velociraptor** (giữ cửa sổ WSL riêng mở suốt buổi quay):
   ```bash
   cd ~/02_school/IDPS/lth_IDS_IPS/project
   ./infra/t11_vr_server.sh gui
   ```
   Trên trình duyệt Windows, mở `https://127.0.0.1:8889` (user `admin`, mật khẩu `VR_ADMIN_PASS`
   trong `infra/build/secrets.env`).
2. **Những gì CẦN CHE / KHÔNG CHIẾU lên video:**
   - Không mở `infra/build/secrets.env` trên màn hình.
   - Không chiếu log của `Custom.Velolab.Alert.Discord` (nơi `http_client()` in dòng `Fetching <URL>`
     chứa webhook Discord).
   - Khi chiếu kết quả VQL ở bước `scope` hoặc `timeline`, lưu ý lệnh `wmic /password:...` của `WIN-01`
     chứa `WIN_PASS` trong raw Sysmon — script đã tự che `***REDACTED***` khi xuất file, nhưng nếu
     bạn mở ô `Hunt Results` trực tiếp trên GUI ở `Windows.EventLogs.EvtxHunter`, hãy che cột `Cmd`
     của dòng `wmic` hoặc chỉ chiếu bảng `DC01` (`Security 4624` + `vssadmin`).
3. **Bố cục màn hình gợi ý khi quay:**
   - Nửa trái: Trình duyệt GUI Velociraptor (`Clients` / `Hunts` / `Notebooks`).
   - Nửa phải trên: Terminal WSL (gõ lệnh `infra/s*.sh`).
   - Nửa phải dưới: Cửa sổ kênh Discord nhận cảnh báo trực tiếp.

---

## Phần 1 – Buổi A: Windows (`KS3 → KS1 → KS4`)

### Máy ảo cần bật (~10,5 GB RAM)

```bash
cd ~/02_school/IDPS/lth_IDS_IPS/project
./infra/vm_build.sh start fw01
./infra/vm_build.sh start vr-srv
./infra/win_build.sh start dc01
./infra/win_build.sh start win01
./infra/win_build.sh start win02
```

Đợi ~2 phút rồi chạy kiểm tra nhanh đồng hồ và license DC01:

```bash
for m in dc01 win01 win02; do ./infra/win_build.sh wait "$m" 10; done
./infra/win_build.sh ps dc01 infra/remote/win/win_rearm.ps1 status
./infra/win_build.sh ps dc01 infra/remote/win/time_fix.ps1 10.10.20.1
./infra/win_build.sh ps win01 infra/remote/win/time_fix.ps1 10.10.10.1
./infra/win_build.sh ps win02 infra/remote/win/time_fix.ps1 10.10.10.1
```

---

### Kịch bản 1 (quay trước): KS3 – Đánh giá xâm nhập khi không có cảnh báo (~4 phút)

**Thứ tự chạy:**
1. Đặt 5 mục ẩn trên WIN-01 và DC01 (WIN-02 giữ sạch):
   ```bash
   ./infra/s3_assess.sh plant
   ```
   *(Nên chạy bước này trước khi bấm Record nếu muốn đóng vai "đội IR vào săn mà không biết trước vị trí").*
2. **Bắt đầu quay:**
   - Mở tab **Hunt Manager** trên GUI.
   - Chạy:
     ```bash
     ./infra/s3_assess.sh hunt
     ```
   - **Thời gian chờ thật:** WIN-01 và WIN-02 xong trong ~12 s, DC01 mất ~71 s (do băm SHA256 và
     kiểm chữ ký số toàn bộ service). Cắt/tua đoạn chờ ~1 phút trên video.
3. Chạy stacking VQL trong terminal (hoặc copy các câu query từ `infra/s3_assess.sh` vào **Notebook** trên GUI để thấy bảng lọc trực quan):
   ```bash
   ./infra/s3_assess.sh stack
   ./infra/s3_assess.sh check
   ```
4. **Điểm nhấn cần nói khi thuyết minh:**
   - "Khi không có cảnh báo nào, ta dùng WIN-02 làm máy chuẩn (golden image) để lọc nhiễu."
   - Đọc số thực tế: Scheduled Task `492 → 9 → 1` (`\VelolabUpdater`, `untrusted`); Service
     `623 → 18 → 2` (`VelolabSvc`, `untrusted`); WMI `5 → 1` (`VelolabFilter`); tài khoản quản trị
     `svc_backup` (`LocalAdmins 7 → 1`); Prefetch `361 → 23 → 1` (`VELOLAB_RUN.EXE` chạy từ
     `C:\USERS\PUBLIC`). Tìm đủ **5/5**, WIN-02 hoàn toàn sạch.
5. **Dọn sạch KS3 trước khi sang KS1:**
   ```bash
   ./infra/s3_assess.sh clean
   ```

---

### Kịch bản 2: KS1 – Chặn chuỗi tấn công nhảy ngang trước giờ mã hoá (~6 phút)

1. Chuẩn bị trước khi quay (nạp `RecoveryInhibit`, hạ Hayabusa xuống `Critical and High / Stable` để
   không bị nhiễu `Uncommon PowerShell Hosts`, tạo 200 file mồi trên DC01):
   ```bash
   ./infra/s1_ransom.sh prep
   ```
2. **Bắt đầu quay:**
   - Mở sẵn **Discord** bên cạnh tab **Clients** của GUI (thấy `WIN-01`, `DC01`, `WIN-02` chấm xanh).
   - Chạy Lượt 1 (phản ứng kịp thời):
     ```bash
     ./infra/s1_ransom.sh run
     ```
   - **Diễn biến & thời gian chờ thật:**
     - Recon `T1087.002-1` + WMI lateral `T1047-6` + `vssadmin delete shadows` (`T1490`) trên DC01: ~15 s.
     - Chờ cảnh báo `[critical][RecoveryInhibit]` về Discord: **~13–17 s** (`watch_etw` Sysmon EID 1).
     - Script tự gọi `Windows.Remediation.Quarantine` cô lập cả DC01 và WIN-01 (**~36–41 s** từ lúc
       tấn công). Trên GUI, biểu tượng hai máy hiện thêm nhãn `Quarantine` nhưng vẫn online chấm xanh!
     - `Test-NetConnection 10.10.20.10 -Port 445` từ WIN-01 chuyển `True → False`.
     - Thư mục mồi `C:\Velolab\share` trên DC01 giữ nguyên **`txt=200 locked=0`**.
3. Khoanh vùng trên toàn mạng (vừa chạy vừa mở **Hunt Manager** trên GUI):
   ```bash
   ./infra/s1_ransom.sh scope
   ```
   - Chỉ ra Security `4624` (Type 3 từ `10.10.10.11`) và Sysmon EID 1 chỉ xuất hiện trên WIN-01 và
     DC01; **WIN-02 bằng 0**.
4. Chạy Lượt 2 (giả sử không phản ứng kịp):
   ```bash
   ./infra/s1_ransom.sh turn2
   ```
   - Chỉ ra: 200 file bị đổi tên sang `.locked` chỉ mất **~0,5 s**, nên nếu không chặn ở bước
     `vssadmin` thì sẽ mất dữ liệu; sau đó `Windows.Search.FileFinder` tìm đúng `200` file `.locked`
     và `Windows.Timeline.MFT` ghi `800` mốc MFT trên DC01.

> [!IMPORTANT]
> **Không chạy `release` và `cleanup` vội!** Giữ nguyên WIN-01 và DC01 đang cách ly để quay liền
> **KS4** ngay sau đây (đúng tình huống thực tế: thu pháp chứng khi máy đang cô lập trước khi gỡ/cài lại).

---

### Kịch bản 3: KS4 – Thu pháp chứng nhanh trước khi cài lại máy (~4 phút)

**Thứ tự chạy (trên nền WIN-01 & DC01 vừa chạy KS1):**
1. Thu dữ liệu dễ mất (`Pslist`, `NetstatEnriched`, `ProcessDump` của `spoolsv.exe` ~54 MB):
   ```bash
   ./infra/s4_triage.sh volatile
   ```
2. Thu gói triage (`Windows.Collectors.File` qua raw NTFS cho EVTX + Prefetch + SAM, kèm `Timeline.MFT`
   và `Evtx`):
   ```bash
   ./infra/s4_triage.sh triage
   ```
   - **Thời gian chờ thật:** tổng ~15 s. Chiếu trên GUI mục **Uploaded Files** của flow vừa thu: **203
     file, 84,52 MB**, mỗi file có `SourceFileSha256` giữ chuỗi bằng chứng.
3. Dựng lại dòng thời gian **thuần từ dữ liệu trên server** (nhấn mạnh: lúc này dù cài lại WIN-01
   vẫn điều tra được):
   ```bash
   ./infra/s4_triage.sh timeline
   ```
   - Mở file `evidence/KS4/KS4-timeline-*.csv` hoặc paste câu `chain()` vào **Notebook** GUI để chiếu
     35 dòng sự kiện từ `net /domain` → `wmic` → `4624` → `vssadmin` → `VelociraptorQuarantine`.
4. Thu trên máy không cài được agent (`FW01` Debian) bằng Offline Collector:
   ```bash
   ./infra/s4_triage.sh offline
   ./infra/s4_triage.sh check
   ```
   - Chiếu client ảo `FW01-KS4-offline` xuất hiện trên GUI với **253 hàng** (`Pslist 191`, `Users 26`,
     `Services 32`, `NetstatEnriched 4`).

### Gỡ cách ly, dọn KS1 và tắt máy Buổi A

```bash
./infra/s1_ransom.sh release
./infra/s1_ransom.sh check
./infra/s1_ransom.sh cleanup
./infra/win_build.sh stop win02
./infra/win_build.sh stop win01
./infra/win_build.sh stop dc01
```
*(Nếu quay tiếp Buổi B ngay thì giữ nguyên `FW01` và `VR-SRV` đang bật.)*

---

## Phần 2 – Buổi B: Linux (`KS2` và `KS5`)

### Máy ảo cần bật (~12 GB RAM, 3 máy Windows đã tắt)

```bash
cd ~/02_school/IDPS/lth_IDS_IPS/project
./infra/vm_build.sh start fw01
./infra/vm_build.sh start vr-srv
./infra/vm_build.sh start db01
./infra/vm_build.sh start web01
```
Bật thêm máy **Kali** trên giao diện VMware (hoặc `vmrun start`), kiểm tra IP trên `eth0` của Kali
(mặc định `10.81.11.50` — lưu ý `kali_ip()` qua VMware Tools có thể đọc nhầm cầu Docker `172.21.0.1`
nên truyền thẳng `10.81.11.50` vào lệnh).

---

### Kịch bản 4: KS2 – Phản ứng khẩn khi có bản tin CVE/IOC mới (~4 phút)

1. Chuẩn bị trước khi quay (đặt thư viện giả `velolab-logging-2.14.0` trên WEB01, tạo `advisory.txt`,
   gửi 3 request thăm dò từ Kali):
   ```bash
   ./infra/s2_ioc.sh plant
   ./infra/s2_ioc.sh advisory 10.81.11.50
   ./infra/s2_ioc.sh probe 10.81.11.50
   ```
2. **Bắt đầu quay:**
   - Mở `evidence/KS2/advisory.txt` ở góc màn hình (giả lập bản tin IOC buổi sáng).
   - Chạy 3 hunt song song (`YARA`, `LogHunter`, `NetstatEnriched`):
     ```bash
     ./infra/s2_ioc.sh hunt 10.81.11.50
     ```
   - **Thời gian chờ thật:** tất cả 3 hunt xong trong **< 2 giây** (`0,12 s`, `0,68 s`, `1,43 s`).
     Chỉ ra: `web01` có file `velolab-logging.jar` (71 B) và các dòng log `VELOLAB-KS2-PROBE` từ IP
     thật của Kali (`10.81.11.50`), `db01` sạch, không có kết nối C2.
3. Nâng cấp IOC thành luật giám sát liên tục **không cần sửa VQL** (chỉ thêm dòng vào tham số
   `Rules` của `Custom.Velolab.Linux.ApacheEvents`):
   ```bash
   ./infra/s2_ioc.sh watch 10.81.11.50
   ```
   - **Thời gian chờ thật:** `ApacheEvents` gom lô theo `event_max_wait` mặc định nên mất **~110 s** để
     tin `[KS2_IOC][Apache]` hiện trên Discord — nên cắt/tua đoạn chờ này khi dựng video.
4. Kiểm và dọn sạch:
   ```bash
   ./infra/s2_ioc.sh check
   ./infra/s2_ioc.sh clean
   ```

---

### Kịch bản 5: KS5 – Máy chủ web Linux bị chiếm, lan sang database (~5 phút)

Kịch bản này dùng nguyên bộ lệnh đã kiểm ở `KB4` + `KB5` (chi tiết từng ảnh ở `docs/report_KB4-KB7.md`):

1. Nếu chưa bật monitoring từ đầu:
   ```bash
   ./infra/t81_kb4.sh prep
   ./infra/t91_kb56.sh prep-db
   ```
2. **Bắt đầu quay:**
   - Upload & gọi web shell từ Kali: `./infra/t81_kb4.sh attack 10.81.11.50` → Discord hiện 3 tin
     (`Upload`, `WebShellCall`, `WebShellExec`).
   - Đọc cấu hình và dump DB01 qua web shell: `./infra/t91_kb56.sh kb5 10.81.11.50` → chỉ ra
     `SQL_NO_CACHE` trong general log (bắt được hành vi dump 4 bảng DVWA).
   - Dựng dòng thời gian liên máy WEB01 → DB01: `./infra/t91_kb56.sh timeline` → chiếu 34 sự kiện
     trong Notebook GUI.
   - Cô lập WEB01 bằng `Linux.Remediation.Quarantine`: `./infra/t81_kb4.sh react` → `200 → 000 → 200`.
3. Dọn sau quay:
   ```bash
   ./infra/t81_kb4.sh cleanup
   ./infra/t91_kb56.sh cleanup 10.81.11.50
   ```

---

## Tắt hết máy ảo khi xong

```bash
. ./infra/lib.sh
"$VMRUN" -T ws stop "$KALI_VMX_WIN" soft
for h in web01 db01 vr-srv; do ssh_lab "$h" "sudo poweroff" 2>/dev/null || true; done
sleep 3
ssh_fw01 "sudo poweroff" 2>/dev/null || true
```
*(Dùng `sudo poweroff` qua SSH cho các máy Linux để tránh trường hợp `vmrun stop ... soft` chờ lâu.)*
Kiểm lại `"$VMRUN" -T ws list` chỉ còn `Total running VMs: 0`.
