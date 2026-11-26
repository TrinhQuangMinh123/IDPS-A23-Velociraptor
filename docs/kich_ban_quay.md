# Kịch bản quay — buổi A (15 take, ~15 phút)

## Quy ước đọc file này

- **Ở:** mỗi take ghi rõ quay cửa sổ nào. Chỉ có ba chỗ: **terminal WSL**, **Firefox**, **cửa sổ
  xem ảnh của Windows**. **Không take nào đụng vào cửa sổ VMware** — năm máy ảo chỉ bị điều khiển
  gián tiếp bằng lệnh gõ trong terminal WSL, không mở console máy nào.
- **Chuột:** trong lúc quay chỉ **rê để chỉ**, **không bấm**, không bôi đen, không cuộn (trừ chỗ
  mốc giây bảo cuộn). Take duy nhất có thao tác bàn phím khi đang quay là T05 (`Ctrl+Enter`).
- Dòng `>` là **lời đọc**, lồng sau bằng Clipchamp. Dòng thường là **việc làm trên màn hình**.
- Khối **Trước Tnn** là chuẩn bị giữa hai take — **không quay**.
- Output phần lớn là **JSONL**: `Rows 57` trong file này = mảnh `"Rows":57` trên màn hình, và
  "cột" nghĩa là **khoá JSON**. Bảng thật chỉ có ở T04, T06, T08 mục 4, T12, T15.

## Ba bố cục cửa sổ

| | Sắp thế nào | Take dùng |
|---|---|---|
| **A** | terminal WSL chiếm hết màn hình | T04, T06, T08-T13, T15 |
| **B** | terminal 2/3 trên hết chiều ngang, Discord 1/3 dưới (đã cuộn tới tin mới nhất) | T07 |
| **C** | Firefox phóng to hết màn hình | T05 |

T14 dùng cửa sổ xem ảnh của Windows. Ở bố cục A và B, `tput cols` phải **≥ 150** (output rộng
nhất 305 cột).

## Đặt một lần

1. Terminal: `clear` (lịch sử có mật khẩu) và bấm **`Esc`** để tắt thanh tìm Ctrl+F — ba video thử
   đều dính thanh `client | 1 trên 2 kết quả` ở đáy.
2. Đứng ở **gốc dự án**: `cd ~/02_school/IDPS/lth_IDS_IPS/project`, `pwd` phải kết thúc bằng
   `/project` (không phải `/project/infra`).
3. Snipping Tool: chọn vùng quay cả màn hình **một lần**, giữ nguyên cho mọi take.
4. Không để lên hình: `infra/build/secrets.env`, log artifact `Custom.Velolab.Alert.Discord`.
5. Quay xong đổi tên file ngay (Snipping Tool lưu ở `C:\Users\Minh\Videos\Screen Recordings`).

## Trạng thái lab

5 VM đang chạy, 3 client Windows online. Bảng sự kiện còn nguyên — **không chạy lại**
`s1_ransom.sh prep`. Mồi KS1 trên DC01 `txt=200 locked=0`; KS3 đã plant (WIN-01 + DC01 đủ 5 mục,
WIN-02 sạch); hunt KS3 đang dùng `H.DC3EAIBUCRIGC` (`cat evidence/KS3/.last_hunt`).
GUI `https://127.0.0.1:8889`, user `admin`. DC01 còn 10 ngày dùng thử.

Kiểm đường hầm GUI trước khi tới T05:
```bash
curl -sk -o /dev/null -w '%{http_code}\n' https://127.0.0.1:8889/app/index.html
nohup bash infra/t11_vr_server.sh gui > /tmp/gui.log 2>&1 &
```
`401` = sống, khỏi chạy lệnh hai. `000` = chết, chạy lệnh hai, đợi 5 giây, gõ lại lệnh một.

---

# T01 · Sơ đồ mạng · 35 s · `T01-so-do-mang.mp4` ✔ ĐÃ QUAY

File `Screen Recording 2026-11-25 203007.mp4` (23 s), chỉ đổi tên. Sơ đồ không ghi IP nên các dải
mạng nói bằng lời.

- "Đồ án A23 nhóm 3: dùng Velociraptor làm giải pháp Endpoint Protection."
- "Lab là mạng doanh nghiệp nhỏ trên VMware, bốn vùng: USER cho máy người dùng, SERVER cho máy chủ
  nội bộ, DMZ cho web server, SOC cho máy giám sát. Mọi luồng giữa các vùng đều qua firewall FW01."
- "Kali nằm ngoài vùng WAN, đóng vai kẻ tấn công. Velociraptor server đặt trong SOC."

---

# T02 · Ba máy đang được giám sát · 30 s · `T02-clients.mp4` ✔ ĐÃ QUAY

File `Screen Recording 2026-11-25 203557.mp4` (23 s). Chỉ quay lại nếu muốn bỏ thanh Ctrl+F ở đáy.

- "Ba máy Windows có cài agent: WIN-01, WIN-02 ở vùng USER và DC01 là máy chủ miền ở vùng SERVER —
  cả ba chấm xanh, đang check-in về server."
- "Ba dòng còn lại đang tắt: WEB01 và DB01 để dành buổi sau, còn dòng fw01 không phải agent mà là
  gói dữ liệu thu offline từ firewall rồi nhập ngược vào server — take gần cuối sẽ làm việc đó."
- "Nên mọi câu hỏi phía sau đều hỏi thẳng xuống máy thật, không phải đọc log đã gom sẵn."

---

# T03 · KS3: một hunt xuống cả ba máy · 60 s · `T03-ks3-hunt.mp4` ✔ ĐÃ QUAY

File `Screen Recording 2026-11-25 204345.mp4` (60 s): trang `#/hunts` rồi terminal đã chạy xong
`./infra/s3_assess.sh hunt`. Quay lại thì: Enter → chờ 52-103 s → quay màn hình kết quả.

