# File quay video — buổi A (15 take, ~15 phút)

Mỗi take: đọc dòng **Cửa sổ** để biết quay ở đâu → bấm Record → gõ lệnh bằng tay → giữ màn hình
theo **Mốc giây** → dừng Record → đổi tên file. Dòng `>` là lời lồng sau (Clipchamp), dòng thường
là việc phải làm trên màn hình trong đúng khoảng giây đó. Khối `**Trước Tnn (không quay)**` là
việc chuẩn bị giữa hai take, **không nằm trong video**. Hỏng chỗ nào không nói ở đây thì mở
`docs/huong_dan_quay.md`.

**Đã bỏ so với bản trước:** take "hunt xong" (gộp vào T03), take chiếu Uploaded Files trên GUI,
take client `fw01` trên GUI, hai biểu đồ 3b/3c. T04-T13 dưới đây chính là T05-T14 cũ, lùi một số.

## Trạng thái lab

5 VM đang chạy; 3 client Windows online. Bảng sự kiện còn nguyên — **không chạy lại**
`s1_ransom.sh prep`. Mồi KS1 trên DC01 `txt=200 locked=0`, KS3 đã plant (WIN-01 + DC01 đủ 5 mục,
WIN-02 sạch), mã hunt KS3 đang dùng: `H.DC3EAIBUCRIGC` (đọc lại bằng
`cat evidence/KS3/.last_hunt`). GUI `https://127.0.0.1:8889`, user `admin`; đứt thì mở lại
`bash infra/t11_vr_server.sh gui &` (kiểm `curl -sk -o /dev/null -w '%{http_code}\n'
https://127.0.0.1:8889/app/index.html` phải ra `401`). DC01 còn 10 ngày dùng thử.

## Đặt một lần

1. **Ba bố cục cửa sổ.** Mỗi take ghi rõ dùng bố cục nào, chỉ cần sắp đúng bố cục đó rồi quay:
   - **A — terminal**: terminal chiếm hết màn hình. Dùng cho T04, T06, T08-T13, T15.
   - **B — terminal + Discord**: terminal 2/3 trên **hết chiều ngang**, Discord 1/3 dưới, đã cuộn
     tới tin mới nhất. Chỉ T07 dùng.
   - **C — GUI**: Firefox phóng to hết màn hình. Chỉ T05 dùng. (T14 dùng cửa sổ xem ảnh.)
   Ở bố cục A và B, `tput cols` phải **≥ 150** (output rộng nhất 305 cột).
2. `clear` terminal (lịch sử có mật khẩu). **`Esc` tắt thanh tìm kiếm Ctrl+F** — ba video thử đều
   dính thanh `client | 1 trên 2 kết quả` ở đáy.
3. Mọi lệnh gõ khi **đang đứng ở `~/02_school/IDPS/lth_IDS_IPS/project`** (gốc dự án, không phải
   `infra/`). Kiểm nhanh: `pwd` phải kết thúc bằng `/project`.
4. Vùng quay Snipping Tool đặt một lần (cả màn hình), giữ nguyên cho mọi take.
5. Không để lên hình: `infra/build/secrets.env`, log artifact `Custom.Velolab.Alert.Discord`.
6. Quay xong đổi tên file ngay (Snipping Tool lưu ở `C:\Users\Minh\Videos\Screen Recordings`).

---

# TAKE 01 — Sơ đồ mạng (35 s) → `T01-so-do-mang.mp4` ✔ ĐÃ QUAY

`Screen Recording 2026-11-25 203007.mp4` (20:30, 23 s). Chỉ đổi tên. Sơ đồ không ghi IP nên các
dải mạng nói bằng lời.

**Lời:**
- "Đồ án A23 nhóm 3: dùng Velociraptor làm giải pháp Endpoint Protection."
- "Lab là mạng doanh nghiệp nhỏ trên VMware, bốn vùng: USER cho máy người dùng, SERVER cho máy chủ
  nội bộ, DMZ cho web server, SOC cho máy giám sát. Mọi luồng giữa các vùng đều qua firewall FW01."
- "Kali nằm ngoài vùng WAN, đóng vai kẻ tấn công. Velociraptor server đặt trong SOC."

---

# TAKE 02 — Ba máy đang được giám sát (30 s) → `T02-clients.mp4` ✔ ĐÃ QUAY

`Screen Recording 2026-11-25 203557.mp4` (20:35, 23 s) — dùng được; chỉ quay lại nếu muốn bỏ thanh
Ctrl+F ở đáy màn hình.

**Lời:**
- "Ba máy Windows có cài agent: WIN-01, WIN-02 ở vùng USER và DC01 là máy chủ miền ở vùng SERVER —
  cả ba chấm xanh, đang check-in về server."
- "Ba dòng còn lại đang tắt: WEB01 và DB01 để dành buổi sau, còn dòng fw01 không phải agent mà là
  gói dữ liệu thu offline từ firewall rồi nhập ngược vào server — take gần cuối sẽ làm việc đó."
- "Nên mọi câu hỏi phía sau đều hỏi thẳng xuống máy thật, không phải đọc log đã gom sẵn."

---

# TAKE 03 — KS3: một hunt xuống cả ba máy (60 s) → `T03-ks3-hunt.mp4` ✔ ĐÃ QUAY

`Screen Recording 2026-11-25 204345.mp4` (20:43, 60 s): trang `#/hunts` rồi terminal đã chạy xong
`./infra/s3_assess.sh hunt`. Quay lại thì: Enter → chờ (52-103 s) → quay màn hình kết quả.

**Mong đợi:** ba dòng `"Online":true` → `KS3 hunt: tạo hunt 6 artifact trên os='windows'` →
`Đã xong 3/3 máy` → `Scheduled 3, Finished 3, Errors 0` → hai dòng `Seconds` 8-16 và một dòng
**40-95** (DC01). Ba lượt đo: `8,78/11,68/50,59`; `15,47/15,12/94,50`; `11,80/11,65/69,91`.
**Hỏng:** `WIN-02 không online trong 5 phút qua` → lệnh dừng ngay, kiểm tab Clients rồi chạy lại.

