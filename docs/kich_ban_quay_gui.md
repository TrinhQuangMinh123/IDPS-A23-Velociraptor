# Kịch bản quay GUI — buổi A (KS3 → KS1 → KS4) · 20 take · ~19 phút

Mọi việc của người phòng thủ đều bấm trên GUI Velociraptor. Terminal chỉ đóng vai kẻ tấn công
(`attack`, `impact`), mang collector sang FW01 (`offline-run`) và in số đo ở G20.

Cách đọc:
- Dòng `mm:ss-mm:ss` là việc làm trên màn hình.
- Dòng `>` là phụ đề, lồng tiếng sau. Số trong phụ đề thì **đọc đúng số đang hiện**.
- **Trước:** là lệnh chạy ở terminal 2, xong rồi mới bấm Record.
- **Đúng:** là thứ phải thấy trên màn hình. Số ghi `~` trôi theo từng lượt chạy.

| # | Take | Dài | Trả lời |
|---|---|---|---|
| G01 | Sơ đồ mạng | 0:25 | YC1 |
| G02 | Ba máy đang được giám sát | 0:40 | YC2 |
| G03 | KS3: tạo hunt bằng wizard | 1:20 | YC4 |
| G04 | KS3: theo dõi hunt | 0:35 | YC4, GY3 |
| G05 | KS3: tầng 1 và Stack | 0:55 | GY2 |
| G06 | KS3: câu VQL tầng 2, lọc tầng 3 | 1:10 | GY2 |
| G07 | KS3: ba tầng cho sáu artifact | 0:45 | GY2, YC4 |
| G08 | KS1: tấn công, cảnh báo, cách ly | 2:30 | YC1, GY1 |
| G09 | KS1: cách ly chặn gì, giữ gì | 0:45 | YC1 |
| G10 | KS1: notebook đo độ trễ | 0:45 | GY3 |
| G11 | KS1: hunt phạm vi | 1:00 | YC4 |
| G12 | KS1: ai bị chạm tới | 0:50 | YC4 |
| G13 | KS1: lượt 2, chậm thì mất gì | 1:00 | GY1 |
| G14 | KS4: thu dữ liệu dễ mất | 1:10 | YC2 |
| G15 | KS4: gói triage, SHA256 | 0:55 | YC2 |
| G16 | KS4: dòng thời gian | 0:50 | YC4 |
| G17 | KS4: offline collector cho FW01 | 1:30 | YC2, YC5 |
| G18 | Gỡ cách ly | 0:20 | YC1 |
| G19 | Độ trễ 91 s → 4 s | 0:40 | GY3 |
| G20 | Cách viết VQL quyết định tải | 0:45 | GY2 |

---

## 1. Chuẩn bị (~12 phút, không quay)

**[WSL - terminal 2]**
```bash
cd ~/02_school/IDPS/lth_IDS_IPS/project
./infra/quay.sh start
./infra/quay.sh prep
```
`Mong đợi:` `start` in `Total running VMs: 5`. `prep` in lần lượt:
- `NAT trả lời, discord.com 200`
- `event_max_wait: 5`
- `License Status: Initial grace period`
- mỗi máy Windows lệch dưới 0,2 s
- `Đã đặt 5 mục`, `KS1 prep xong`, `txt=200 locked=0`
- `Kênh Discord im`, `Đường hầm 8889 sống (401)` và 3 dòng `Tab n:`.

Khi `prep` in `NAT trả lời`, mở thêm terminal 1 và để nguyên suốt buổi:

**[WSL - terminal 1]**
```bash
cd ~/02_school/IDPS/lth_IDS_IPS/project
./infra/t11_vr_server.sh gui
```

Đặt một lần trên Windows:
1. **Firefox:** tab 1, 2, 3 lần lượt dán 3 URL mà `prep` in ra: `#/search/all`, DC01, WIN-01. Đăng
   nhập `admin`. Zoom sao cho bảng đọc được ở 1080p, rồi giữ nguyên.
2. **GUI:** User Settings (cờ lê trong ô `admin`):
   - `Language` chọn English.
   - `Display timezone` chọn giờ Việt Nam nếu có. Cột giờ còn đuôi `Z` là giờ UTC, khi đọc thì nói "giờ UTC".
3. **Discord:** thu nhỏ, chỉ mở ở G08.
4. **Terminal 2:** chạy `clear`, bấm `Esc`, rộng ≥ 100 cột (`tput cols`).
5. **Snipping Tool:** chọn vùng quay cả màn hình một lần. Quay xong đổi tên file theo tên ở tiêu đề take.

## 2. Luật khi quay

- **Không lên hình:**
  - `infra/build/secrets.env`;
  - chế độ `Logs` của `Custom.Velolab.Alert.Discord` (in URL webhook);
  - **tab `Notebook` của hunt `KS1 pham vi`** (in mật khẩu trong dòng lệnh `wmic`).
- Không bấm vào nhãn ở dòng `Labels`, vì bấm là xoá nhãn. Trên trang client cũng không bấm nút hình
  thẻ (tag) nằm sau nút hộp cứu thương (mở phần sửa nhãn; hộp thoại chưa đối chiếu ảnh). Không bôi đen chữ.
  *(2026-11-27 WIN-01 mất nhãn `Windows-User` vì bấm nhầm, đã gắn lại bằng API. Mất nhãn thì máy ngừng nhận luật giám sát.)*
- Bấm xong thì dừng tay 1-2 s. Cách dùng `Sort`, `Filter`, `Stack` ở mục 2b.
- Ô regex trong wizard tự bật bảng gợi ý: gõ liền, **không bấm Enter hay Tab**, gõ xong bấm chuột
  ra ngoài.
- Bố cục: **A** = Firefox `F11` toàn màn hình. **B** = Firefox 2/3 trái; 1/3 phải có Discord ở trên,
  terminal 2 ở dưới. **C** = như B nhưng không có Discord.

## 2b. Thao tác chuẩn trong GUI

Các take bên dưới gọi tên các thao tác này. **Đối chiếu ảnh chụp GUI ngày 2026-11-27**; chỗ nào ghi
`(chưa đối chiếu ảnh)` là tên lấy từ kịch bản cũ, chưa có ảnh xác nhận. Nút nào chưa chắc thì rê
chuột lên đọc chú thích trước khi bấm.

### Thanh trái và hai nơi cùng gọi là "notebook"