**Đúng:** ba dòng `"Online":true` → `KS3 hunt: tạo hunt 6 artifact trên os='windows'` →
`Đã xong 3/3 máy` → `Scheduled 3, Finished 3, Errors 0` → hai dòng `Seconds` 8-16 và một dòng
**40-95** (DC01). Ba lượt đo: `8,78/11,68/50,59`; `15,47/15,12/94,50`; `11,80/11,65/69,91`.
**Sai:** `WIN-02 không online trong 5 phút qua` → lệnh dừng ngay; mở Firefox
`https://127.0.0.1:8889/app/index.html?org_id=root#/search/all`, dòng `WIN-02` phải có **chấm
tròn xanh** ở cột thứ hai, rồi chạy lại.

- "Tình huống thứ nhất: không có cảnh báo nào, chỉ có nghi vấn một máy vùng USER đã bị cài gì đó."
- "Đây là đánh giá xâm nhập: phải tự đi tìm khi chưa biết dấu vết ở đâu, nên em hỏi cả ba máy cùng
  lúc bằng một hunt gom sáu artifact: scheduled task, service, WMI subscription, nhóm quản trị cục
  bộ, danh sách người dùng và prefetch."
- "Em không chỉ định máy nào, điều kiện chỉ là hệ điều hành Windows."
- "Ba máy đều trả lời, không máy nào lỗi. Hai máy Windows 10 xong trong khoảng mười giây; DC01 mất
  <đọc số trên màn hình> giây vì riêng artifact service em bật thêm băm SHA256 và kiểm chữ ký số
  từng file thực thi — cái giá để lát nữa lọc được theo chữ ký."

---

# T04 · KS3: lọc nhiễu ba tầng · 1:25 · `T04-ks3-stack.mp4`

**Ở:** terminal WSL, bố cục A. **Chuột:** chỉ rê, không bấm.

```bash
./infra/s3_assess.sh stack
```
**Đúng (2,7 giây, 17 dòng):** sáu dòng `RawRows` — task `492`, service `623`, WMI `5`,
LocalAdmins `7`, AllUsers `29`, prefetch `372` (tổng 1.528) → `Tasks_sau_stack=9`,
`Services_sau_stack=18`, `WMI_sau_stack=1`, `LocalAdmins_sau_stack=1`, `AllUsers_sau_stack=4`,
`Prefetch_sau_stack=23` → `Tasks_unsigned_hoac_ProgramData=1`, `Services_unsigned=2`,
`Prefetch_Public_or_ProgramData=1` → `Đã lưu CSV…`. Màn hình **chỉ có số, không có tên mục** (tên
để dành T06). Hai số prefetch **trôi theo từng lượt hunt** (lượt trước ra `368`/`25`) — đọc số
đang hiện; các số còn lại cố định.
**Sai:** mọi dòng `=0` → hunt chưa xong hoặc sai mã hunt, chạy lại T03.

- `00:00` Enter, đưa chuột ra mép phải cho khỏi che chữ.
  > "Kết quả thô thì không dùng được: gần năm trăm scheduled task, hơn sáu trăm service, hơn ba
  > trăm bản ghi prefetch."
- `00:03-00:12` rê dọc sáu dòng `RawRows`, dừng 2 giây ở `492`, `623`, `372`.
- `00:12-00:18` dừng chuột ở dòng `# --- Tầng 2 (vắng trên WIN-02) & Tầng 3 … ---`.
  > "Nên em lọc ba tầng. Tầng một là số thô vừa đọc."
- `00:18-00:30` giữ chuột ngay chữ `vắng trên WIN-02`.
  > "Tầng hai: bỏ hết những gì cũng có trên WIN-02 — máy chuẩn, cùng bản Windows, cùng cách cài,
  > không bị can thiệp."
- `00:30-00:39` trỏ `Tasks_sau_stack=9` → `Services_sau_stack=18` → `Prefetch_sau_stack=23`.
  > "Sau tầng hai: task còn chín, service còn mười tám, prefetch còn hai mươi ba."
- `00:39-00:52` trỏ `Tasks_unsigned_hoac_ProgramData=1` rồi `Services_unsigned=2`.
  > "Tầng ba lọc thêm hai tiêu chí: file không có chữ ký số hợp lệ, và đường dẫn người dùng ghi
  > được như ProgramData hay Users Public."
- `00:52-01:08` trỏ lần lượt năm dòng tầng 2-3 còn lại, mỗi dòng 3 giây.
  > "Còn lại một scheduled task không chữ ký, hai service không chữ ký, một WMI subscription, một
  > tài khoản quản trị, một prefetch chạy từ thư mục Public."
- `01:08-01:20` rê chậm từ cụm `RawRows` xuống dòng cuối.
  > "Từ hơn một ngàn năm trăm dòng xuống năm mục, chỉ bằng truy vấn, không ai đọc tay."

---

## Trước T05 — chuẩn bị, KHÔNG quay

**Bước A, ở terminal WSL:** đổ câu VQL ra màn hình và vào clipboard Windows.
```bash
cd ~/02_school/IDPS/lth_IDS_IPS/project
hid=$(cat evidence/KS3/.last_hunt)
awk '/LET all_tasks/,/ORDER BY HostCount/' infra/s3_assess.sh > /tmp/ks3.raw
sed -e "s/\$hid/$hid/" -e "s#\$TASKS_SRC#Windows.System.TaskScheduler/Analysis#" -e 's/" > .*$//' /tmp/ks3.raw > /tmp/ks3.vql
cat /tmp/ks3.vql
clip.exe < /tmp/ks3.vql
echo "$hid"
```
`Đúng:` 9 dòng VQL; dòng 2 có `hunt_id='H.DC3EAIBUCRIGC'` — **mã thật, không còn chữ `$hid`** — và
dòng cuối `ORDER BY HostCount` **không còn dấu `"`**. Dòng `echo` in lại mã hunt để chép sang URL.
`Sai:` `No such file or directory` → đang đứng trong `infra/`, gõ lại dòng `cd`. Còn thấy `$hid` →
`.last_hunt` rỗng, chạy `./infra/s3_assess.sh hunt`.