**Lời:**
- "Tình huống thứ nhất: không có cảnh báo nào, chỉ có nghi vấn một máy vùng USER đã bị cài gì đó."
- "Đây là đánh giá xâm nhập: phải tự đi tìm khi chưa biết dấu vết ở đâu, nên em hỏi cả ba máy cùng
  lúc bằng một hunt gom sáu artifact: scheduled task, service, WMI subscription, nhóm quản trị cục
  bộ, danh sách người dùng và prefetch."
- "Em không chỉ định máy nào, điều kiện chỉ là hệ điều hành Windows."
- "Ba máy đều trả lời, không máy nào lỗi. Hai máy Windows 10 xong trong khoảng mười giây; DC01 mất
  <đọc số trên màn hình> giây vì riêng artifact service em bật thêm băm SHA256 và kiểm chữ ký số
  từng file thực thi — cái giá để lát nữa lọc được theo chữ ký."

---

# TAKE 04 — KS3: lọc nhiễu ba tầng (1:25) → `T04-ks3-stack.mp4`

**Cửa sổ:** bố cục A — terminal chiếm hết màn hình.

```bash
./infra/s3_assess.sh stack
```
**Mong đợi (2,7 giây, 17 dòng):** `RawRows` task `492`, service `623`, WMI `5`, LocalAdmins `7`,
AllUsers `29`, prefetch `368` (tổng 1.524) → `Tasks_sau_stack=9`, `Services_sau_stack=18`,
`WMI_sau_stack=1`, `LocalAdmins_sau_stack=1`, `AllUsers_sau_stack=4`, `Prefetch_sau_stack=25` →
`Tasks_unsigned_hoac_ProgramData=1`, `Services_unsigned=2`, `Prefetch_Public_or_ProgramData=1` →
`Đã lưu CSV…`. **Màn hình chỉ có số, không có tên mục** (tên để dành T06).
**Hỏng:** mọi dòng `=0` → hunt chưa xong hoặc sai mã hunt, chạy lại T03.

- `00:00` Enter, chuột để mép phải, không che chữ.
  > "Kết quả thô thì không dùng được: gần năm trăm scheduled task, hơn sáu trăm service, hơn ba
  > trăm bản ghi prefetch."
- `00:03-00:12` rà chuột qua sáu dòng `RawRows`, dừng 2 giây ở `492`, `623`, `368`.
- `00:12` chuột dừng ở dòng `# --- Tầng 2 (vắng trên WIN-02) & Tầng 3 … ---`.
  > "Nên em lọc ba tầng. Tầng một là số thô vừa đọc."
- `00:18-00:30` giữ chuột ngay chữ `vắng trên WIN-02`.
  > "Tầng hai: bỏ hết những gì cũng có trên WIN-02 — máy chuẩn, cùng bản Windows, cùng cách cài,
  > không bị can thiệp."
- `00:30-00:39` trỏ `Tasks_sau_stack=9` → `Services_sau_stack=18` → `Prefetch_sau_stack=25`.
  > "Sau tầng hai: task còn chín, service còn mười tám, prefetch còn hai mươi lăm."
- `00:39-00:52` trỏ `Tasks_unsigned_hoac_ProgramData=1` rồi `Services_unsigned=2`.
  > "Tầng ba lọc thêm hai tiêu chí: file không có chữ ký số hợp lệ, và đường dẫn người dùng ghi
  > được như ProgramData hay Users Public."
- `00:52-01:08` trỏ lần lượt năm dòng tầng 2-3 còn lại, mỗi dòng 3 giây.
  > "Còn lại một scheduled task không chữ ký, hai service không chữ ký, một WMI subscription, một
  > tài khoản quản trị, một prefetch chạy từ thư mục Public."
- `01:08-01:20` kéo chuột chậm từ cụm `RawRows` xuống dòng cuối.
  > "Từ hơn một ngàn năm trăm dòng xuống năm mục, chỉ bằng truy vấn, không ai đọc tay."

**Trước T05 (không quay) — làm đủ hai phần dưới rồi mới bấm Record.**

**Phần 1, ở terminal:** đổ câu VQL ra màn hình và vào clipboard của Windows.
```bash
cd ~/02_school/IDPS/lth_IDS_IPS/project
hid=$(cat evidence/KS3/.last_hunt)
awk '/LET all_tasks/,/ORDER BY HostCount/' infra/s3_assess.sh > /tmp/ks3.raw
sed -e "s/\$hid/$hid/" -e "s#\$TASKS_SRC#Windows.System.TaskScheduler/Analysis#" -e 's/" > .*$//' /tmp/ks3.raw > /tmp/ks3.vql
cat /tmp/ks3.vql
clip.exe < /tmp/ks3.vql
echo "$hid"
```
`Mong đợi:` 9 dòng VQL; dòng 2 là `FROM hunt_results(hunt_id='H.DC3EAIBUCRIGC',
artifact='Windows.System.TaskScheduler/Analysis')` — **đã có mã hunt thật, không còn chữ `$hid`** —
và dòng cuối `ORDER BY HostCount` **không còn dấu `"`**. Dòng `echo` cuối in lại mã hunt để chép
sang URL ở Phần 2.
`Hỏng:` `No such file or directory` → đang đứng sai thư mục (lỗi hay gặp: đã `cd infra`), gõ lại
dòng `cd` đầu tiên. Vẫn thấy chữ `$hid` trong output → `evidence/KS3/.last_hunt` rỗng, chạy lại
`./infra/s3_assess.sh hunt`.