| Nơi | Cách vào | Dùng ở |
|---|---|---|
| Hunt Manager | biểu tượng **tâm ngắm** trên thanh trái (tô xanh khi đang ở trang hunt) | G03-G07, G11 |
| Notebook **của một hunt** | Hunt Manager → bấm dòng hunt (dòng tô xanh) → tab `Notebook` ở dải tab dưới bảng hunt (`Overview`, `Requests`, `Clients`, `Notebook`). URL có dạng `…#/hunts/H.xxxx/notebook` | G05, G06, G07 |
| Trang **Notebooks** độc lập | biểu tượng **cuốn sổ** trên thanh trái (tô xanh khi URL là `#/notebooks`). Lúc mới dựng danh sách trống: `Table contains no data`, vùng dưới ghi `Select a notebook from the list above.` | G10, G12, G16 |

Trang Notebooks trống là bình thường, notebook của hunt **không** nằm ở đó.

**Chọn đúng hunt KS3.** Server có 4 hunt cùng tên `KS3 - Compromise Assessment Sweep`. Hunt của buổi
quay là dòng có `Creator` = `admin` và `Created` mới nhất (hunt tạo ở G03). Ba dòng còn lại có
`Creator` = `velolab-api` là lượt chạy cũ, số liệu khác.

### Trang client
Thanh công cụ dưới ô tìm kiếm, từ trái sang: `Interrogate`, `VFS`, `Collected`, hộp cứu thương
(`Quarantine Host`, đổi thành virus gạch chéo khi đã cách ly), thẻ (tag, **không bấm**).

### Ô (cell) trong notebook
- Notebook là các ô xếp dọc. **Chỉ ô đang chọn mới có viền và thanh nút ở đầu ô.** Ô không chọn thì
  không có thanh nút. Muốn chọn: bấm vào tiêu đề hoặc vùng trống của ô.
- Trong thanh nút của ô đã chọn: **bút chì** = `Edit Cell`; **`+▾` ở ngoài cùng bên phải** =
  `Add Cell`. Hai nút này là hai nút duy nhất các take cần. Các nút khác (hình ×, mũi tên, lịch, bảng…)
  không bấm.
- **Khung soạn** = khung có **số dòng ở lề trái**, hiện khi ô ở chế độ sửa (thanh nút đổi thành 4 nút
  ngắn: ×, TT, thụt dòng, đĩa mềm). Ô chỉ hiện chữ và bảng, không có số dòng, là chưa ở chế độ sửa:
  `Ctrl+V` lúc đó không vào đâu cả.
- Chạy ô: `Ctrl+Enter` khi con trỏ đang trong khung soạn.

**Sửa ô có sẵn** (G05): bấm vào ô → bút chì → bấm vào khung có số dòng → `Ctrl+A` → `Ctrl+V` → `Ctrl+Enter`.

**Thêm ô VQL** (G06, G07, G10, G12, G16). **Ô mới luôn chèn ngay TRÊN ô đang chọn**, không phải dưới
(đo trên ảnh 2026-11-27). Muốn ô mới nằm dưới ô A thì chọn ô **ngay dưới** A, ở bên dưới chỗ muốn chèn:
1. Bấm vào ô Y (ô nằm ngay dưới chỗ muốn chèn) cho nó có viền và thanh nút. Mỗi take bên dưới ghi sẵn Y.
2. Bấm `+▾` → chọn `VQL`.
3. Ô mới xuất hiện **ngay trên ô Y**, chưa có tiêu đề hay bảng (có thể hiện `Please specify a query to run`).
4. Bấm bút chì của ô mới → hiện khung có số dòng.
5. Bấm vào khung → `Ctrl+V`. Dòng đầu phải là `/*`.
6. `Ctrl+Enter`.

`Mong đợi:`
- ô mới nằm ngay trên ô Y, sau `Ctrl+Enter` hiện bảng kết quả.
- Vẫn `Please specify a query to run` → khung chưa mở hoặc `Ctrl+V` chưa vào; làm lại bước 4-5.
- Dán ra câu của take trước → clipboard cũ; chạy lại `./infra/quay.sh G<số take>` rồi dán lại.
- Ô mới nằm sai chỗ (không sát trên ô Y) → bước 1 chọn nhầm ô; nút mũi tên lên/xuống trên thanh nút của
  ô mới dời ô (tên nút chưa đối chiếu ảnh), hoặc xoá ô đó và làm lại.

### Bảng trong ô: Sort, Filter, Stack
- Rê chuột lên **chữ tiêu đề** của cột (dòng xám trên cùng của bảng) thì hiện nút nhỏ cạnh chữ.
  Sau khi `Sort` cột nào, cạnh chữ cột đó hiện hai nút: mũi tên lên xuống và nhiều lớp chồng.
  Nút nhiều lớp là `Stack` theo kịch bản cũ.
- `Filter`: rê tiêu đề → `Filter` → gõ biểu thức → `Enter`.
- Bộ lọc và sắp xếp đang bật hiện thành nút ở góc phải trên của bảng, dạng `TaskName ( Velolab ) ▼`
  và `Fqdn ⇅`. Bấm nút đó để bỏ.
- Chân bảng hiện `0-10/492` = đang xem 10 hàng đầu trong 492 hàng; lọc xong còn `0-2/2`. Kịch bản
  cũ ghi `1-…`, màn hình thật bắt đầu từ `0-`.
- `Esc` đóng hộp Stack, nút `Fqdn ⇅` vẫn còn ở góc phải.

---

## 3. Các take

### G01 · Sơ đồ mạng · 0:25 · `G01-so-do-mang.mp4`

**Trước:** `./infra/quay.sh G01` (mở `docs/so_do_mang_lab.svg`), phóng to cửa sổ hết màn hình.
**Đúng:** sơ đồ có WAN (Kali, Discord), FW01 ở giữa, bốn vùng USER (WIN-01, WIN-02), SERVER (DC01,
DB01), DMZ (WEB01), SOC (VR-SRV).

- `00:00-00:06` giữ yên sơ đồ.
  > "Đồ án A23 nhóm 3: dùng Velociraptor làm Endpoint Protection."
- `00:06-00:18` rê lần lượt USER → SERVER → DMZ → SOC → FW01.
  > "Lab là mạng doanh nghiệp nhỏ trên VMware, bốn vùng tách riêng dải mạng: USER mười chấm mười
  > chấm mười cho máy người dùng, SERVER mười chấm hai mươi, DMZ mười chấm ba mươi, SOC mười chấm
  > chín chín cho máy giám sát. Mọi luồng giữa các vùng đều qua firewall FW01."
- `00:18-00:25` rê Kali rồi VR-SRV.
  > "Kali nằm ngoài vùng WAN, đóng vai kẻ tấn công; Velociraptor server đặt trong SOC."

---

### G02 · Ba máy đang được giám sát · 0:40 · `G02-clients.mp4`

**Ở:** A, tab 1 (`#/search/all`).
**Đúng:** WIN-01, WIN-02, DC01 có chấm xanh. WEB01, DB01, `fw01` hiện tam giác. Trang của WIN-01 có
`Labels` `Windows-User`, `Last Seen IP` `10.10.10.11`.