**Bước B, ở Firefox:** gõ địa chỉ này vào thanh địa chỉ (thay `H.…` bằng mã vừa `echo`):
```
https://127.0.0.1:8889/app/index.html?org_id=root#/fullscreen/hunts/H.DC3EAIBUCRIGC/notebook
```
**Phải có đủ `https://`** — thiếu nó Firefox gọi http và ra trang `Không thể kết nối`. Ra trang đó
mà đã gõ `https://` thì đường hầm chết, xem khối lệnh ở mục **Trạng thái lab**.
Trang trắng thì bỏ chữ `fullscreen/`: `…#/hunts/H.…/notebook` (có thêm menu trái, ô VQL vẫn vậy).

**Bước C, 3 cái bấm trong Firefox.** Notebook mở ra có sẵn 6 ô, mỗi ô một artifact của hunt,
đều là `SELECT * FROM source(...) LIMIT 50` — bảng rất rộng, không dùng. Đè lên **ô trên cùng**:

1. Bấm **ô trên cùng** (ô có dòng `# Windows.System.TaskScheduler/Analysis`) → thanh nút hiện ra
   phía trên ô.
2. Trên thanh đó bấm nút **bút chì** (`Edit Cell`) → khung soạn chữ mở ra.
3. Bấm vào trong khung soạn → `Ctrl+A` → `Ctrl+V`. **Dừng tay ở đây, không chạy.**

Rồi `F11` cho toàn màn hình. `Đúng trước khi bấm Record:` khung soạn hiện 9 dòng VQL, dòng đầu
`LET all_tasks <=`, dòng cuối `ORDER BY HostCount`, **chưa có bảng nào bên dưới**. (5 ô kia nằm
dưới mép màn hình, kệ nó; muốn sạch hẳn thì bấm từng ô rồi bấm nút thùng rác `Delete Cell`.)

---

# T05 · KS3: câu VQL làm việc lọc · 50 s · `T05-ks3-vql.mp4`

**Ở:** Firefox, bố cục C. **Chuột:** chỉ rê. **Bàn phím:** đúng một lần `Ctrl+Enter` ở giây 30.

**Đúng khi bấm `Ctrl+Enter`:** khung soạn đóng lại, 2-3 giây sau hiện bảng **9 hàng × 6 cột**
`TaskName | Command | UserId | Trusted | Hosts | HostCount`, mỗi hàng một dòng chữ. Tám hàng đầu
là task DC01 (`trusted` hoặc trống); **hàng 9** là `\VelolabUpdater`,
`c:\programdata\velolabsvc\svc.exe`, `untrusted`, `WIN-01.velolab.local; DC01.velolab.local`, `2`
(nằm cuối vì `ORDER BY HostCount` tăng dần).
**Sai:** bảng 0 hàng → dán thiếu mã hunt. Chữ đỏ `ERROR:` dưới ô → đoạn dán bị cắt. Cả hai: dừng
quay, bấm `Edit Cell` xem lại.

- `00:00-00:10` không làm gì, để nguyên 9 dòng VQL trên màn hình.
  > "Cả việc lọc vừa rồi chỉ là một câu truy vấn, và đây là nó, chạy trong notebook của chính
  > Velociraptor."
- `00:10-00:18` rê chuột tới dòng đầu `LET all_tasks <=`, giữ yên ở đó.
  > "Dòng đầu lấy toàn bộ kết quả hunt về và giữ lại một lần. Dấu nhỏ hơn bằng nghĩa là tính trước,
  > chạy một lần; viết dấu bằng thì câu con bị gọi lại cho từng hàng."
- `00:18-00:23` rê xuống dòng `LET win02_tasks <= … WHERE Fqdn =~ '^WIN-02'`.
  > "Dòng thứ hai là danh sách task của máy chuẩn WIN-02."
- `00:23-00:30` rê xuống dòng `WHERE NOT (TaskName IN win02_tasks.TaskName)`.
  > "Dòng WHERE NOT chính là tầng hai: giữ lại task không có trong danh sách máy chuẩn."
- `00:30` **bấm `Ctrl+Enter`**, bỏ tay khỏi chuột, chờ bảng hiện.
  > "Chạy ô đó."
- `00:33-00:50` rê xuống **hàng thứ 9, hàng dưới cùng**, dừng ở ba ô của đúng hàng đó, mỗi ô 4
  giây: ô cột `TaskName` (`\VelolabUpdater`) → ô cột `Trusted` (`untrusted`) → ô cột `HostCount`
  (`2`).
  > "Chín hàng, và hàng cuối là thứ cần tìm: VelolabUpdater, file không có chữ ký số hợp lệ, có mặt
  > trên hai máy. Bảng vẫn còn cột chữ ký và cột đếm số máy, nên tầng ba chỉ là lọc tiếp trên chính
  > bảng này."

**Trước T06:** `F11` thoát toàn màn hình, chuyển sang terminal WSL, bố cục A.

---

# T06 · KS3: đủ 5 trên 5 · 45 s · `T06-ks3-check.mp4`

**Ở:** terminal WSL, bố cục A. **Chuột:** chỉ rê.

```bash
./infra/s3_assess.sh check
```
**Đúng (1-2 giây):** năm khối `[OK] 1.`…`[OK] 5.` kèm dòng dữ liệu thật (`\VelolabUpdater`,
`VelolabSvc`, `VelolabFilter`, `svc_backup`, `VELOLAB_RUN.EXE` ở `C:\USERS\PUBLIC`) →
`Tong_muc_tim_duoc=5/5` → dòng `# Kiểm WIN-02 sạch (…)` **không có dòng nào bên dưới** →
`KS3 ĐẠT: tìm đủ 5/5 mục!`. `[OK] 2.` có hai dòng (WIN-01 và DC01); hai dòng của `[OK] 4.` có kèm
đường dẫn file CSV ở đầu dòng (do `grep` in tên file) — bình thường.
**Sai:** `KS3 mới tìm được n/5` → xem `evidence/KS3/KS3-stack-summary-*.txt` thiếu ở tầng nào.

- `00:00-00:06` Enter, để kết quả hiện xong mới động chuột.
  > "Năm mục này em tự đặt lên WIN-01 và DC01 trước khi quay, nên biết đáp án để đối chiếu."