**Phần 2, ở Firefox:** mở đúng địa chỉ này (thay `H.…` bằng mã hunt vừa `echo`):
```
https://127.0.0.1:8889/app/index.html?org_id=root#/fullscreen/hunts/H.DC3EAIBUCRIGC/notebook
```
Địa chỉ này mở **thẳng** notebook của hunt đó và cho nó chiếm cả cửa sổ: không có menu bên trái,
không có bảng hunt, khung hình chỉ còn câu truy vấn và bảng kết quả. (Nếu trang trắng thì bỏ chữ
`fullscreen/`: `…#/hunts/H.DC3EAIBUCRIGC/notebook` — có thêm menu trái và bảng hunt, ô VQL vẫn
như vậy.) Lần đầu mở, Velociraptor tự tạo notebook kèm một ô Markdown có sẵn chữ
`This is a notebook for processing a hunt.`. Rồi:

1. Bấm vào ô Markdown đó cho viền nó sáng lên → một thanh nút hiện ra ở phía trên ô.
2. Trên thanh đó bấm nút **dấu `+`** (để chuột lên hiện chữ `Add Cell`) → menu đổ xuống gồm
   `Markdown`, `VQL`, `Suggestions`, `Add Timeline`… → chọn **`VQL`**.
3. Ô mới mở ra ở chế độ sửa (có khung soạn chữ). Bấm vào trong khung, `Ctrl+A` rồi `Ctrl+V`.
4. **Không bấm gì thêm.** Màn hình phải đang hiện trọn 9 dòng VQL trong khung soạn. Nếu khung soạn
   biến mất thì bấm vào ô rồi bấm nút bút chì (`Edit Cell`) cho nó mở lại.
5. Phóng to Firefox hết màn hình (`F11` nếu muốn bỏ luôn thanh địa chỉ).

---

# TAKE 05 — KS3: câu VQL làm việc lọc (50 s) → `T05-ks3-vql.mp4`

**Cửa sổ:** bố cục C — Firefox, ô VQL đang ở chế độ sửa với 9 dòng đã dán, **chưa chạy**. Take này
không gõ lệnh terminal nào; thao tác duy nhất là `Ctrl+Enter` ở giây 30.

**Mong đợi khi bấm `Ctrl+Enter`:** khung soạn đóng lại, 2-3 giây sau hiện bảng **9 hàng**, cột
`TaskName | Command | UserId | Trusted | Hosts | HostCount`. Tám hàng đầu là task của DC01
(`trusted` hoặc rỗng), **hàng cuối** là `\VelolabUpdater`, `c:\programdata\velolabsvc\svc.exe`,
`untrusted`, `Hosts` = `WIN-01.velolab.local; DC01.velolab.local`, `HostCount` = `2` (nằm cuối vì
`ORDER BY HostCount` tăng dần).
**Hỏng:** bảng 0 hàng → dán thiếu mã hunt; chữ đỏ `ERROR:` dưới ô → đoạn dán bị cắt. Cả hai: dừng
quay, bấm `Edit Cell` xem lại, hoặc làm lại Phần 1.

- `00:00-00:10` chưa làm gì, để nguyên 9 dòng VQL trên màn hình.
  > "Cả việc lọc vừa rồi chỉ là một câu truy vấn, và đây là nó, chạy trong notebook của chính
  > Velociraptor."
- `00:10-00:18` trỏ dòng đầu `LET all_tasks <=`, giữ chuột ở đó.
  > "Dòng đầu lấy toàn bộ kết quả hunt về và giữ lại một lần. Dấu nhỏ hơn bằng nghĩa là tính trước,
  > chạy một lần; viết dấu bằng thì câu con bị gọi lại cho từng hàng."
- `00:18-00:23` trỏ dòng `LET win02_tasks <= … WHERE Fqdn =~ '^WIN-02'`.
  > "Dòng thứ hai là danh sách task của máy chuẩn WIN-02."
- `00:23-00:30` trỏ dòng `WHERE NOT (TaskName IN win02_tasks.TaskName)`.
  > "Dòng WHERE NOT chính là tầng hai: giữ lại task không có trong danh sách máy chuẩn."
- `00:30` **bấm `Ctrl+Enter`**, bỏ tay khỏi chuột, chờ bảng hiện.
  > "Chạy ô đó."
- `00:33-00:50` chuột xuống **hàng cuối của bảng**: trỏ `\VelolabUpdater` → `untrusted` → `2`.
  > "Chín hàng, và hàng cuối là thứ cần tìm: VelolabUpdater, file không có chữ ký số hợp lệ, có mặt
  > trên hai máy. Bảng vẫn còn cột chữ ký và cột đếm số máy, nên tầng ba chỉ là lọc tiếp trên chính
  > bảng này."

**Trước T06:** thoát toàn màn hình (nút `Exit Fullscreen` góc phải, hoặc `F11`), về terminal, bố
cục A.

---

# TAKE 06 — KS3: đủ 5 trên 5 (45 s) → `T06-ks3-check.mp4`

**Cửa sổ:** bố cục A — terminal chiếm hết màn hình.

```bash
./infra/s3_assess.sh check
```
**Mong đợi (1-2 giây):** năm khối `[OK] 1.`…`[OK] 5.` kèm dòng dữ liệu thật (`\VelolabUpdater`,
`VelolabSvc`, `VelolabFilter`, `svc_backup`, `VELOLAB_RUN.EXE` ở `C:\USERS\PUBLIC`) →
`Tong_muc_tim_duoc=5/5` → dòng `# Kiểm WIN-02 sạch (…)` **không có dòng nào bên dưới** →
`KS3 ĐẠT: tìm đủ 5/5 mục!`. **Hỏng:** `KS3 mới tìm được n/5` → xem
`evidence/KS3/KS3-stack-summary-*.txt` thiếu ở tầng nào.

- `00:00-00:06` Enter, để kết quả hiện xong mới động chuột.
  > "Năm mục này em tự đặt lên WIN-01 và DC01 trước khi quay, nên biết đáp án để đối chiếu."