- `00:00-00:10` để yên bảng client.
  > "Đây là màn hình chính của server Velociraptor: mỗi dòng là một máy có cài agent."
- `00:10-00:20` rê dọc ba chấm xanh.
  > "Ba máy Windows đang bật và check-in về server: hai máy người dùng WIN-01, WIN-02 và máy chủ miền
  > DC01. WEB01, DB01 để dành buổi sau; fw01 là dữ liệu thu offline từ firewall, cuối video sẽ làm."
- `00:20-00:32` bấm `Client ID` của WIN-01, rê qua `Labels` và `Last Seen IP`. Chỉ rê, không bấm nhãn.
  > "Mỗi máy có nhãn theo vai trò. Nhãn này quyết định máy nhận bộ luật giám sát nào."
- `00:32-00:40` `Alt+←` về bảng client.

---

### G03 · KS3: tạo hunt bằng wizard · 1:20 · `G03-ks3-wizard.mp4`

**Ở:** A, biểu tượng tâm ngắm trên thanh trái (Hunt Manager, mục 2b).
**Đúng:** sau `Launch`, bảng hunt có dòng `KS3 - Compromise Assessment Sweep` với `Scheduled` 3.

- `00:00-00:06` bấm dấu `+` ngoài cùng bên trái thanh nút phía trên bảng hunt (`New Hunt`).
  > "Tình huống thứ nhất: không có cảnh báo nào, chỉ có nghi vấn một máy đã bị cài gì đó. Phải tự đi
  > tìm, nên em hỏi tất cả máy Windows cùng lúc bằng một hunt."
- `00:06-00:16` ở bước `Configure Hunt`:
  - `Description` gõ `KS3 - Compromise Assessment Sweep`;
  - `Include Condition` chọn `Operating System`, `Operating System Included` chọn `Windows`;
  - tick `Start Hunt Immediately`.
  > "Không chỉ định máy nào, điều kiện chỉ là hệ điều hành Windows: máy nào bật sau cũng tự nhận việc."
- `00:16-00:50` bấm `Select Artifacts` ở thanh bước dưới đáy. Ô `Search for artifacts...`: mỗi lần
  `Ctrl+A`, gõ tên rồi bấm đúng dòng: `Windows.System.TaskScheduler`, `Windows.System.Services`,
  `Windows.Persistence.PermanentWMIEvents`, `Windows.System.LocalAdmins`, `Windows.Sys.AllUsers`,
  `Windows.Forensics.Prefetch`.
  > "Sáu artifact có sẵn, mỗi cái hỏi một chỗ kẻ tấn công hay dùng để bám trụ: scheduled task,
  > service, WMI subscription, nhóm quản trị cục bộ, danh sách người dùng, và prefetch, tức dấu vết
  > chương trình đã chạy."
- `00:50-01:05` bấm `Configure Parameters` → dòng `Windows.System.Services` → tick `Calculate_hashes`
  và `CertificateInfo`.
  > "Riêng service em bật thêm băm SHA256 và kiểm chữ ký số của từng file chạy, lát nữa lọc theo chữ
  > ký."
- `01:05-01:14` bấm `Review`, rê qua khối JSON.
  > "GUI chỉ đóng gói lựa chọn thành một yêu cầu: sáu artifact, tham số, điều kiện hệ điều hành."
- `01:14-01:20` bấm `Launch`.

---

### G04 · KS3: theo dõi hunt · 0:35 · `G04-ks3-progress.mp4`

**Ở:** A, Hunt Manager → bấm dòng `KS3 - Compromise Assessment Sweep` có `Creator` = `admin` (mục 2b).
Các tab `Overview`, `Requests`, `Clients`, `Notebook` nằm dưới bảng hunt.
**Đúng:** tab `Overview`:
- `Total scheduled` 3, `Finished` tăng tới 3, `Clients With Error` 0.

Tab `Clients`:
- 3 dòng `FINISHED`;
- `Duration` hai máy Windows 10 ~10-25 s, DC01 ~50-95 s.

- `00:00-00:10` tab `Overview`, rê `Total scheduled`, `Finished`.
  > "Server gửi việc cho ba máy. Mỗi máy tự chạy trên dữ liệu của mình rồi chỉ gửi kết quả về."
- *(cắt đoạn chờ, giữ 2-3 s lúc số `Finished` đổi)*
- `00:10-00:30` tab `Clients`, rê cột `Duration` và `TotalRows`.
  > "Hai máy Windows 10 xong trước. DC01 lâu gấp mấy lần vì phải băm và kiểm chữ ký từng service:
  > đó là cái giá của bước lọc theo chữ ký."
- `00:30-00:35` về `Overview`, dừng ở `Clients With Error` 0.

---

### G05 · KS3: tầng 1 và Stack · 0:55 · `G05-ks3-stack.mp4`

**Trước (không quay):**
1. Terminal 2: `./infra/quay.sh G05`. `Mong đợi:` in `[ok] Đã chép ks3_0_tho.vql vào clipboard Windows`.
2. Firefox: tâm ngắm → bấm dòng `KS3 - Compromise Assessment Sweep` có `Creator` = `admin` → tab
   `Notebook`. URL phải có `#/hunts/H.…/notebook`. Notebook là các ô xếp dọc; **ô trên cùng** là ô sẽ sửa.

**Ở:** A, tab `Notebook` của hunt (mục 2b).
**Đúng:**
- sau `Ctrl+Enter`, ô trên cùng có tiêu đề `KS3 - tang 1: so hang tho cua scheduled task tren ca ba may`
  và bảng `Fqdn | TaskName | Command | Trusted`, chân bảng `0-10/492`;
- hộp Stack có 3 dòng: WIN-01 ~209, WIN-02 ~207, DC01 ~76;
- lọc `Velolab` còn `0-2/2`: WIN-01 và DC01.

- `00:00-00:08` **Sửa ô có sẵn** ở ô trên cùng: bấm vào ô → bút chì (`Edit Cell`) → bấm vào khung có số
  dòng → `Ctrl+A` → `Ctrl+V` → `Ctrl+Enter`.
  > "Mỗi hunt có một notebook riêng trên server. Em hỏi lại kết quả scheduled task của cả ba máy."
- `00:08-00:15` dừng ở chân bảng (`0-10/492`).
  > "Tầng một là số thô: gần năm trăm scheduled task. Không ai đọc tay được."
- `00:15-00:30` rê chuột lên chữ `Fqdn` ở dòng tiêu đề xám → bấm `Sort` → rê lại chữ `Fqdn`, bấm `Stack`
  (nút nhiều lớp) → hộp Stack mở ra.
  > "Bảng của Velociraptor tự xếp chồng một cột: đếm mỗi giá trị xuất hiện bao nhiêu lần. Hai máy
  > Windows 10 mỗi máy hơn hai trăm task, gần bằng nhau vì cùng một bản cài; DC01 là Windows Server
  > nên ít hơn."