- `00:06-00:26` rê lần lượt năm dòng `[OK]`, mỗi dòng 4 giây.
  > "Task VelolabUpdater, service VelolabSvc, WMI subscription VelolabFilter, tài khoản svc_backup,
  > và prefetch của VELOLAB_RUN.EXE chạy từ thư mục Users Public — đủ năm trên năm."
- `00:26-00:32` dừng ở `Tong_muc_tim_duoc=5/5`.
- `00:32-00:43` dừng ở dòng `# Kiểm WIN-02 sạch…` rồi rê xuống khoảng trống ngay dưới nó.
  > "WIN-02 đã được quét và không có dòng nào — đã quét và không thấy dấu vết, khác hẳn máy không
  > trả lời kết quả."

---

## Trước T07 — chuẩn bị, KHÔNG quay

Ở terminal WSL:
```bash
./infra/s3_assess.sh clean
./infra/win_build.sh ps dc01 infra/remote/win/atomic_ks1.ps1 decoy-count
```
`Đúng:` `Đã dọn sạch KS3…` và `dir=C:\Velolab\share txt=200 locked=0`. Chưa ra `txt=200` thì
**chưa quay T07**: chạy `./infra/s1_ransom.sh prep` (~2 phút) rồi kiểm lại.
Xong thì `clear`, `Esc`, kéo cửa sổ Discord vào 1/3 dưới màn hình, cuộn Discord xuống tin mới nhất.

---

# T07 · KS1: tấn công, cảnh báo, cô lập · 2:50 · `T07-ks1-run.mp4`

**Ở:** terminal WSL **và** Discord cùng khung hình, bố cục B. Không alt-tab, không che khung nào.
**Chuột:** chỉ rê, nhưng có đi qua lại giữa hai khung.
**Không cắt được ở giữa** — một lệnh chạy liên tục qua bốn bước. Mốc giây lấy từ lượt thử (2:42),
lệch ±10 giây là bình thường, bám theo dòng chữ hiện ra chứ đừng bám đồng hồ.

```bash
./infra/s1_ransom.sh run
```
**Đúng — Discord về 8 tin, không phải 1:** 2 tin `[critical][RecoveryInhibit]` (luật của nhóm, đọc
ETW — một cho `cmd.exe /c vssadmin…`, một cho `vssadmin.exe`); 4 tin `[high] Explicit Logon Attempt
(Susp Proc) - Possible Mimikatz PrivEsc` (Sigma bắt bước nhảy ngang — **phải nói rõ đó là tên có
sẵn của luật, lab không có Mimikatz**); 2 tin `[high] Shadow Copies Deletion…` (Sigma đọc file log
nên chậm hơn 23-26 giây).
Terminal: `TcpTestSucceeded : True` → `# Cảnh báo RecoveryInhibit nhận được: 1` + hàng CSV
`HttpStatus 200` → `Thoi_gian_tu_lateral_toi_co_lap_s=37.28` rồi
`Thoi_gian_tu_inhibit_toi_co_lap_s=31.05` (dấu **chấm** thập phân, dòng `lateral` in **trước**) →
`TcpTestSucceeded : False` → hai dòng `{"Host":"WIN-01","Ago":-0.94…}` (giá trị âm hoặc gần 0) →
`txt=200 locked=0` → `KS1 Lượt 1 hoàn tất!`. Script **không in con số độ trễ** nào (chỉ in epoch).
**Sai:** `HttpStatus 500` → NAT VMware chết, dừng quay, xem điều kiện 1 trong
`docs/huong_dan_quay.md`. Quá 180 giây không cảnh báo → lệnh tự dừng với
`Chưa thấy cảnh báo RecoveryInhibit từ DC01!`.

- `00:00-00:15` chỉ có `# --- 445 từ WIN-01 -> DC01 trước tấn công ---` rồi đứng im.
  > "Tình huống thứ hai: chuỗi tấn công đang diễn ra, máy người dùng WIN-01 đã bị chiếm."
- `~00:15` **(hiện `TcpTestSucceeded : True`)** dừng chuột ở chữ `True`, 4 giây.
  > "Trước tấn công, từ WIN-01 mở được cổng 445 sang DC01 — nhớ chỗ này để lát so lại."
- `~00:19` **(hiện `Bước 1 (recon)`)** dừng ở tên `svc_backup` trong danh sách tài khoản miền.
  > "Bước một, kẻ tấn công dò tài khoản và nhóm quản trị của miền."
- `~00:22` **(hiện `Bước 2 (lateral)… (WMI)`)** dừng ở chữ `WMI`.
  > "Bước hai, nhảy ngang từ WIN-01 sang DC01 bằng WMI, dùng tài khoản vừa lấy được."
- `~00:28` **(hiện `Bước 3 … vssadmin.exe delete shadows /all /quiet`)** dừng ở cụm đó 8 giây.
  > "Bước ba, DC01 chạy vssadmin delete shadows, xoá toàn bộ bản sao lưu shadow copy — bước ngay
  > trước khi mã hoá, vì xoá rồi thì nạn nhân không phục hồi file được."
- `~00:36` **(hiện `Chờ cảnh báo [critical][RecoveryInhibit]…`)** đưa chuột **xuống khung Discord**,
  để yên.
  > "Luật phát hiện của em đọc bằng ETW chứ không chờ đọc file log, nên thấy tiến trình vssadmin
  > ngay lúc nó sinh ra."
- `~00:46 (±8 s)` **tin critical vào Discord** → rê qua chữ `critical` rồi tên tiến trình, 8 giây.
  > "Cảnh báo mức critical về Discord khoảng mười giây sau khi tiến trình vssadmin sinh ra."
- `~00:54` **(tin critical thứ hai)** dừng 4 giây rồi đưa chuột **lên lại khung terminal**.
  > "Hai tin vì cùng một hành vi do hai tiến trình dựng nên: cmd.exe gọi, rồi vssadmin.exe chạy."
- `~01:00` **(hiện `# Cảnh báo RecoveryInhibit nhận được: 1`)** dừng ở số `200` cột `HttpStatus`.
  > "Server xác nhận đã đẩy cảnh báo ra ngoài, mã HTTP hai trăm."