- `00:06-00:26` trỏ lần lượt năm dòng `[OK]`, mỗi dòng 4 giây.
  > "Task VelolabUpdater, service VelolabSvc, WMI subscription VelolabFilter, tài khoản svc_backup,
  > và prefetch của VELOLAB_RUN.EXE chạy từ thư mục Users Public — đủ năm trên năm."
- `00:26-00:32` trỏ `Tong_muc_tim_duoc=5/5`.
- `00:32-00:43` trỏ dòng `# Kiểm WIN-02 sạch…` rồi rê xuống khoảng trống dưới nó.
  > "WIN-02 đã được quét và không có dòng nào — đã quét và không thấy dấu vết, khác hẳn máy không
  > trả lời kết quả."

**Trước T07 (không quay):**
```bash
./infra/s3_assess.sh clean
./infra/win_build.sh ps dc01 infra/remote/win/atomic_ks1.ps1 decoy-count
```
`Mong đợi:` `Đã dọn sạch KS3…` và `dir=C:\Velolab\share txt=200 locked=0`. Chưa ra `txt=200` thì
**chưa quay T07**, chạy `./infra/s1_ransom.sh prep` (~2 phút) rồi kiểm lại. Xong thì `clear`,
kéo Discord vào 1/3 dưới, cuộn xuống đáy, `Esc`.

---

# TAKE 07 — KS1: tấn công, cảnh báo, cô lập (2:50) → `T07-ks1-run.mp4`

**Cửa sổ:** bố cục B — terminal 2/3 trên, Discord 1/3 dưới. Suốt take phải thấy đủ hai
khung; không alt-tab, không che khung nào.

> **Không cắt được ở giữa.** Một lệnh chạy liên tục qua bốn bước, phải thấy cả terminal và Discord.
> Mốc giây lấy từ lượt thử (2:42), lệch ±10 giây là bình thường — bám theo dòng chữ hiện ra.

```bash
./infra/s1_ransom.sh run
```
**Mong đợi — Discord về 8 tin, không phải 1:** 2 tin `[critical][RecoveryInhibit]` (luật của nhóm,
đọc ETW — một cho `cmd.exe /c vssadmin…`, một cho `vssadmin.exe`); 4 tin `[high] Explicit Logon
Attempt (Susp Proc) - Possible Mimikatz PrivEsc` (Sigma bắt bước nhảy ngang — **phải nói rõ đó là
tên có sẵn của luật, lab không có Mimikatz**); 2 tin `[high] Shadow Copies Deletion…` (Sigma, đọc
file log nên chậm hơn 23-26 giây).
Terminal: `TcpTestSucceeded : True` → `# Cảnh báo RecoveryInhibit nhận được: 1` + hàng CSV
`HttpStatus 200` → `Thoi_gian_tu_inhibit_toi_co_lap_s=31,05` và `…tu_lateral…=37,28` →
`TcpTestSucceeded : False` → hai dòng `Ago` nhỏ → `txt=200 locked=0` → `KS1 Lượt 1 hoàn tất!`.
**Script không in con số độ trễ nào** (chỉ in epoch) — lấy bằng lệnh ở khối sau take.
**Hỏng:** `HttpStatus 500` → NAT VMware chết, dừng quay, xem điều kiện 1 trong `huong_dan_quay.md`;
quá 180 giây không có cảnh báo → lệnh tự dừng với `Chưa thấy cảnh báo RecoveryInhibit từ DC01!`.

- `00:00-00:15` màn hình chỉ có `# --- 445 từ WIN-01 -> DC01 trước tấn công ---` rồi đứng im.
  > "Tình huống thứ hai: chuỗi tấn công đang diễn ra, máy người dùng WIN-01 đã bị chiếm."
- `~00:15` **(hiện `TcpTestSucceeded : True`)** trỏ chữ `True` 4 giây.
  > "Trước tấn công, từ WIN-01 mở được cổng 445 sang DC01 — nhớ chỗ này để lát so lại."
- `~00:19` **(hiện `Bước 1 (recon)`)** trỏ tên `svc_backup` trong danh sách tài khoản miền.
  > "Bước một, kẻ tấn công dò tài khoản và nhóm quản trị của miền."
- `~00:22` **(hiện `Bước 2 (lateral)… (WMI)`)** trỏ chữ `WMI`.
  > "Bước hai, nhảy ngang từ WIN-01 sang DC01 bằng WMI, dùng tài khoản vừa lấy được."
- `~00:28` **(hiện `Bước 3 … vssadmin.exe delete shadows /all /quiet`)** trỏ cụm đó 8 giây.
  > "Bước ba, DC01 chạy vssadmin delete shadows, xoá toàn bộ bản sao lưu shadow copy — bước ngay
  > trước khi mã hoá, vì xoá rồi thì nạn nhân không phục hồi file được."
- `~00:36` **(hiện `Chờ cảnh báo [critical][RecoveryInhibit]…`)** đưa chuột xuống Discord, để yên.
  > "Luật phát hiện của em đọc bằng ETW chứ không chờ đọc file log, nên thấy tiến trình vssadmin
  > ngay lúc nó sinh ra."
- `~00:46 (±8 s)` **tin critical vào Discord** → trỏ vào tin, rê qua chữ `critical` rồi tên tiến
  trình, 8 giây.
  > "Cảnh báo mức critical về Discord khoảng mười giây sau khi tiến trình vssadmin sinh ra."
- `~00:54` **(tin critical thứ hai)** trỏ 4 giây rồi về terminal.
  > "Hai tin vì cùng một hành vi do hai tiến trình dựng nên: cmd.exe gọi, rồi vssadmin.exe chạy."
- `~01:00` **(hiện `# Cảnh báo RecoveryInhibit nhận được: 1`)** trỏ `200` ở cột `HttpStatus`.
  > "Server xác nhận đã đẩy cảnh báo ra ngoài, mã HTTP hai trăm."