- `00:30-00:35` `Esc`.
- `00:35-00:55` rê chuột lên chữ `TaskName` → `Filter` → gõ `Velolab` → `Enter`.
  > "Lọc thử theo tên: chỉ WIN-01 và DC01 có, WIN-02 không. WIN-02 là máy chuẩn, cùng bản cài,
  > không bị đụng tới, nên cái gì có ở WIN-02 thì coi là nền, bỏ đi."

`Mong đợi:`
- hộp Stack 3 dòng; chân bảng sau lọc `0-2/2`.
- Không thấy nút `Sort` khi rê → chưa trỏ đúng chữ tiêu đề; rê vào chính chữ `Fqdn`.
- Số khác hẳn hoặc tổng không phải 492 → sai hunt, xem lại cột `Creator`.
- `Ctrl+V` ra chữ khác hoặc không ra → khung chưa mở (cần số dòng ở lề trái) hoặc clipboard cũ.

---

### G06 · KS3: câu VQL tầng 2, lọc tầng 3 · 1:10 · `G06-ks3-vql.mp4`

**Trước (không quay):** terminal 2: `./infra/quay.sh G06`. Bắt buộc chạy lại, vì clipboard đang giữ câu
của G05. `Mong đợi:` in `[ok] Đã chép ks3_1_task.vql vào clipboard Windows`.
**Ở:** A, tab `Notebook` của hunt, vẫn ở notebook của G05.
**Đúng:**
- ô mới nằm **ngay dưới ô G05** (ô có tiêu đề `KS3 - tang 1…`), trên ô `Windows.System.Services`;
- bảng 9 hàng `TaskName | Command | UserId | Trusted | Hosts | HostCount`;
- hàng cuối: `\VelolabUpdater`, `c:\programdata\velolabsvc\svc.exe`, `untrusted`, `2`;
- lọc `^untrusted$` còn `0-1/1`.

- `00:00-00:08` **Thêm ô VQL** (mục 2b) với Y = ô `Windows.System.Services` (ô nằm ngay dưới ô G05): bấm vào
  ô `Services` → `+▾` → `VQL` → bút chì của ô mới → bấm vào khung có số dòng → `Ctrl+V`. Dòng đầu là `/*`.
  **Chưa chạy.** Ô mới chèn ngay trên `Services`, tức ngay dưới ô G05.
  > "Lọc nền bằng tay thì chậm, nên viết thành một câu VQL."
- `00:08-00:16` rê dòng `LET all_tasks <= …`.
  > "Dòng đầu lấy toàn bộ kết quả hunt về một lần. Dấu nhỏ hơn bằng nghĩa là tính một lần rồi giữ;
  > viết dấu bằng thì câu con bị gọi lại cho từng hàng."
- `00:16-00:22` rê dòng `LET win02_tasks <= …`.
  > "Dòng hai là danh sách task của máy chuẩn."
- `00:22-00:30` rê dòng `WHERE NOT (TaskName IN win02_tasks.TaskName)`.
  > "WHERE NOT là tầng hai: giữ những task không có trên máy chuẩn."
- `00:30-00:34` `Ctrl+Enter` (con trỏ vẫn trong khung), bỏ tay khỏi chuột.
- `00:34-00:48` rê hàng cuối: `TaskName` → `Trusted` → `HostCount`.
  > "Còn chín task. Hàng cuối là VelolabUpdater, file không có chữ ký số hợp lệ, có trên hai máy."
- `00:48-01:10` rê chữ `Trusted` ở dòng tiêu đề → `Filter` → gõ `^untrusted$` → `Enter`.
  > "Tầng ba chỉ là lọc tiếp trên chính bảng này: giữ file không có chữ ký hợp lệ. Còn đúng một."

`Mong đợi:` xem nhánh hỏng ở mục 2b (**Thêm ô VQL**). Riêng ở đây: bảng không phải 9 hàng thì ô vừa
chạy không phải câu G06 (dòng đầu khung phải là `# KS3 - tang 2…`).

---

### G07 · KS3: ba tầng cho sáu artifact · 0:45 · `G07-ks3-5tren5.mp4`

**Trước (không quay):** terminal 2: `./infra/quay.sh G07`. `Mong đợi:` in `[ok] Đã chép ks3_2_ba_tang.vql …`.
**Ở:** A, tab `Notebook` của hunt, ô mới nằm **ngay dưới ô G06**.
**Đúng:** bảng 6 hàng, cột `MayCo` không hàng nào có WIN-02.

| Loai | Tang1_Tho | Tang2 | Tang3 | ConLai |
|---|---|---|---|---|
| Scheduled task | ~492 | 9 | 1 | `\VelolabUpdater` |
| Service | ~623 | 18 | 2 | `VelolabSvc; VelolabSvc` |
| WMI subscription | 5 | 1 | 1 | `VelolabFilter` |
| Local admin | 7 | 1 | 1 | `svc_backup` |
| User (co quyen admin) | 29 | 4 | 1 | `svc_backup` |
| Prefetch | ~372 | ~23 | 1 | `VELOLAB_RUN.EXE` |

- `00:00-00:06` **Thêm ô VQL** với Y = ô `Windows.System.Services` (vẫn là ô dưới cùng, nằm dưới ô G06): bấm
  vào ô `Services` → `+▾` → `VQL` → bút chì của ô mới → bấm vào khung → `Ctrl+V` → `Ctrl+Enter`. Ô mới nằm
  ngay dưới ô G06.
  > "Cùng cách làm đó, áp cho cả sáu artifact trong một câu."
- `00:06-00:20` rê dọc cột `Tang1_Tho` rồi `Tang2`.
  > "Từ hơn một nghìn năm trăm dòng thô, bỏ phần có trên máy chuẩn còn vài chục."
- `00:20-00:38` rê dọc cột `ConLai`, mỗi hàng 3 s.
  > "Tầng ba còn: một task, service VelolabSvc trên hai máy, một WMI subscription, tài khoản
  > svc_backup vừa là user lạ vừa nằm trong nhóm quản trị, và một chương trình chạy từ thư mục
  > Users Public."
- `00:38-00:45` rê cột `MayCo`.
  > "Đủ năm trên năm mục em đặt từ trước, chỉ trên WIN-01 và DC01. WIN-02 đã quét và không có dấu
  > vết, khác với máy không trả lời."

---

### G08 · KS1: tấn công, cảnh báo, cách ly · 2:30 · `G08-ks1-attack.mp4`

**Trước:** `./infra/quay.sh G08` (in `txt=200 locked=0`). Thoát `F11`, sắp bố cục B:
- Firefox ở tab 2 (DC01);
- Discord cuộn tới tin mới nhất;
- terminal 2: `clear`, gõ sẵn `./infra/s1_ransom.sh attack`, chưa Enter.