- `~01:05` **(hiện `Bước 4 (contain)` + hai khối `Cô lập`)** rê qua hai khối.
  > "Phản ứng: server gọi artifact cách ly xuống cả DC01 và WIN-01."
- `~01:15` đưa chuột **xuống Discord** 10 giây — nhóm tin `[high]` của Hayabusa đã về.
  > "Sau đó là các tin high của bộ luật Sigma qua Hayabusa: nhóm thứ nhất bắt bước nhảy ngang —
  > tên luật có chữ Possible Mimikatz là tên gốc của luật, không phải lab có Mimikatz; nhóm thứ hai
  > bắt đúng hành vi xoá shadow copy nhưng đọc từ file log nên chậm hơn khoảng mười lăm giây."
- `~01:35` **lên terminal**, (hiện hai dòng `Thoi_gian_…`) dừng ở từng số 5 giây.
  > "Từ lệnh xoá shadow copy tới lúc hai máy bị cách ly là <đọc số, lượt thử 31> giây; từ lệnh nhảy
  > ngang là <37> giây."
- `~01:48` **(hiện `# --- Kiểm 445 … TRONG khi cô lập ---`)** màn hình đứng im 20-30 giây, để yên.
- `~02:15` **(hiện `TcpTestSucceeded : False`)** dừng ở chữ `False` 6 giây.
  > "Kiểm bằng chính máy nạn nhân: trước tấn công nối được 445, trong lúc cách ly là False."
- `~02:25` **(hiện hai dòng `"Ago"`)** rê qua hai dòng.
  > "Nhưng hai máy vẫn online với server — luật cách ly chặn mọi hướng, chỉ chừa đường về
  > Velociraptor, nên vẫn điều tra tiếp được, khác với tắt máy hay rút mạng."
- `~02:35` **(hiện `txt=200 locked=0`)** dừng ở cụm đó 8 giây — hình quan trọng nhất buổi.
  > "Thư mục mồi hai trăm file trên DC01 vẫn nguyên, không file nào bị mã hoá. Chuỗi tấn công bị
  > cắt trước bước gây thiệt hại."
- `~02:45` **(hiện `KS1 Lượt 1 hoàn tất!`)** giữ 3 giây rồi dừng Record.

## Trước T08 — KHÔNG quay

Lấy số độ trễ thật để đọc lúc lồng tiếng (một dòng, dán nguyên):
```bash
python3 -c "import glob,os;f=max(glob.glob('evidence/KS1/KS1-run1-*.txt'),key=os.path.getmtime);L=open(f).read().splitlines();t0=[float(x.split('=')[1]) for x in L if x.startswith('T0_inhibit_srv=')][0];r=[x for x in L if x.startswith('RecoveryInhibit,')][0].split(',');T1,Tc,T2,T3=[float(v) for v in r[-6:-2]];print('lenh vssadmin -> Discord: %.1f s | tien trinh sinh ra -> Discord: %.1f s | client -> server: %.1f s'%(T3-t0,T3-T1,Tc-T1))"
```
`Đúng:` lượt thử ra `17,6 s | 10,5 s | 2,0 s`. **Giữ nguyên trạng thái cách ly.** Đóng/thu nhỏ
Discord, terminal về bố cục A (T08-T13 không cần Discord).

---

# T08 · KS1: khoanh vùng · 1:10 · `T08-ks1-scope.mp4`

**Ở:** terminal WSL, bố cục A. **Chuột:** chỉ rê; có một lần cuộn lên đầu bảng.

```bash
./infra/s1_ransom.sh scope
```
**Đúng (~13 giây):** mục 1 có 9 hàng `4624` của DC01, `"LogonType":3`, `"SrcIP":"10.10.10.11"`;
**mục 2 `System 7045` rỗng** (nhảy ngang bằng WMI nên không tạo service — PsExec mới sinh 7045);
mục 3 `{"Fqdn":"WIN-01…","Hits":7}` và `{"Fqdn":"DC01…","Hits":2}` + 10 hàng mẫu (`net user
/domain` → `WMIC.exe` → `vssadmin.exe`), **không hàng nào của WIN-02**; mục 4 in lại 4 tin Discord
dạng CSV. Cột `TimeCreated` in `null` ở cả hai bảng — **đừng trỏ vào nó**.
**Sai:** rỗng cả ba mục → mốc thời gian lệch, kiểm `evidence/KS1/.ks1_start` có số.

- `00:00-00:13` chỉ có dòng `KS1 scope: hunt Security 4624…`, để yên.
  > "Chặn được rồi thì phải trả lời: chuỗi này đã chạm tới những máy nào."
- `00:13-00:24` bảng hiện → **cuộn lên đầu**, dừng ở ba mã hunt trong dòng `# === KS1 Scope
  Hunts …`.
  > "Em hỏi ba câu cùng lúc trên cả ba máy: phiên đăng nhập mạng trong log Security, service mới
  > trong log System, và tiến trình mới trong Sysmon."
- `00:24-00:36` dừng ở `# 2. System 7045 dịch vụ mới:` rồi rê xuống chỗ trống ngay dưới nó.
  > "Câu thứ hai không có kết quả, và đó là kết quả có nghĩa: chuỗi này nhảy ngang bằng WMI chứ
  > không cài service. Nếu dùng PsExec thì ô này sẽ có dòng."
- `00:36-00:44` lên mục 1, dừng ở `"SrcIP":"10.10.10.11"`.
  > "Trên DC01 có phiên đăng nhập 4624 loại ba, đến từ đúng địa chỉ WIN-01."
- `00:44-00:52` xuống mục 3, dừng ở `"Hits":7` rồi `"Hits":2`.
  > "Tiến trình mới: WIN-01 bảy sự kiện, DC01 hai sự kiện."
- `00:52-01:04` rê qua 10 hàng mẫu, dừng ở `net user /domain`, `WMIC.exe`, `vssadmin.exe`.
  > "Đọc được luôn câu lệnh: dò tài khoản trên WIN-01, wmic gọi sang DC01, rồi vssadmin trên DC01."