- `~01:05` **(hiện `Bước 4 (contain)` + hai khối `Cô lập`)** rê chuột qua hai khối.
  > "Phản ứng: server gọi artifact cách ly xuống cả DC01 và WIN-01."
- `~01:15` xuống Discord 10 giây — nhóm tin `[high]` của Hayabusa đã về.
  > "Sau đó là các tin high của bộ luật Sigma qua Hayabusa: nhóm thứ nhất bắt bước nhảy ngang —
  > tên luật có chữ Possible Mimikatz là tên gốc của luật, không phải lab có Mimikatz; nhóm thứ hai
  > bắt đúng hành vi xoá shadow copy nhưng đọc từ file log nên chậm hơn khoảng mười lăm giây."
- `~01:35` **(hiện hai dòng `Thoi_gian_…`)** trỏ từng số 5 giây.
  > "Từ lệnh xoá shadow copy tới lúc hai máy bị cách ly là <đọc số, lượt thử 31> giây; từ lệnh nhảy
  > ngang là <37> giây."
- `~01:48` **(hiện `# --- Kiểm 445 … TRONG khi cô lập ---`)** màn hình đứng im 20-30 giây, để yên.
- `~02:15` **(hiện `TcpTestSucceeded : False`)** trỏ `False` 6 giây.
  > "Kiểm bằng chính máy nạn nhân: trước tấn công nối được 445, trong lúc cách ly là False."
- `~02:25` **(hiện hai dòng `Ago`)** trỏ hai dòng.
  > "Nhưng hai máy vẫn online với server — luật cách ly chặn mọi hướng, chỉ chừa đường về
  > Velociraptor, nên vẫn điều tra tiếp được, khác với tắt máy hay rút mạng."
- `~02:35` **(hiện `txt=200 locked=0`)** trỏ cụm đó 8 giây — hình quan trọng nhất buổi.
  > "Thư mục mồi hai trăm file trên DC01 vẫn nguyên, không file nào bị mã hoá. Chuỗi tấn công bị
  > cắt trước bước gây thiệt hại."
- `~02:45` **(hiện `KS1 Lượt 1 hoàn tất!`)** giữ 3 giây rồi dừng.

**Trước T08 (không quay):** lấy số độ trễ thật để đọc khi lồng tiếng:
```bash
python3 -c "import glob,os;f=max(glob.glob('evidence/KS1/KS1-run1-*.txt'),key=os.path.getmtime);L=open(f).read().splitlines();t0=[float(x.split('=')[1]) for x in L if x.startswith('T0_inhibit_srv=')][0];r=[x for x in L if x.startswith('RecoveryInhibit,')][0].split(',');T1,Tc,T2,T3=[float(v) for v in r[-6:-2]];print('lenh vssadmin -> Discord: %.1f s | tien trinh sinh ra -> Discord: %.1f s | client -> server: %.1f s'%(T3-t0,T3-T1,Tc-T1))"
```
`Mong đợi:` lượt thử ra `17,6 s | 10,5 s | 2,0 s`. **Giữ nguyên trạng thái cách ly.**

---

# TAKE 08 — KS1: khoanh vùng (1:10) → `T08-ks1-scope.mp4`

**Cửa sổ:** bố cục A — terminal chiếm hết màn hình.

```bash
./infra/s1_ransom.sh scope
```
**Mong đợi (~13 giây):** mục 1 có 9 hàng `4624` của DC01, `LogonType 3`, `SrcIP 10.10.10.11`;
**mục 2 `System 7045` rỗng** (nhảy ngang bằng WMI nên không tạo service — PsExec mới sinh 7045);
mục 3 `WIN-01 Hits 7`, `DC01 Hits 2` + 10 hàng mẫu (`net user /domain` → `WMIC.exe` →
`vssadmin.exe`), **không hàng nào của WIN-02**; mục 4 in lại 4 tin Discord.
Cột `TimeCreated` in `null` ở cả hai bảng — **đừng trỏ vào cột đó**.
**Hỏng:** rỗng cả ba mục → mốc thời gian lệch, kiểm `evidence/KS1/.ks1_start` có số.

- `00:00-00:13` chỉ có dòng `KS1 scope: hunt Security 4624…`, để yên.
  > "Chặn được rồi thì phải trả lời: chuỗi này đã chạm tới những máy nào."
- `00:13-00:24` bảng hiện → cuộn lên đầu, trỏ ba mã hunt ở dòng `# === KS1 Scope Hunts …`.
  > "Em hỏi ba câu cùng lúc trên cả ba máy: phiên đăng nhập mạng trong log Security, service mới
  > trong log System, và tiến trình mới trong Sysmon."
- `00:24-00:36` trỏ `# 2. System 7045 dịch vụ mới:` rồi rê xuống chỗ trống dưới nó.
  > "Câu thứ hai không có kết quả, và đó là kết quả có nghĩa: chuỗi này nhảy ngang bằng WMI chứ
  > không cài service. Nếu dùng PsExec thì ô này sẽ có dòng."
- `00:36-00:44` lên mục 1, trỏ `"SrcIP":"10.10.10.11"`.
  > "Trên DC01 có phiên đăng nhập 4624 loại ba, đến từ đúng địa chỉ WIN-01."
- `00:44-00:52` xuống mục 3, trỏ `Hits 7` rồi `Hits 2`.
  > "Tiến trình mới: WIN-01 bảy sự kiện, DC01 hai sự kiện."
- `00:52-01:04` rê qua 10 hàng mẫu, dừng ở `net user /domain`, `WMIC.exe`, `vssadmin.exe`.
  > "Đọc được luôn câu lệnh: dò tài khoản trên WIN-01, wmic gọi sang DC01, rồi vssadmin trên DC01."
- `01:04-01:12` rê một lượt khắp mục 3.
  > "WIN-02 đã quét và không có hàng nào. Phạm vi là hai máy, có bằng chứng chứ không phỏng đoán."

---