**Không cắt ở giữa take**, vì số giây in ra đo cả lúc người bấm.

**Đúng:**
- **Terminal:**
  - `TcpTestSucceeded : True`, rồi `Bước 1 (recon)`, `Bước 2 (lateral)`, `Bước 3 … vssadmin.exe delete shadows /all /quiet`.
  - `Cảnh báo RecoveryInhibit nhận được`, dòng `{"TienTrinh_toi_Discord_s":"~7","Lenh_toi_Discord_s":"~14","HttpStatus":200}`.
  - `Co_lap_DC01_xong_sau_lenh_vssadmin_s=…`, `Co_lap_WIN-01_…=…`, rồi `TcpTestSucceeded : False`, cuối cùng `txt=200 locked=0`.
- **Discord:** 2 tin `[critical][RecoveryInhibit]`, sau đó các tin `[high] Explicit Logon Attempt … Possible Mimikatz PrivEsc` và `[high] Shadow Copies Deletion…`.
- **GUI:** sau `Yes do it!`, trong ~5 s dòng `Labels` có `Quarantine`, nút hộp cứu thương đổi thành virus gạch chéo.

- `00:00-00:20` Enter ở terminal; rê qua `True`, `Bước 1`, `Bước 2`.
  > "Tình huống thứ hai: máy người dùng WIN-01 đã bị chiếm. Kẻ tấn công dò tài khoản miền, rồi nhảy
  > sang DC01 bằng WMI. Trước tấn công, WIN-01 vẫn mở được cổng 445 của DC01."
- `00:20-00:35` khi hiện `Bước 3`, rê qua `vssadmin.exe delete shadows`.
  > "Bước ba: DC01 xoá toàn bộ bản sao lưu shadow copy, bước ngay trước khi mã hoá."
- `00:35-00:50` đưa chuột sang Discord, chờ tin critical.
  > "Luật của nhóm đọc tiến trình bằng ETW, thấy vssadmin ngay lúc nó sinh ra."
- `00:50-00:55` khi tin critical về, rê qua chữ `critical` và tên tiến trình.
  > "Cảnh báo mức critical về Discord sau vài giây."
- `00:55-01:20` Firefox tab 2 (DC01): trên thanh công cụ của trang client, bấm hộp cứu thương (nút thứ tư,
  sau `Interrogate`, `VFS`, `Collected`; `Quarantine Host`) → `Yes do it!`. Không bấm nút thẻ bên cạnh.
  Tab 3 (WIN-01): làm y hệt.
  > "Người trực SOC cách ly ngay hai máy dính líu: DC01, nơi lệnh chạy, và WIN-01, nơi lệnh xuất
  > phát. Chỉ một nút trên trang của máy."
- `01:20-01:35` dừng ở dòng `Labels` có `Quarantine` của WIN-01.
- `01:35-01:40` khi terminal in hai dòng `Co_lap_…`, rê qua từng số.
  > "Từ lệnh xoá shadow copy tới lúc hai máy cách ly xong là chừng ấy giây, tính cả thời gian người
  > bấm."
- `01:40-02:05` sang Discord, rê nhóm tin `[high]`.
  > "Các tin high sau đó đến từ bộ luật Sigma qua Hayabusa. Possible Mimikatz là tên gốc của luật bắt
  > bước nhảy ngang, lab không có Mimikatz. Luật Sigma đọc file log nên chậm hơn vài chục giây."
- `02:05-02:20` khi terminal in `TcpTestSucceeded : False`.
  > "Kẻ tấn công thử nối lại sang DC01: không còn được."
- `02:20-02:30` khi terminal in `txt=200 locked=0`, giữ 6 s rồi dừng Record.
  > "Hai trăm file mồi trên DC01 còn nguyên. Chuỗi tấn công bị cắt trước bước gây thiệt hại."

---

### G09 · KS1: cách ly chặn gì, giữ gì · 0:45 · `G09-ks1-quarantine.mp4`

**Ở:** A (thu nhỏ Discord), tab 2 (DC01).
**Đúng:**
- `Results` có dòng `… PermitFilterList … dstaddr=10.10.99.10 dstport=8000 …`;
- tab 1: DC01 và WIN-01 vẫn chấm xanh, có nhãn `Quarantine`.

- `00:00-00:08` bấm `Collected` → dòng `Windows.Remediation.Quarantine` → tab `Results`.
  > "Cách ly trên Windows là một bộ luật IPsec do chính agent cài."
- `00:08-00:25` rê tiêu đề cột `Result` → `Filter` → gõ `PermitFilterList` → `Enter`; rê dòng
  `dstaddr=10.10.99.10 dstport=8000`.
  > "Chặn mọi hướng, chỉ chừa DNS và đường về server Velociraptor ở 10.10.99.10 cổng 8000."
- `00:25-00:45` tab 1 → `Show All` → rê chấm xanh DC01, WIN-01 rồi cột `Labels`.
  > "Nên hai máy vẫn online với server: vẫn điều tra, vẫn thu bằng chứng được. Khác với rút dây mạng."

---

### G10 · KS1: notebook đo độ trễ · 0:45 · `G10-ks1-dotre.mp4`

**Trước:** `./infra/quay.sh G10`. **Ở:** A.
**Đúng:** bảng `Moc | ChiTiet | HttpStatus | Giay_tu_tien_trinh`:
- 2 dòng `RecoveryInhibit [critical]`, ~7 s;
- các dòng `Hayabusa [high]`, vài chục giây;
- 2 dòng `Cach ly xong DC01`, `Cach ly xong WIN-01`.

- `00:00-00:12` **Trang Notebooks độc lập** (mục 2b): bấm biểu tượng cuốn sổ trên thanh trái → bấm dấu `+`
  ngoài cùng bên trái thanh nút phía trên danh sách (`New Notebook`, tên nút chưa đối chiếu ảnh) → hộp
  thoại: `Name` gõ `KS1 dieu tra` → `Launch` (tên hộp thoại chưa đối chiếu ảnh). Danh sách có dòng mới
  thì bấm dòng đó để mở; vùng dưới còn ghi `Select a notebook from the list above.` nghĩa là chưa mở.
  > "Notebook dùng chung trên server, mở xem cùng lúc được."
- `00:12-00:18` **Thêm ô VQL** với Y = ô `Welcome to Velociraptor notebooks!` (ô có sẵn của notebook mới): bấm
  vào ô đó → `+▾` → `VQL` → bút chì của ô mới → bấm vào khung → `Ctrl+V` → `Ctrl+Enter`. Ô mới nằm trên ô
  Welcome, đúng như ảnh 2026-11-27.