- `01:04-01:12` rê một lượt khắp mục 3.
  > "WIN-02 đã quét và không có hàng nào. Phạm vi là hai máy, có bằng chứng chứ không phỏng đoán."

---

# T09 · KS1: phản ứng chậm thì mất gì · 55 s · `T09-ks1-turn2.mp4`

**Ở:** terminal WSL, bố cục A. **Chuột:** chỉ rê.

```bash
./infra/s1_ransom.sh turn2
```
**Đúng (36,6 giây):** `txt=200 locked=0` → `T0=…` và `T_end=…` (**tự trừ**; lượt thử cách nhau
`0,82 s`) → `txt=0 locked=200` → `{"Fqdn":"DC01…","LockedFiles":200}` → `{"MFT_Locked":800}`.
**Sai:** `locked=0` ở dòng thứ ba → decoy-impact không chạy, xem log PowerShell in ngay trên đó.

- `00:00-00:08` Enter; hiện `KS1 Lượt 2 (không phản ứng)…` rồi `txt=200 locked=0`, dừng ở cụm đó.
  > "Lượt hai giả sử không ai phản ứng kịp: vẫn hai trăm file đó, chạy luôn bước gây thiệt hại."
- `00:08-00:18` **(hiện `T0=` và `T_end=`)** dừng ở từng mốc 4 giây.
  > "Hai mốc cách nhau tám phần mười giây: hai trăm file bị đổi tên sang đuôi .locked trong chưa
  > tới một giây."
- `00:18-00:24` **(hiện `txt=0 locked=200`)** dừng 6 giây.
- `00:24-00:38` màn hình đứng im ~15 giây (hunt FileFinder) — để chuột yên, đừng gõ.
  > "Nghĩa là chờ tới lúc thấy file bị mã hoá mới phản ứng thì đã mất dữ liệu. Chỗ phải chặn là
  > bước xoá shadow copy, mà ở lượt một em có khoảng ba mươi giây để làm."
- `00:38-00:50` **(hiện `"LockedFiles":200` rồi `"MFT_Locked":800`)** dừng ở từng dòng 5 giây.
  > "Velociraptor vẫn dựng lại được hiện trường: đúng hai trăm file .locked, và bảng MFT ghi khoảng
  > tám trăm mốc thời gian thao tác file trên DC01."

**Trước T10:** giữ nguyên cách ly, `clear`.

---

# T10 · KS4: thu dữ liệu dễ mất · 1:25 · `T10-ks4-volatile.mp4`

**Ở:** terminal WSL, bố cục A. **Chuột:** chỉ rê.

```bash
./infra/s4_triage.sh volatile
```
**Đúng (~70-80 giây, phần lớn là chờ):** khối `Pslist` `{"Seconds":34.9…,"state":"FINISHED",
"Rows":57}` + 10 hàng tiến trình; khối `NetstatEnriched` `"Rows":42`; dưới `# Kết nối còn địa chỉ
đích…` **đúng một dòng** `{"Pid":…,"Name":"Velociraptor.exe",…,"Raddr":"10.10.99.10","Rport":8000,
"Status":"ESTAB"}`; 5 dòng `"Status":"LISTEN"`; khối `ProcessDump` 1 hàng + dòng upload
`{"Path":"fs:/clients/…/1436_spoolsv.exe.dmp","Bytes":56769887,"Sha256":"…"}` (`Bytes` đổi mỗi
lượt dump).
**Sai:** flow `ERROR` → đường về server phải còn. `Ago` chỉ có trong terminal, GUI không có cột
đó: mở Firefox `…#/search/all`, dòng `WIN-01` phải có **chấm tròn xanh** ở cột thứ hai (xanh =
server thấy client trong 15 phút; quá 15 phút đổi thành tam giác cảnh báo).

- `00:00-00:12` chỉ có dòng tiêu đề rồi đứng im.
  > "Hai máy vẫn đang bị cách ly. Trước khi cài lại máy thì phải thu bằng chứng, theo thứ tự cái
  > nào dễ mất trước."
- `00:12-00:35` vẫn chờ Pslist — đừng gõ, đừng cuộn.
  > "Dễ mất nhất là dữ liệu trong bộ nhớ: tiến trình đang chạy, và bảng kết nối mạng kèm tên tiến
  > trình và tài khoản mở từng kết nối."
- `~00:35` **(hiện khối Pslist)** dừng ở `"Rows":57` rồi rê qua `lsass.exe`, `services.exe`.
  > "Năm mươi bảy tiến trình, đọc thẳng từ máy đang chạy chứ không phải từ log."
- `~00:58` **(hiện dòng kết nối duy nhất)** dừng ở `"Raddr":"10.10.99.10"` rồi `"Rport":8000`,
  10 giây.
  > "Và đây là hiệu lực của việc cách ly: trên máy này chỉ còn đúng một kết nối ra ngoài, là tiến
  > trình Velociraptor nối về server ở 10.10.99.10 cổng 8000. Mọi kết nối khác đã bị chặn."
- `~01:08` rê nhanh qua 5 dòng `LISTEN`.
  > "Cổng đang nghe vẫn liệt kê bình thường, cách ly không làm mù công cụ."
- `~01:14` **(hiện khối ProcessDump)** dừng ở `"Bytes":56769887`.
  > "Rồi dump bộ nhớ một tiến trình, năm mươi tư megabyte, kéo thẳng về server."
- `~01:20` dừng ở khoá `"Sha256"` trong chính dòng đó, 5 giây.
  > "File dump trên server có SHA256 đi kèm, để sau chứng minh file không bị sửa."

---

# T11 · KS4: gói triage và chuỗi bằng chứng · 55 s · `T11-ks4-triage.mp4`

**Ở:** terminal WSL, bố cục A. **Chuột:** chỉ rê.