# TAKE 09 — KS1: phản ứng chậm thì mất gì (55 s) → `T09-ks1-turn2.mp4`

**Cửa sổ:** bố cục A — terminal chiếm hết màn hình.

```bash
./infra/s1_ransom.sh turn2
```
**Mong đợi (36,6 giây):** `txt=200 locked=0` → `T0=…` và `T_end=…` (**tự trừ**, lượt thử `0,82 s`;
24/11: 0,90) → `txt=0 locked=200` → `{"Fqdn":"DC01…","LockedFiles":200}` → `{"MFT_Locked":800}`.
**Hỏng:** `locked=0` ở dòng thứ ba → decoy-impact không chạy, xem log PowerShell in ngay trên đó.

- `00:00-00:08` Enter; hiện `KS1 Lượt 2 (không phản ứng)…` rồi `txt=200 locked=0`, trỏ cụm đó.
  > "Lượt hai giả sử không ai phản ứng kịp: vẫn hai trăm file đó, chạy luôn bước gây thiệt hại."
- `00:08-00:18` **(hiện `T0=` và `T_end=`)** trỏ từng mốc 4 giây.
  > "Hai mốc cách nhau tám phần mười giây: hai trăm file bị đổi tên sang đuôi .locked trong chưa
  > tới một giây."
- `00:18-00:24` **(hiện `txt=0 locked=200`)** trỏ 6 giây.
- `00:24-00:38` màn hình đứng im ~15 giây (hunt FileFinder), để chuột yên.
  > "Nghĩa là chờ tới lúc thấy file bị mã hoá mới phản ứng thì đã mất dữ liệu. Chỗ phải chặn là
  > bước xoá shadow copy, mà ở lượt một em có khoảng ba mươi giây để làm."
- `00:38-00:50` **(hiện `LockedFiles 200` rồi `MFT_Locked 800`)** trỏ từng dòng 5 giây.
  > "Velociraptor vẫn dựng lại được hiện trường: đúng hai trăm file .locked, và bảng MFT ghi khoảng
  > tám trăm mốc thời gian thao tác file trên DC01."

**Trước T10:** giữ nguyên cách ly, `clear`, terminal chiếm hết màn hình (T10-T12 không cần Discord).

---

# TAKE 10 — KS4: thu dữ liệu dễ mất (1:25) → `T10-ks4-volatile.mp4`

**Cửa sổ:** bố cục A — terminal chiếm hết màn hình.

```bash
./infra/s4_triage.sh volatile
```
**Mong đợi (~70-80 giây, phần lớn là chờ):** `Pslist` `Seconds 34.9, FINISHED, Rows 57` + 10 hàng
tiến trình; `NetstatEnriched` `Rows 42`; dưới `# Kết nối còn địa chỉ đích…` **đúng một dòng**
`Velociraptor.exe … Laddr 10.10.10.11 … Raddr 10.10.99.10 Rport 8000`; 5 dòng `LISTEN`;
`ProcessDump` 1 hàng + dòng upload `Bytes 56769887` kèm `Sha256`.
**Hỏng:** flow `ERROR` → đường về server phải còn, kiểm `Ago` của WIN-01 trên GUI.

- `00:00-00:12` chỉ có dòng tiêu đề rồi đứng im.
  > "Hai máy vẫn đang bị cách ly. Trước khi cài lại máy thì phải thu bằng chứng, theo thứ tự cái
  > nào dễ mất trước."
- `00:12-00:35` vẫn chờ Pslist, đừng gõ đừng cuộn.
  > "Dễ mất nhất là dữ liệu trong bộ nhớ: tiến trình đang chạy, và bảng kết nối mạng kèm tên tiến
  > trình và tài khoản mở từng kết nối."
- `~00:35` **(hiện khối Pslist)** trỏ `Rows 57` rồi rê qua `lsass.exe`, `services.exe`.
  > "Năm mươi bảy tiến trình, đọc thẳng từ máy đang chạy chứ không phải từ log."
- `~00:58` **(hiện dòng kết nối duy nhất)** trỏ `Raddr 10.10.99.10` rồi `Rport 8000`, 10 giây.
  > "Và đây là hiệu lực của việc cách ly: trên máy này chỉ còn đúng một kết nối ra ngoài, là tiến
  > trình Velociraptor nối về server ở 10.10.99.10 cổng 8000. Mọi kết nối khác đã bị chặn."
- `~01:08` rê nhanh qua 5 dòng `LISTEN`.
  > "Cổng đang nghe vẫn liệt kê bình thường, cách ly không làm mù công cụ."
- `~01:14` **(hiện khối ProcessDump)** trỏ `Bytes 56769887`.
  > "Rồi dump bộ nhớ một tiến trình, năm mươi tư megabyte, kéo thẳng về server."
- `~01:20` trỏ cột `Sha256` 5 giây.
  > "File dump trên server có SHA256 đi kèm, để sau chứng minh file không bị sửa."

---

# TAKE 11 — KS4: gói triage và chuỗi bằng chứng (55 s) → `T11-ks4-triage.mp4`

**Cửa sổ:** bố cục A — terminal chiếm hết màn hình.

```bash
./infra/s4_triage.sh triage
```
**Mong đợi (13 giây):** mục 1 `Windows.Collectors.File` WIN-01 `FINISHED Rows 410`; bốn dòng mẫu có
`SourceFileSha256` (SAM, System.evtx, Security.evtx 20,9 MB, Sysmon 37,8 MB); dòng tổng
`{"FileCount":208,…,"TotalMB":"95.52 MB"}`; mục 2 `Timeline.MFT` DC01 `828`; mục 3 `Evtx` WIN-01
`43`; mục 4 `Evtx` DC01 `133`. Số file/MB **tăng mỗi lượt** (24/11: 203 file, 88,42 MB) — đọc số
trên màn hình. **Hỏng:** 0 file → flow chưa xong, mở lại flow trên GUI.