- `00:18-00:45` rê cột `Giay_tu_tien_trinh` từ trên xuống.
  > "Mốc là lúc tiến trình vssadmin sinh ra trên DC01. Luật đọc ETW về Discord sau vài giây. Luật
  > Sigma đọc file log sau vài chục giây. Hai máy cách ly xong sau từng ấy giây, tính cả lúc người
  > trực bấm nút."

---

### G11 · KS1: hunt phạm vi · 1:00 · `G11-ks1-hunt.mp4`

**Trước:** `./infra/quay.sh G11`, ghi mốc `DateAfter` ra giấy. **Ở:** A, `Hunt Manager`.
**Đúng:** hunt `KS1 pham vi - Sysmon 1 va Security 4624` xong 3/3. Tab `Clients`: WIN-01 và DC01 có
`TotalRows` > 0, WIN-02 `FINISHED` với `TotalRows` 0.

- `00:00-00:10` `New Hunt`:
  - `Description` gõ `KS1 pham vi - Sysmon 1 va Security 4624`;
  - `Operating System` chọn `Windows`;
  - tick `Start Hunt Immediately`.
  > "Chặn được rồi thì phải trả lời: chuỗi này đã chạm tới những máy nào."
- `00:10-00:18` `Select Artifacts` → gõ `EvtxHunter` → bấm `Windows.EventLogs.EvtxHunter`.
- `00:18-00:45` `Configure Parameters` → bấm dòng artifact, rồi điền:
  - `EvtxGlob`: `Ctrl+A` → `Ctrl+V`;
  - `IocRegex`: `vssadmin|wmic|net.exe|10.10.10.11`;
  - `IdRegex`: `Ctrl+A` → `^(1|4624)$`;
  - `DateAfter`: `Select Time` → gõ mốc đã ghi → nút đĩa mềm.
- `00:45-00:48` `Review`, rê qua `IocRegex`, `IdRegex`, `DateAfter` trong JSON.
  > "Hỏi cùng lúc hai loại log trên cả ba máy: tiến trình mới trong Sysmon, và phiên đăng nhập mạng
  > trong log Security có địa chỉ của WIN-01, chỉ từ lúc tấn công."
- `00:48-00:50` `Launch`.
- `00:50-01:00` bấm dòng hunt → tab `Clients` (cắt chờ cho đủ 3 dòng) → rê `TotalRows`. Không bấm tab
  `Notebook`.
  > "WIN-01 và DC01 có dấu vết. WIN-02 đã quét và không khớp dòng nào."

---

### G12 · KS1: ai bị chạm tới · 0:50 · `G12-ks1-scope.mp4`

**Trước:** `./infra/quay.sh G12`. **Ở:** A, cuốn sổ trên thanh trái → bấm dòng `KS1 dieu tra` trong danh sách.
**Đúng:** bảng `Host | EventID | User | LogonType | SrcIP | Image | Cmd` ~18 hàng:
- WIN-01 có `net.exe`, `WMIC.exe`;
- DC01 có `4624`, `LogonType 3`, `SrcIP 10.10.10.11`, rồi `cmd.exe` và `vssadmin.exe`;
- Stack `Host` ra 2 dòng;
- sau chữ `password` chỉ có `***`.

- `00:00-00:06` **Thêm ô VQL** với Y = ô `Welcome to Velociraptor notebooks!` (ô dưới cùng, nằm dưới ô bảng
  `Moc | ChiTiet | …` của G10): bấm vào ô Welcome → `+▾` → `VQL` → bút chì của ô mới → bấm vào khung →
  `Ctrl+V` → `Ctrl+Enter`. Ô mới nằm giữa ô G10 và ô Welcome.
  > "Kết quả hunt đọc qua một câu có che mật khẩu trong dòng lệnh."
- `00:06-00:20` rê chữ `Host` ở dòng tiêu đề → `Sort` → `Stack` (như G05).
  > "Đúng hai máy: WIN-01 và DC01."
- `00:20-00:24` `Esc`.
- `00:24-00:36` rê chữ `EventID` → `Filter` → gõ `^4624$` → `Enter`; rê `LogonType`, `SrcIP`.
  > "Trên DC01 có phiên đăng nhập mạng, loại ba, đến từ đúng địa chỉ WIN-01."
- `00:36-00:50` bấm nút `EventID ( ^4624$ )` trên thanh công cụ của bảng để bỏ lọc; rê cột `Cmd` các
  dòng `net.exe`, `WMIC.exe`, `vssadmin.exe`.
  > "Đọc được luôn câu lệnh: dò tài khoản trên WIN-01, wmic gọi sang DC01, vssadmin trên DC01. Phạm
  > vi là hai máy, có bằng chứng."

---

### G13 · KS1: lượt 2, chậm thì mất gì · 1:00 · `G13-ks1-impact.mp4`

**Trước:** bố cục C. Firefox ở tab 2 (DC01). Terminal 2: `clear`, gõ sẵn
`./infra/s1_ransom.sh impact`.
**Đúng:**
- terminal: `txt=200 locked=0`, `T0=…`, `T_end=…`, `txt=0 locked=200`, `Thoi_gian_doi_ten_200_file_s=~0.6`;
- GUI: flow `Windows.Search.FileFinder` có `Results` `0-10/200`. File đầu và file cuối cách nhau dưới 1 s.

- `00:00-00:12` Enter ở terminal; rê `T0`, `T_end`, dòng `Thoi_gian_…`.
  > "Lượt hai giả sử không ai phản ứng: kẻ tấn công chạy luôn bước mã hoá giả. Hai trăm file đổi
  > đuôi .locked trong hơn nửa giây."
- `00:12-00:35` Firefox:
  - `Collected` → dấu cộng (`New Collection`) → gõ `FileFinder` → bấm `Windows.Search.FileFinder`;
  - `Configure Parameters` → bấm dòng artifact → `Glob` gõ `C:/Velolab/share/*.locked`;
  - `Launch`.
  > "Chờ thấy file bị mã hoá mới phản ứng là đã mất dữ liệu. Chỗ phải chặn là bước xoá shadow copy,
  > như lượt một."
- `00:35-00:45` bấm flow mới (cắt chờ `FINISHED`) → `Results`, dừng ở chân bảng `0-10/200`.
  > "Velociraptor vẫn dựng lại hiện trường từ xa: đúng hai trăm file .locked."
- `00:45-01:00` tiêu đề `MTime` → `Sort`, rê dòng đầu → `Sort` lần nữa, rê dòng đầu mới.
  > "File đầu và file cuối bị sửa cách nhau chưa tới một giây."

---

### G14 · KS4: thu dữ liệu dễ mất · 1:10 · `G14-ks4-volatile.mp4`