```bash
./infra/s4_triage.sh triage
```
**Đúng (13 giây):** mục 1 `Windows.Collectors.File` WIN-01 `"state":"FINISHED","Rows":410`; bốn
dòng mẫu có khoá `"SourceFileSha256"` (SAM, System.evtx, Security.evtx 20,9 MB, Sysmon 37,8 MB);
dòng tổng `{"FileCount":208,"TotalBytes":…,"TotalMB":"95.52 MB"}`; mục 2 `Timeline.MFT` DC01
`"Rows":828`; mục 3 `Evtx` WIN-01 `43`; mục 4 `Evtx` DC01 `133`. Số file/MB **tăng mỗi lượt** —
đọc số trên màn hình.
**Sai:** 0 file → flow chưa xong; đợi 30 giây rồi chạy lại chính lệnh đó (nó thu lại từ đầu).

- `00:00-00:08` Enter, các mục in dần, chưa động chuột.
  > "Tiếp theo là gói triage trên đĩa: toàn bộ log sự kiện EVTX, prefetch, và file SAM."
- `00:08-00:18` dừng ở dòng có `…\config\SAM`, 8 giây.
  > "File SAM thì Windows đang giữ, không copy thường được, nên artifact này đọc trực tiếp qua
  > NTFS thô."
- `00:18-00:28` dừng ở `{"FileCount":208,…,"TotalMB":…}`.
  > "Mười ba giây, hơn hai trăm file, <đọc số trên màn hình> megabyte."
- `00:28-00:40` rê qua khoá `"SourceFileSha256"` của bốn dòng mẫu.
  > "Mỗi file lên server đều mang khoá SourceFileSha256 — hash tính tại máy nguồn, không phải tính
  > lại sau khi tải về. Đó là chuỗi bằng chứng."
- `00:40-00:52` dừng ở mục 2, 3, 4, mỗi mục 4 giây.
  > "Cùng lượt còn lấy bảng MFT của DC01 và log sự kiện đã giải mã sẵn của cả hai máy, tất cả nằm
  > trên server, mở xem hay tải về đều được mà không đụng lại máy nạn nhân."

---

# T12 · KS4: dòng thời gian · 1:00 · `T12-ks4-timeline.mp4`

**Ở:** terminal WSL, bố cục A. **Chuột:** chỉ rê. Gõ hai lệnh, lệnh 2 gõ trong lúc quay.

```bash
./infra/s4_triage.sh timeline
column -s, -t "$(ls -t evidence/KS4/KS4-timeline-*.csv | head -1)" | cut -c1-150 | head -30
```
**Đúng:** `Đã dựng timeline -> …csv (34 dòng)` (số dòng tăng theo số lượt chạy trong ngày), rồi
bảng **4 cột `Time | Host | Source | Detail`** xếp theo thời gian: `powershell` → `net user
/domain` → `Security-4624 … src=10.10.10.11` → `wmic` → `vssadmin` → `netsh ipsec …
VelociraptorQuarantine`. `Time` là **giờ UTC** (11:19Z = 18:19). `vssadmin` **không đứng riêng một
dòng**: nó nằm trong hai dòng `DC01` nguồn `Microsoft-Windows-Sysmon/Operational-1`, đọc được đoạn
`img=C:\Windows\System32\vssadmin.exe`. Mật khẩu trong dòng `wmic` đã bị script thay bằng
`***REDACTED***` ngay trong file CSV nên chiếu an toàn.
**Sai:** `(0 dòng)` → chạy T10 và T11 trước đã.

- `00:00-00:14` Enter lệnh 1, chờ dòng `Đã dựng timeline -> …`.
  > "Dòng thời gian này dựng lại chỉ từ dữ liệu đã nằm trên server, không hỏi lại máy nạn nhân một
  > câu nào."
- `00:14-00:22` gõ lệnh 2 **chậm, rõ**, Enter — bảng hiện ngay.
- `00:22-00:40` rê từ dòng đầu xuống, dừng 4 giây ở `net user /domain`, `wmic`, `4624`,
  `vssadmin.exe`.
  > "Đọc từ trên xuống: dò tài khoản trên WIN-01, wmic gọi sang DC01, phiên đăng nhập 4624 trên
  > DC01, rồi vssadmin xoá shadow copy."
- `00:40-00:52` dừng ở tiêu đề cột `Time` rồi cột `Host`.
  > "Hai máy ở hai vùng mạng khác nhau nhưng ghép được vào một dòng thời gian vì cùng đồng bộ giờ
  > từ FW01 — cột này là giờ UTC."
- `00:52-01:00` dừng ở **hàng cuối còn nhìn thấy** (lệnh có `head -30` nên bảng dừng ở dòng 30;
  lượt thử dòng đó là `netsh ipsec static set policy name=VelociraptorQuarantine assign=y`). Nếu
  dòng 30 của bạn không phải netsh thì sửa `head -30` thành `head -40` rồi quay lại.
  > "Dòng cuối là lúc máy bị cách ly. Từ đây có cài lại WIN-01 thì vẫn điều tra được."

---

# T13 · KS4: máy không cài được agent · 55 s · `T13-ks4-offline.mp4`

**Ở:** terminal WSL, bố cục A. **Chuột:** chỉ rê. Gõ hai lệnh, lệnh 2 gõ trong lúc quay.

```bash
./infra/s4_triage.sh offline
./infra/s4_triage.sh check
```
**Đúng:** bốn dòng `[INFO] … Collected 26 rows for Linux.Sys.Users` / `6 … NetstatEnriched` /
`33 … Services` / `193 … Pslist`, rồi `Container hash …`, `Collection completed in 719.909229ms`,
rồi `# Import: {"ClientId":"C.a6bd4d56…","TotalRows":258,…}`, `{"PslistRows":193}`,
`{"UserRows":26}`, `{"SvcRows":33}`, `{"NetRows":6}`; lệnh 2 ra bốn `[OK]` rồi `KS4 ĐẠT!`.
`offline` mất 17 giây.
**Sai:** `[MISS] 4. Offline` → gói chưa nạp xong, chạy lại `offline`.

- `00:00-00:08` Enter lệnh 1, log collector in dần.
  > "Còn FW01 là firewall, không cài agent lên đó."
- `00:08-00:18` rê qua bốn dòng `Collected … rows`.
  > "Velociraptor có gói offline collector: server sinh một file chạy độc lập, mang sang máy đó
  > chạy một lần rồi nạp kết quả về."