- `00:00-00:08` Enter, các mục in dần, chưa động chuột.
  > "Tiếp theo là gói triage trên đĩa: toàn bộ log sự kiện EVTX, prefetch, và file SAM."
- `00:08-00:18` trỏ dòng có `…\config\SAM` 8 giây.
  > "File SAM thì Windows đang giữ, không copy thường được, nên artifact này đọc trực tiếp qua
  > NTFS thô."
- `00:18-00:28` trỏ `{"FileCount":208,…,"TotalMB":…}`.
  > "Mười ba giây, hơn hai trăm file, <đọc số trên màn hình> megabyte."
- `00:28-00:40` rê qua cột `SourceFileSha256` của bốn dòng mẫu.
  > "Mỗi file lên server đều mang cột SourceFileSha256 — hash tính tại máy nguồn, không phải tính
  > lại sau khi tải về. Đó là chuỗi bằng chứng."
- `00:40-00:52` trỏ mục 2, 3, 4 mỗi mục 4 giây.
  > "Cùng lượt còn lấy bảng MFT của DC01 và log sự kiện đã giải mã sẵn của cả hai máy, tất cả nằm
  > trên server, mở xem hay tải về đều được mà không đụng lại máy nạn nhân."

---

# TAKE 12 — KS4: dòng thời gian (1:00) → `T12-ks4-timeline.mp4`

**Cửa sổ:** bố cục A — terminal chiếm hết màn hình.

```bash
./infra/s4_triage.sh timeline
column -s, -t "$(ls -t evidence/KS4/KS4-timeline-*.csv | head -1)" | cut -c1-150 | head -30
```
**Mong đợi:** `Đã dựng timeline -> …csv (34 dòng)` (số dòng tăng theo số lượt chạy trong ngày);
bảng xếp theo thời gian, cột `Host` có cả hai máy, đọc được `powershell` → `net user /domain` →
`Security-4624 src=10.10.10.11` → `wmic` → `vssadmin` → `netsh ipsec … VelociraptorQuarantine`.
Cột `Time` là **giờ UTC** (11:19Z = 18:19); dòng `wmic` đã được script che thành
`password:***REDACTED***` nên chiếu an toàn. **Hỏng:** `(0 dòng)` → chạy T10/T11 trước đã.

- `00:00-00:14` Enter lệnh 1, chờ dòng `Đã dựng timeline -> …`.
  > "Dòng thời gian này dựng lại chỉ từ dữ liệu đã nằm trên server, không hỏi lại máy nạn nhân một
  > câu nào."
- `00:14-00:22` gõ lệnh 2 **chậm, rõ**, Enter — bảng hiện ngay.
- `00:22-00:40` rê từ dòng đầu xuống, dừng 4 giây ở `net user /domain`, `wmic`, `4624`, `vssadmin`.
  > "Đọc từ trên xuống: dò tài khoản trên WIN-01, wmic gọi sang DC01, phiên đăng nhập 4624 trên
  > DC01, rồi vssadmin xoá shadow copy."
- `00:40-00:52` trỏ cột `Time` rồi cột `Host`.
  > "Hai máy ở hai vùng mạng khác nhau nhưng ghép được vào một dòng thời gian vì cùng đồng bộ giờ
  > từ FW01 — cột này là giờ UTC."
- `00:52-01:00` trỏ hàng cuối `netsh ipsec … VelociraptorQuarantine`.
  > "Dòng cuối là lúc máy bị cách ly. Từ đây có cài lại WIN-01 thì vẫn điều tra được."

---

# TAKE 13 — KS4: máy không cài được agent (55 s) → `T13-ks4-offline.mp4`

**Cửa sổ:** bố cục A — terminal chiếm hết màn hình.

```bash
./infra/s4_triage.sh offline
./infra/s4_triage.sh check
```
**Mong đợi:** bốn dòng `[INFO] … Collected n rows for Linux.Sys.Users / NetstatEnriched /
Services / Pslist`, `Container hash …`, `Collection completed in 719.909229ms`, rồi
`# Import: {"ClientId":"C.a6bd4d56…","TotalRows":258,…}`, `PslistRows 193`, `UserRows 26`,
`SvcRows 33`, `NetRows 6`; `check` ra bốn `[OK]` rồi `KS4 ĐẠT!`. `offline` chỉ mất 17 giây.
**Hỏng:** `[MISS] 4. Offline` → gói chưa nạp xong, chạy lại `offline`.

- `00:00-00:08` Enter lệnh 1, log collector in dần.
  > "Còn FW01 là firewall, không cài agent lên đó."
- `00:08-00:18` rê qua bốn dòng `Collected … rows`.
  > "Velociraptor có gói offline collector: server sinh một file chạy độc lập, mang sang máy đó
  > chạy một lần rồi nạp kết quả về."
- `00:18-00:24` trỏ `Container hash …` rồi `Collection completed in 719…ms`.
  > "Gói kết quả có hash riêng, cả lượt thu trên máy đó chưa tới một giây."
- `00:24-00:36` **(hiện `# Import:`)** trỏ `TotalRows 258` rồi bốn dòng `…Rows`.
  > "Nạp vào server thành một client ảo tên fw01, hai trăm năm mươi tám hàng: một trăm chín mươi ba
  > tiến trình, hai mươi sáu người dùng, ba mươi ba service, sáu kết nối mạng. Client này không bao
  > giờ tự nối tới server nên mục last seen của nó là ngày cũ — nó chỉ là chỗ chứa dữ liệu mang về."
- `00:36-00:42` gõ lệnh 2 **chậm**, Enter.
- `00:42-00:55` trỏ bốn dòng `[OK]` rồi `KS4 ĐẠT!`.
  > "Vậy là ba mức thu dữ liệu: trong bộ nhớ, trên đĩa, và máy không có agent — đều có hash đi kèm
  > và đều nằm trên server."