**Ở:** A, tab 3 (WIN-01, vẫn đang cách ly).
**Đúng:**
- Flow 3 artifact `FINISHED` sau ~75 s; `Files uploaded` 1, `Uploaded Bytes` ~54 MB.
- `Netstat` lọc `ESTAB|SYN` còn 2 dòng:
  - `Velociraptor.exe … 10.10.99.10 … 8000 … ESTAB`;
  - `lsass.exe … 10.10.20.10 … 135 … SYN_SENT`.
- `Uploaded Files` có `…_spoolsv.exe.dmp`.

- `00:00-00:25` `Collected` → `New Collection`:
  - chọn `Windows.System.Pslist`, `Windows.Network.NetstatEnriched`, `Windows.Memory.ProcessDump`;
  - `Configure Parameters` → `Windows.Memory.ProcessDump` → `ProcessRegex`: `Ctrl+A`, gõ `spoolsv`;
  - `Launch`.
  > "Máy vẫn đang cách ly. Trước khi cài lại thì thu bằng chứng, cái dễ mất trước: tiến trình đang
  > chạy, kết nối mạng, và bộ nhớ của một tiến trình."
- *(cắt chờ, giữ 2 s lúc `RUNNING` đổi thành `FINISHED`)*
- `00:25-00:35` bấm flow → tab `Artifact Collection`, rê `Total Rows`, `Uploaded Bytes`.
- `00:35-00:55` `Results` → ô chọn `Windows.Network.NetstatEnriched/Netstat` → tiêu đề `Status` →
  `Filter` `ESTAB|SYN` → `Enter`.
  > "Hiệu lực của cách ly nhìn từ bên trong máy: chỉ một kết nối còn sống, ESTAB, là agent nối về
  > server cổng 8000. Dòng dưới là lsass gọi DC01 cổng 135, đứng ở SYN_SENT: gói đi mà không có trả
  > lời, chính là bị luật cách ly chặn."
- `00:55-01:10` tab `Uploaded Files`, rê tên file `.dmp` và kích thước.
  > "File dump bộ nhớ, năm mươi mấy megabyte, đã nằm trên server."

---

### G15 · KS4: gói triage và SHA256 · 0:55 · `G15-ks4-triage.mp4`

**Trước:** `./infra/quay.sh G15`. **Ở:** A, tab 3 (WIN-01).
**Đúng:**
- flow `Windows.Collectors.File` xong sau vài giây;
- `Files uploaded` ~207, `Uploaded Bytes` ~60 MB;
- `Windows.Collectors.File/Uploads` lọc `SAM$|Security.evtx` ra dòng `SAM` và `Security.evtx`, mỗi dòng có `SourceFileSha256`.

- `00:00-00:25` `New Collection` → gõ `Collectors.File` → bấm `Windows.Collectors.File`:
  - `Configure Parameters` → bấm dòng artifact;
  - `collectionSpec`: nút bút chì → `Ctrl+A` → `Ctrl+V`;
  - `Accessor`: xoá `auto`, gõ `ntfs`;
  - `Launch`.
  > "Tiếp là gói triage trên đĩa: log sự kiện, prefetch, và file SAM. Windows đang giữ các file
  > này, nên đọc thẳng qua NTFS thô."
- `00:25-00:35` bấm flow → `Artifact Collection`, rê `Files uploaded`, `Uploaded Bytes`.
  > "Vài giây, hơn hai trăm file, sáu chục megabyte."
- `00:35-00:55` `Results` → `Windows.Collectors.File/Uploads` → tiêu đề `SourceFile` → `Filter`
  `SAM$|Security.evtx` → `Enter` → rê cột `SourceFileSha256`.
  > "Mỗi file mang hash SHA256 tính ngay tại máy nguồn trước khi gửi. Đó là chuỗi bằng chứng."

---

### G16 · KS4: dòng thời gian · 0:50 · `G16-ks4-timeline.mp4`

**Trước:** `./infra/quay.sh G16`. **Ở:** A.
**Đúng:** bảng `Time | Host | Source | Detail` xếp theo giờ:
- WIN-01 có `net.exe`, `WMIC.exe`;
- DC01 có `Security-4624` với `src=10.10.10.11`, rồi `cmd.exe` → `vssadmin.exe`;
- 2 dòng `Cach ly`, rồi các dòng `FileFinder` của lượt 2;
- không có mật khẩu thật.

- `00:00-00:12` cuốn sổ trên thanh trái → dấu `+` (`New Notebook`) → `Name` gõ `KS4 dong thoi gian` →
  `Launch` (hộp thoại chưa đối chiếu ảnh) → bấm dòng notebook mới trong danh sách để mở → bấm vào ô đầu
  tiên (`Welcome to Velociraptor notebooks!`) → **Thêm ô VQL** với Y = ô đó (`+▾` → `VQL` → bút chì → bấm vào
  khung → `Ctrl+V` → `Ctrl+Enter`). Ô mới nằm trên ô Welcome.
  > "Dòng thời gian này dựng chỉ từ dữ liệu đã nằm trên server, không hỏi lại máy nạn nhân câu nào."
- `00:12-00:35` rê từ trên xuống, dừng 3 s ở `net.exe`, `WMIC.exe`, `4624`, `vssadmin.exe`, `Cach ly`.
  > "Dò tài khoản trên WIN-01, wmic gọi sang DC01, phiên đăng nhập trên DC01, vssadmin, rồi lúc hai
  > máy bị cách ly. Hai máy ở hai vùng mạng ghép được vào một trục vì cùng lấy giờ từ FW01."
- `00:35-00:50` rê chữ `Host` ở dòng tiêu đề → `Filter` → gõ `DC01` → `Enter`.
  > "Từ đây có cài lại WIN-01 thì vẫn điều tra tiếp được."

---

### G17 · KS4: offline collector cho FW01 · 1:30 · `G17-ks4-offline.mp4`

**Trước:** bố cục C, terminal 2 `clear`.
**Đúng:**
- flow `Server.Utils.CreateCollector` có `Uploaded Files` gồm `Collector_velociraptor-v0.77.3-linux-amd64-musl` và `spec.yaml`;
- terminal in 4 dòng `Collected N rows for Linux.…`, `Collection completed`, `Path_cho_ImportCollection=/tmp/Collection-….zip`, `Đã chép đường dẫn vào clipboard Windows`;
- flow `Server.Utils.ImportCollection` có ~253 hàng;
- client `fw01` có tam giác.

- `00:00-00:30` menu trái `Server Artifacts` → máy bay giấy (`Build offline collector`):
  - `Select Artifacts`: `Linux.Sys.Pslist`, `Linux.Sys.Users`, `Linux.Sys.Services`, `Linux.Network.NetstatEnriched`;
  - `Configure Collection`: `Target Operating System` `Linux`, `Encryption Scheme` `None`, `Collection Type` `Zip Archive`, `Collector Name` để trống;
  - `Launch`.
  > "FW01 là firewall, không cài agent. Server dựng một file chạy độc lập, đã gói sẵn bốn câu hỏi."