- `00:18-00:24` dừng ở `Container hash …` rồi `Collection completed in 719…ms`.
  > "Gói kết quả có hash riêng, cả lượt thu trên máy đó chưa tới một giây."
- `00:24-00:36` **(hiện `# Import:`)** dừng ở `"TotalRows":258` rồi bốn dòng `…Rows`.
  > "Nạp vào server thành một client ảo tên fw01, hai trăm năm mươi tám hàng: một trăm chín mươi ba
  > tiến trình, hai mươi sáu người dùng, ba mươi ba service, sáu kết nối mạng. Client fw01 này
  > không bao giờ tự nối tới server — nó chỉ là chỗ chứa dữ liệu mang về, không phải một máy đang
  > được giám sát."
- `00:36-00:42` gõ lệnh 2 **chậm**, Enter.
- `00:42-00:55` dừng ở bốn dòng `[OK]` rồi `KS4 ĐẠT!`.
  > "Vậy là ba mức thu dữ liệu: trong bộ nhớ, trên đĩa, và máy không có agent — đều có hash đi kèm
  > và đều nằm trên server."

## Trước T14 — KHÔNG quay

Ở terminal WSL:
```bash
./infra/s1_ransom.sh release
./infra/s1_ransom.sh check
./infra/s1_ransom.sh cleanup
explorer.exe evidence/KB3/charts/kb3-3a-latency.png
```
`Đúng:` `release` in `445 … True`; `check` in 5 dòng `[OK]` rồi `KS1 ĐẠT!`; lệnh cuối mở ảnh bằng
trình xem ảnh của Windows (terminal in `exit=1` cũng kệ, explorer luôn trả về vậy). Phóng to cửa
sổ ảnh hết màn hình.
`Sai:` không cửa sổ ảnh nào mở ra → mở File Explorer, dán đường dẫn này vào thanh địa chỉ rồi mở
`kb3-3a-latency.png`:
`\\wsl.localhost\Ubuntu\home\m321\02_school\IDPS\lth_IDS_IPS\project\evidence\KB3\charts`

---

# T14 · Độ trễ cảnh báo: 91 giây xuống 4 giây · 40 s · `T14-do-tre.mp4`

**Ở:** cửa sổ xem ảnh của Windows, phóng to; không có terminal trong khung. **Chuột:** chỉ rê,
không gõ lệnh.

**Trên ảnh có 4 cột**, trái sang phải: `A — EVTX, freq=15s (mặc định)` **91.2s**; `B — EVTX,
freq=1s` **98.2s**; `C — EVTX, freq=1s + gom lô 5s` **23.6s**; `D — ETW + gom lô 5s` **4.0s**. Mỗi
cột chia bốn màu; cam là `Tc−T1 đọc log theo chu kỳ`, xanh lá là `T2−Tc client gom lô + mạng` —
hai khúc này chiếm gần hết.

- `00:00-00:08` giữ ảnh, chưa trỏ.
  > "Phần cuối là đo, vì nói một tính năng chạy nhanh thì phải có số."
- `00:08-00:18` dừng ở số **91.2s** trên đỉnh cột A rồi rê xuống nhãn `EVTX, freq=15s (mặc định)`.
  > "Độ trễ từ lúc sự kiện xảy ra tới lúc cảnh báo ra ngoài: với cấu hình mặc định là chín mươi mốt
  > giây."
- `00:18-00:27` dừng ở đỉnh cột B (**98.2s**) rồi rê sang đỉnh cột C (**23.6s**).
  > "Chỉ hạ chu kỳ đọc log xuống một giây thì không nhanh hơn, còn chậm hơn chút ít, vì phần chiếm
  > nhiều nhất là khúc xanh lá: client gom sự kiện theo lô rồi mới gửi. Hạ tham số gom lô xuống năm
  > giây mới cắt được, còn hai mươi ba giây."
- `00:27-00:40` dừng ở đỉnh cột D (**4.0s**).
  > "Đổi tiếp sang đọc bằng ETW thì còn bốn giây — đó là lý do cảnh báo ở kịch bản trước về Discord
  > trong vài giây."

**Trước T15:** đóng cửa sổ ảnh, về terminal WSL, bố cục A.

---

# T15 · Cách viết truy vấn quyết định tải · 45 s · `T15-chi-phi-vql.mp4`

**Ở:** terminal WSL, bố cục A. **Chuột:** chỉ rê.

```bash
cat evidence/KB1/o3-server-*.txt evidence/KB1/o3-win01-*.txt
```
**Đúng:** phần đầu là 5 dòng chữ thường của VR-SRV (208 tiến trình): `nền SELECT 1: .177…` rồi
**hai cặp** `LET procs = : 208 hàng có ParentName, 7.913198452 s` và
`LET procs <= : 208 hàng có ParentName, .240586617 s` — số giây dưới 1 in **không có số 0 đầu**.
Phần sau là JSONL của WIN-01: `{"Rows":56,"DurationMs":226.512}` rồi dòng `Query Stats` chứa
`\"PluginsCalled\":56`, và `{"Rows":56,"DurationMs":25.072}` rồi `\"PluginsCalled\":1`. Mỗi flow có
**hai** dòng `Query Stats`, dòng thứ hai luôn `\"PluginsCalled\":2` — **đừng trỏ dòng đó**.
**Sai:** không có file → `ls evidence/KB1/o3-*` xem tên thật.

- `00:00-00:04` Enter, cả file in ra ngay.
- `00:04-00:20` dừng ở `7.913198452 s` (cặp thứ nhất) rồi `.240586617 s` ngay dưới nó, mỗi số
  6 giây.
  > "Cùng một câu hỏi tiến trình cha của mỗi tiến trình, chạy trên server với hai trăm lẻ tám tiến
  > trình: viết LET với dấu bằng mất bảy phẩy chín giây, viết với dấu nhỏ hơn bằng còn không phẩy
  > hai bốn giây."
- `00:20-00:36` dừng ở `"DurationMs":226.512` rồi `\"PluginsCalled\":56` (dòng `Query Stats`
  **đầu** của flow đó), sau đó `"DurationMs":25.072` rồi `\"PluginsCalled\":1`.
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