**Trước T14 (không quay):** gỡ cách ly, dọn KS1, rồi mở ảnh biểu đồ:
```bash
./infra/s1_ransom.sh release
./infra/s1_ransom.sh check
./infra/s1_ransom.sh cleanup
explorer.exe evidence/KB3/charts/kb3-3a-latency.png
```
`Mong đợi:` `release` in `445 … True`; `check` in 5 dòng `[OK]` rồi `KS1 ĐẠT!`; lệnh cuối mở ảnh
bằng trình xem ảnh của Windows (terminal có in `exit=1` cũng kệ, explorer luôn trả về vậy).
`Hỏng:` không cửa sổ ảnh nào mở ra → mở File Explorer, dán đường dẫn sau vào thanh địa chỉ rồi mở
`kb3-3a-latency.png`:
`\\wsl.localhost\Ubuntu\home\m321\02_school\IDPS\lth_IDS_IPS\project\evidence\KB3\charts`
Cuối cùng phóng to cửa sổ ảnh hết màn hình.

---

# TAKE 14 — Độ trễ cảnh báo: 91 giây xuống 4 giây (40 s) → `T14-do-tre.mp4`

**Cửa sổ:** chỉ cửa sổ xem ảnh, phóng to; không có terminal trong khung. Take này không gõ lệnh,
chỉ rê chuột trên ảnh.

**Trên ảnh có 4 cột**, trái sang phải: `A — EVTX, freq=15s (mặc định)` **91.2s**; `B — EVTX,
freq=1s` **98.2s**; `C — EVTX, freq=1s + gom lô 5s` **23.6s**; `D — ETW + gom lô 5s` **4.0s**. Mỗi
cột chia bốn màu; cam là `Tc−T1 đọc log theo chu kỳ`, xanh lá là `T2−Tc client gom lô + mạng` —
hai khúc này chiếm gần hết.

- `00:00-00:08` giữ ảnh, chưa trỏ.
  > "Phần cuối là đo, vì nói một tính năng chạy nhanh thì phải có số."
- `00:08-00:18` trỏ số **91.2s** trên đỉnh cột A rồi rê xuống nhãn `EVTX, freq=15s (mặc định)`.
  > "Độ trễ từ lúc sự kiện xảy ra tới lúc cảnh báo ra ngoài: với cấu hình mặc định là chín mươi mốt
  > giây."
- `00:18-00:27` trỏ đỉnh cột B (**98.2s**) rồi rê sang đỉnh cột C (**23.6s**).
  > "Chỉ hạ chu kỳ đọc log xuống một giây thì không nhanh hơn, còn chậm hơn chút ít, vì phần chiếm
  > nhiều nhất là khúc xanh lá: client gom sự kiện theo lô rồi mới gửi. Hạ tham số gom lô xuống năm
  > giây mới cắt được, còn hai mươi ba giây."
- `00:27-00:40` trỏ đỉnh cột D (**4.0s**).
  > "Đổi tiếp sang đọc bằng ETW thì còn bốn giây — đó là lý do cảnh báo ở kịch bản trước về Discord
  > trong vài giây."

**Trước T15:** đóng cửa sổ ảnh, về terminal, bố cục A.

---

# TAKE 15 — Cách viết truy vấn quyết định tải (45 s) → `T15-chi-phi-vql.mp4`

**Cửa sổ:** bố cục A — terminal chiếm hết màn hình.

```bash
cat evidence/KB1/o3-server-*.txt evidence/KB1/o3-win01-*.txt
```
**Mong đợi:** phần đầu (VR-SRV, 208 tiến trình) `LET procs = …` **7.91 s** và `LET procs <= …`
**0.24 s**; phần sau (WIN-01 qua flow) `DurationMs 226.5` với `PluginsCalled 56`, và `25.07` với
`PluginsCalled 1`. **Hỏng:** không có file → `ls evidence/KB1/o3-*` xem tên thật.

- `00:00-00:04` Enter, cả file in ra ngay.
- `00:04-00:20` trỏ `7.91` rồi `0.24`, mỗi số 6 giây.
  > "Cùng một câu hỏi tiến trình cha của mỗi tiến trình, chạy trên server với hai trăm lẻ tám tiến
  > trình: viết LET với dấu bằng mất bảy phẩy chín giây, viết với dấu nhỏ hơn bằng còn không phẩy
  > hai bốn giây."
- `00:20-00:36` trỏ `PluginsCalled 56` / `226.5` rồi `PluginsCalled 1` / `25.07`.
  > "Lý do nằm ở log của flow chạy trên WIN-01: bản dấu bằng gọi plugin pslist năm mươi sáu lần,
  > bản kia gọi một lần — hai trăm hai mươi sáu mili giây so với hai mươi lăm."
- `00:36-00:45` giữ yên màn hình.
  > "Nên khi viết luật chạy liên tục trên máy trạm, cách viết câu truy vấn quyết định tải."

---

# Xong buổi A

```bash
./infra/s3_assess.sh clean
./infra/win_build.sh stop win02
./infra/win_build.sh stop win01
./infra/win_build.sh stop dc01
```
Giữ FW01 và VR-SRV nếu quay buổi B ngay.

**15 file:** `T01-so-do-mang`, `T02-clients`, `T03-ks3-hunt` (ba file đã có), `T04-ks3-stack`,
`T05-ks3-vql`, `T06-ks3-check`, `T07-ks1-run`, `T08-ks1-scope`, `T09-ks1-turn2`,
`T10-ks4-volatile`, `T11-ks4-triage`, `T12-ks4-timeline`, `T13-ks4-offline`, `T14-do-tre`,
`T15-chi-phi-vql`.

**Buổi B (KS2 + KS5):** tắt ba máy Windows, **chờ ít nhất 5 phút** rồi chạy `s2_ioc.sh hunt`, sau
đó bật WEB01, DB01, Kali. Số đo ở `docs/huong_dan_quay.md` phần 2.