- `00:30-00:40` (cắt chờ) bấm flow → `Uploaded Files`, rê tên file collector.
- `00:40-00:55` terminal: gõ `./infra/s4_triage.sh offline-run` → Enter.
  > "Mang file sang FW01, chạy một lần, lấy gói ZIP về server. Đây là việc tay chân, lệnh này chỉ
  > làm hộ phần chép file."
- `00:55-01:15` Firefox:
  - `Server Artifacts` → `New Collection` → gõ `ImportCollection` → bấm `Server.Utils.ImportCollection`;
  - `Configure Parameters` → `Hostname` gõ `fw01`, `Path` `Ctrl+V`;
  - `Launch` → bấm flow → `Results`.
  > "Nạp gói vào server: hai trăm năm mươi mấy hàng."
- `01:15-01:30` ô `Search clients` gõ `fw01` → Enter → bấm client → `Collected` → dòng trên cùng →
  `Results` → ô chọn `Linux.Sys.Pslist`.
  > "Dữ liệu của FW01 nằm cạnh các máy có agent, lọc và sắp xếp y như vậy. Ba mức thu đều có hash và
  > đều nằm trên server: bộ nhớ, đĩa, và máy không cài agent."

---

### G18 · Gỡ cách ly · 0:20 · `G18-unquarantine.mp4`

**Ở:** A, tab 2 rồi tab 3.
**Đúng:** sau mỗi lần bấm, nhãn `Quarantine` biến mất, nút trở lại hộp cứu thương. Dừng quay xong chạy
`./infra/quay.sh G18`, in `TcpTestSucceeded : True`.

- `00:00-00:10` tab 2 (DC01): virus gạch chéo (`Unquarantine Host`).
  > "Thu xong bằng chứng thì gỡ cách ly, cũng một nút."
- `00:10-00:20` tab 3 (WIN-01): `Unquarantine Host`, giữ đến khi nhãn mất.

---

### G19 · Độ trễ 91 s → 4 s · 0:40 · `G19-do-tre.mp4`

**Trước:** `./infra/quay.sh G19` (mở `evidence/KB3/charts/kb3-3a-latency.png`), phóng to cửa sổ ảnh
hết màn hình.
**Đúng:** 4 cột:

| Cột | Nhãn | Số trên đỉnh |
|---|---|---|
| A | `EVTX, freq=15s (mặc định)` | `91.2s` |
| B | `EVTX, freq=1s` | `98.2s` |
| C | `EVTX, freq=1s + gom lô 5s` | `23.6s` |
| D | `ETW + gom lô 5s` | `4.0s` |

Khúc cam (đọc log theo chu kỳ) và khúc xanh lá (client gom lô + mạng) chiếm gần hết mỗi cột.

- `00:00-00:08` giữ ảnh, chưa rê.
  > "Phần cuối là đo, vì nói một tính năng chạy nhanh thì phải có số."
- `00:08-00:18` rê số `91.2s` trên cột A rồi nhãn `EVTX, freq=15s (mặc định)`.
  > "Độ trễ từ lúc sự kiện xảy ra tới lúc cảnh báo ra ngoài: với cấu hình mặc định là chín mươi mốt
  > giây."
- `00:18-00:27` rê đỉnh cột B rồi đỉnh cột C.
  > "Chỉ hạ chu kỳ đọc log xuống một giây thì không nhanh hơn, còn chậm hơn chút ít, vì phần chiếm
  > nhiều nhất là khúc xanh lá: client gom sự kiện theo lô rồi mới gửi. Hạ tham số gom lô xuống năm
  > giây mới cắt được, còn hai mươi ba giây."
- `00:27-00:40` rê đỉnh cột D.
  > "Đổi tiếp sang đọc bằng ETW thì còn bốn giây, đó là lý do cảnh báo ở kịch bản trước về Discord
  > trong vài giây."

---

### G20 · Cách viết VQL quyết định tải · 0:45 · `G20-chi-phi-vql.mp4`

**Trước:** đóng cửa sổ ảnh. Terminal 2 toàn màn hình, `clear`, gõ sẵn:
```bash
cat evidence/KB1/o3-server-*.txt evidence/KB1/o3-win01-*.txt
```
**Đúng:**
- 5 dòng đầu của VR-SRV: `LET procs = : 208 hàng có ParentName, 7.913198452 s` rồi `LET procs <= : 208 hàng có ParentName, .240586617 s`.
- Phần WIN-01: `{"Rows":56,"DurationMs":226.512}` rồi dòng `Query Stats` có `\"PluginsCalled\":56`. Sau đó `{"Rows":56,"DurationMs":25.072}` rồi `\"PluginsCalled\":1`.
- Mỗi flow có thêm một dòng `Query Stats` thứ hai với `\"PluginsCalled\":2`, không rê dòng đó.

- `00:00-00:04` Enter.
- `00:04-00:20` rê `7.913198452 s` rồi `.240586617 s` ngay dưới, mỗi số 6 s.
  > "Cùng một câu hỏi tiến trình cha của mỗi tiến trình, chạy trên server với hai trăm lẻ tám tiến
  > trình: viết LET với dấu bằng mất bảy phẩy chín giây, viết với dấu nhỏ hơn bằng còn không phẩy
  > hai bốn giây."
- `00:20-00:36` rê `"DurationMs":226.512` → `\"PluginsCalled\":56`, rồi `"DurationMs":25.072` →
  `\"PluginsCalled\":1`.
  > "Lý do nằm ở log của flow chạy trên WIN-01: bản dấu bằng gọi plugin pslist năm mươi sáu lần,
  > bản kia gọi một lần, hai trăm hai mươi sáu mili giây so với hai mươi lăm."
- `00:36-00:45` giữ yên màn hình.
  > "Nên khi viết luật chạy liên tục trên máy trạm, cách viết câu truy vấn quyết định tải."

---

## 4. Xong buổi

**[WSL - terminal 2]**
```bash
./infra/quay.sh down
```
`Mong đợi:` `Đã dọn KS1`, dòng cuối `Total running VMs: 0`.

**Dựng:**
- Tắt hết tiếng gốc rồi mới lồng giọng. Khung 1920×1080, clip để fit.
- Cắt đoạn chờ ở G04, G11, G13, G14, G17, giữ 2-3 s lúc chữ trạng thái đổi.
- G08 chỉ được tua nhanh, kèm chữ "×2", không cắt.

**Xem lại trước khi xuất:**
- G05-G07 không có Discord trong khung.
- G12 và G16 không có chữ nào sau `password` ngoài `***`.
- G09 có dòng `dstport=8000`.
