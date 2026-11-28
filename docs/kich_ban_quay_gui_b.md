# Kịch bản quay GUI — buổi B (KS2 → KS5) · 14 take · ~13 phút

Buổi B nối sau buổi A (`docs/kich_ban_quay_gui.md`, G01-G20), nên số take chạy từ G21. **File này đọc một
mình là đủ**: mục 3 ghi lại cách bấm từng màn hình (đối chiếu video quay buổi A ngày 2026-11-27), mỗi take ở
mục 4 ghi từng cú bấm kèm vị trí.

Người phòng thủ bấm trên GUI Velociraptor. Terminal chỉ đóng vai kẻ tấn công trên Kali (`probe`, `web`,
`attack`, `dump`); mọi lệnh đó đi từ Kali qua DNAT của FW01 như người ngoài Internet.

Cách đọc:
- Dòng `mm:ss-mm:ss` là việc làm trên màn hình. Mỗi cú bấm ghi **bấm gì, ở đâu**, và **→** là thứ phải hiện ra.
- Dòng `>` là phụ đề, lồng tiếng sau. Số trong phụ đề thì **đọc đúng số đang hiện**.
- **Trước:** là việc làm ở terminal 2 trước khi bấm Record. **Đúng:** là thứ phải thấy trên màn hình.
- `(chưa đối chiếu ảnh)` = tên hoặc vị trí lấy từ cấu hình, chưa có ảnh GUI xác nhận. Nút nào chưa chắc thì rê
  chuột lên đọc chú thích trước khi bấm.

| # | Take | Dài | Trả lời |
|---|---|---|---|
| G21 | Hai máy Linux đang được giám sát | 0:30 | YC2 |
| G22 | Nhãn nào nhận luật nào, đọc log gì | 0:45 | GY4, GY2 |
| G23 | KS2: bản tin IOC buổi sáng | 0:25 | YC4 |
| G24 | KS2: một hunt, ba câu hỏi (wizard) | 1:30 | YC4 |
| G25 | KS2: theo dõi hunt | 0:30 | YC4 |
| G26 | KS2: kết quả từng máy | 1:00 | YC4, GY2 |
| G27 | KS2: nâng IOC thành luật giám sát | 0:50 | GY2, YC5 |
| G28 | KS2: kẻ tấn công thử lại, cảnh báo về | 0:35 | GY4 |
| G29 | KS5: upload web shell, ba cảnh báo | 1:20 | YC1, GY4 |
| G30 | KS5: đọc mật khẩu, dump DB01 | 1:15 | GY4 |
| G31 | KS5: cách ly WEB01 | 1:10 | YC1 |
| G32 | KS5: dòng thời gian hai máy | 1:00 | YC4, GY4 |
| G33 | KS5: hunt web shell trên mọi máy Linux | 1:10 | YC4, YC2 |
| G34 | Gỡ cách ly | 0:25 | YC1 |

---

## 1. Chuẩn bị (~20 phút, không quay)

Buổi A phải tắt xong ba máy Windows (`./infra/quay.sh down` tắt cả 5 máy; buổi B bật lại từ đầu).

**[WSL - terminal 2]**
```bash
cd ~/02_school/IDPS/lth_IDS_IPS/project
./infra/quay_b.sh start
```
`Mong đợi:` dòng cuối `Total running VMs: 5` (FW01, VR-SRV, DB01, WEB01, Kali).
- Máy treo ở hộp thoại "side channel mitigations" → đóng hộp thoại đó trong cửa sổ VMware.
- `Không đủ RAM` từ `budget` → còn máy buổi A đang chạy, tắt nó trước.
- Hộp thoại VMware `The process cannot access the file because another process has locked a portion of the
  file … velolab-ubuntu-base-cl1.vmdk` (xảy ra 2026-11-28 với WEB01, do khoá `.lck` mồ côi sau lần tắt
  không sạch) → bấm OK, `vmrun list` phải không có WEB01, rồi xoá khoá của máy đó và chạy lại `start`:
  ```bash
  cd /mnt/d/virtualization/VMWares/velolab/WEB01 && rm -rf ./*.lck
  ```
  Dòng `zsh: no matches found: *.lck` ở lệnh `ls` sau đó là bình thường (không còn khoá).

Đợi Kali vào màn hình đăng nhập, đăng nhập, mở terminal trong Kali:

**[Kali - terminal]**
```bash
ip -4 a show eth0
```
`Mong đợi:` một dòng `inet 10.81.11.x/24`. Lấy IP đó, **không** lấy `172.x` (cầu Docker).

**[WSL - terminal 2]** — thay `<IP_KALI>` bằng IP vừa đọc
```bash
./infra/quay_b.sh prep <IP_KALI>
```
`Mong đợi:` lần lượt in:
- `web01, db01 online`
- `NAT trả lời, discord.com 200, event_max_wait: 5`
- `Kali SSH được, DNAT có, DVWA trả 200 từ Kali`
- `Đã lưu Custom.Velolab.Alert.Discord`, rồi `Server che đúng -p<mật khẩu>`
- `audit của nhân đang bật (enabled 1)`, `Có 1 tin [AuthFail][MariaDB]`, `Mỗi artifact một bản trong bảng giám sát`
- `Đã gửi 3 request probe`
- 5 bước `thu`: `Ô G22 ra đủ…`, `Ô G26 đúng…`, `Ô G27 đúng…`, `Ô G32 chạy được…`, hunt nháp KS5 `2/2 máy xong`
- `200 -> 000 -> 200 (cách ly cắt web, gỡ xong phục vụ lại)`, `WEB01 không còn nhãn Quarantine`
- `Kênh Discord im`, `Đường hầm 8889 sống (401)`, 3 dòng `Tab n:`, cuối cùng `Prep buổi B xong`.

Nhánh hỏng hay gặp:
- `FW01 không ping được 10.81.11.2` → PowerShell admin trên Windows: `Restart-Service 'VMware NAT Service'`, chạy lại prep.
- `IP Kali … không cùng dải WAN` → gõ nhầm IP hoặc lấy IP Docker; đọc lại `ip -4 a show eth0`.
- `Ô G26 không ra đúng` kèm `[x] … Raddr sai tên/kiểu` hoặc `sai nguồn Netstat` → câu VQL G26 chưa khớp
  artifact Netstat của bản này; **dừng, không quay KS2** cho tới khi sửa `infra/gui_vql/ks2_1_ket_qua.vql`.
- `Chưa có AuthFail` từ DB01 → DB01 nhận luật muộn (gặp 2026-11-28 sáng, lần sau thì có); chạy lại
  `./infra/t91_kb56.sh prep-db`. Cần dòng này cho G30 và G32.
- `Có N tin trong 150 s qua` → chờ 1-2 phút, `./infra/quay_b.sh quiet` tới khi ra 0.

Prep chạy lại được nhiều lần. Chỉ diễn tập lại các ô VQL: `./infra/quay_b.sh thu`.
**Không chạy `t81_kb4.sh cleanup`, `t91_kb56.sh cleanup` hay `s2_ioc.sh clean` giữa chừng**: ba lệnh đó gỡ bảng
giám sát Linux và dữ liệu KS2; lỡ chạy thì chạy lại `prep`.

Khi `prep` in tới bước 4, mở terminal 1 và để nguyên suốt buổi (đường hầm 8889 cho Firefox):

**[WSL - terminal 1]**
```bash
cd ~/02_school/IDPS/lth_IDS_IPS/project
./infra/t11_vr_server.sh gui
```

Đặt một lần trên Windows:
1. **Firefox:** tab 1, 2, 3 lần lượt dán 3 URL `prep` in ra: `#/search/all`, web01, db01. Đăng nhập `admin`.
   Zoom sao cho bảng đọc được ở 1080p, rồi giữ nguyên.
2. **GUI:** User Settings (cờ lê trong ô `admin` ở góc trên phải): `Language` English; `Display timezone`
   giờ Việt Nam nếu có. Cột giờ còn đuôi `Z` là giờ UTC, khi đọc thì nói "giờ UTC".
3. **Discord:** cuộn tới tin mới nhất rồi thu nhỏ; chỉ mở ở G28-G30.
4. **Terminal 2:** `clear`, bấm `Esc`, rộng ≥ 100 cột (`tput cols`).
5. **Snipping Tool:** chọn vùng quay cả màn hình một lần. Quay xong đổi tên file theo tên ở tiêu đề take.

## 2. Luật khi quay

- **Không lên hình:**
  - `infra/build/secrets.env`;
  - chế độ `Logs` của `Custom.Velolab.Alert.Discord` (in URL webhook);
  - `Raw Data` của `Custom.Velolab.Linux.WebShellExec` và tab `Notebook` của flow hoặc hunt nào đọc thẳng
    artifact đó: cột `CmdLine` có `mariadb-dump … -p<mật khẩu DB>`. Chỉ xem qua ô G32, nơi đã thay bằng `-p***`;
  - màn hình Kali (không quay cửa sổ VMware).
- **Không bấm vào chip nhãn ở dòng `Labels`** của trang client (`Linux-Web`, `Linux-DB`, `Quarantine`): dấu **×**
  trên chip là xoá nhãn. Mất nhãn `Linux-Web` thì WEB01 ngừng nhận luật giám sát, cảnh báo im. Trên trang
  client cũng không bấm nút hình thẻ (tag) cạnh nút hộp cứu thương. Không bôi đen chữ.
  *(Bài học buổi A: 2026-11-27 WIN-01 mất nhãn `Windows-User` vì bấm nhầm.)*
- Bấm xong thì dừng tay 1-2 s để người xem kịp nhìn.
- Ô regex và ô tên trong wizard tự bật bảng gợi ý: gõ liền, **không bấm Enter hay Tab**, gõ xong bấm chuột ra ngoài.
- **Luôn đọc lại bước `Review` trước khi bấm `Launch`** (xem mục 3.4). Buổi A có take G11 Launch rồi mới thấy
  `Review` thiếu dòng `DateAfter` (mốc giờ chưa lưu), WIN-02 ra 8 dòng thay vì 0; hunt đã Launch thì phải nhờ
  Claude xoá rồi quay lại từ đầu.
- Bố cục: **A** = Firefox `F11` toàn màn hình. **B** = Firefox 2/3 trái; 1/3 phải có Discord ở trên, terminal 2
  ở dưới. **C** = như B nhưng không có Discord. **N** = Notepad 1/3 trái, Firefox 2/3 phải.
- Tin Discord đã che `-p<mật khẩu>` thành `-p***` (artifact `Custom.Velolab.Alert.Discord`, nạp ở prep bước 4).
  Tin của lệnh thử sai mật khẩu cũng hiện `-p***`, không hiện chữ `wrong`.
- Có thể về **2 tin giống hệt** cho cùng một request Apache (đã thấy ở lượt 24/11). Đọc là một sự kiện.

---

## 3. Cách bấm trong GUI (dùng cho mọi take)

### 3.1 Thanh trái và các trang

Thanh dọc bên trái là các biểu tượng; **bấm ≡ (ba gạch) ở trên cùng của nó để mở rộng thành tên** (`Home`,
`Hunt Manager`, `View Artifacts`, `Server Events`, `Server Artifacts`, `Notebooks`, `Users`, `Host
Information`, `Virtual Filesystem`, `Collected Artifacts`, `Client Events`, `Documentation`). Không nhớ biểu
tượng nào thì mở rộng ra rồi bấm tên.

| Nơi | Cách vào | Dùng ở |
|---|---|---|
| Danh sách client | URL tab 1 (`#/search/all`) | G21 |
| Trang một client | bấm chip `Client ID` màu xanh ở cột đầu bảng client, hoặc URL tab 2 / tab 3 | G21, G31, G34 |
| Hunt Manager | biểu tượng **tâm ngắm** (tô xanh khi đang ở trang hunt) | G24, G25, G26, G33 |
| Notebook **của một hunt** | Hunt Manager → bấm dòng hunt → tab `Notebook` dưới bảng hunt. URL có dạng `…#/hunts/H.xxxx/notebook` | G26, G33 |
| Trang **Notebooks** độc lập | biểu tượng **cuốn sổ** (tô xanh khi URL là `#/notebooks`) | G22, G27, G32 |

Hai nơi cùng gọi là "notebook": notebook của hunt **không** nằm ở trang Notebooks. Lúc mới dựng, trang
Notebooks trống là bình thường (`Table contains no data`, vùng dưới ghi `Select a notebook from the list above.`).

### 3.2 Trang client
Thanh công cụ dưới ô tìm kiếm, từ trái sang: `Interrogate`, `VFS`, `Collected`, **hộp cứu thương**
(`Quarantine Host`; khi máy đã cách ly nút này đổi thành **virus gạch chéo**, `Unquarantine Host`), nút thẻ
(**không bấm**). Phía phải thanh đó: `Overview`, `VQL Drilldown`, `Shell`. Dòng `Labels` ở phần `Overview`
hiện các chip nhãn (xem luật: không bấm).
- Quay về bảng client: `Alt+←` hoặc bấm tab 1.
- Tìm máy: ô `Search clients` trên cùng; bấm nút `Show All` để liệt kê tất cả.

### 3.3 Hunt Manager
- Bảng hunt ở trên, cột `State | Tags | HuntId | Description | Created | Started | Expires | Scheduled | Creator`,
  hunt mới nhất ở dòng đầu. **Bấm vào dòng** thì dòng tô xanh và phần dưới hiện bốn tab `Overview`, `Requests`,
  `Clients`, `Notebook`.
- Hàng nút phía trên bảng, nút **đầu tiên bên trái là dấu `+`** (`New Hunt`).
- Hunt buổi quay là dòng có `Creator` = `admin` và `Created` mới nhất. Dòng `Creator` = `velolab-api` là lượt
  chạy cũ hoặc diễn tập, bỏ qua (hunt diễn tập mang mô tả `zz-dien-tap`, đã xoá).

### 3.4 Wizard tạo hunt (`New Hunt`)
Hộp thoại phủ gần hết màn hình. **Thanh bước ở đáy hộp thoại**, từ trái sang: `Configure Hunt`, `Select
Artifacts`, `Configure Parameters`, `Specify Resources`, `Review`, `Launch`. Muốn sang bước nào thì **bấm thẳng
tên bước đó** (không có nút Next); bước chưa làm được còn xám mờ. Nút ✕ ở góc trên phải đóng hộp thoại (mất hết).

**Bước `Configure Hunt`** (các ô từ trên xuống):
1. `Description`: bấm vào ô chữ lớn, gõ mô tả. Đọc lại ngay: chữ gõ nhanh có lần ra thiếu hoặc dư ký tự.
2. `Include Condition`: bấm ô chọn (mặc định `Run everywhere`) → danh sách 3 mục `Run everywhere`, `Match by
   label`, `Operating System` → bấm `Operating System`.
3. Dòng mới `Operating System Included` hiện ra ngay dưới → bấm ô chọn → bấm hệ điều hành (`Linux`).
4. `Hunt State`: tick ô vuông `Start Hunt Immediately`.
5. Dải xanh `Estimated affected clients N` ở dưới cho biết số máy sẽ nhận hunt (có hệ điều hành đã chọn).
   Các ô `Tags`, `Expiry`, `Exclude Condition`, `Orgs` để nguyên.

**Bước `Select Artifacts`:** cột trái là ô `Search for artifacts...` rồi danh sách artifact; cột phải là mô
tả artifact đang chọn. Mỗi artifact:
1. bấm vào ô `Search for artifacts...`, `Ctrl+A`, gõ tên đầy đủ (ví dụ `Linux.Sys.LogHunter`);
2. bấm **đúng dòng** có tên đó trong danh sách (dòng tô xanh đậm, cột phải hiện mô tả);
3. artifact đã chọn ở lần trước vẫn còn chọn; không cần bấm lại.

**Bước `Configure Parameters`:** danh sách accordion, mỗi artifact đã chọn một dòng với mũi tên `⌄` ở mép
phải. **Bấm dòng artifact (hoặc mũi tên) để mở**; trong dòng mở ra có ô lọc `Filter artifact parameter name`
(gõ tên tham số để chỉ còn ô đó) rồi các tham số: tên ở bên trái, ô nhập ở bên phải.
- Ô chữ: bấm vào ô → `Ctrl+A` → gõ hoặc `Ctrl+V` (không có nút xác nhận, chữ nằm lại ngay).
- Tham số kiểu bool là **công tắc**; bấm một lần thì công tắc xanh = bật.
- Bấm lại dòng artifact để đóng nó trước khi mở dòng khác.

**Bước `Review`:** khung JSON `start_request` liệt kê `artifacts` và `specs` → từng artifact với
`parameters.env` (các cặp `key`/`value`). **Mỗi khi quay wizard, rê qua khối JSON và đối chiếu từng giá trị
mình gõ** (mô tả, hệ điều hành, tham số). Thiếu hoặc sai → bấm lại bước đó để sửa, đừng Launch.

**Bấm `Launch`** (tên bước ngoài cùng bên phải ở đáy) → hộp thoại đóng, bảng hunt có dòng mới ở đầu.

### 3.5 Notebook và ô (cell)
**Tạo notebook mới** (trang Notebooks độc lập):
1. biểu tượng cuốn sổ → ở hàng nút phía trên danh sách, bấm nút **`+` đầu tiên bên trái** (`New Notebook`);
2. hộp thoại `New Notebook: Configure Notebook` có `Name` (đang điền `New Notebook`), `Description`, `Public`,
   `Collaborators`. Bấm vào ô `Name` → `Ctrl+A` → gõ tên mới. Các ô khác để nguyên;
3. thanh bước ở đáy hộp thoại: `Configure Notebook`, `Select Template`, `Configure Parameters`, `Review`,
   `Launch`. **Bấm `Launch`** (không cần qua bước giữa);
4. danh sách có dòng mới (`Name` = tên vừa gõ, `Creator` admin). **Bấm dòng đó** để mở: vùng dưới hiện ô
   `Welcome to Velociraptor notebooks!`.

**Ô là các khối xếp dọc.** Chỉ ô **đang chọn** mới có viền và thanh nút ở đầu ô; muốn chọn thì bấm vào tiêu đề
hoặc vùng trống của ô. Trong thanh nút của ô đã chọn chỉ cần hai nút: **bút chì** (`Edit Cell`) và **`+▾` ngoài
cùng bên phải** (`Add Cell`). Các nút khác không bấm.

**Khung soạn** = khung có **số dòng ở lề trái**, hiện khi ô ở chế độ sửa (thanh nút đổi thành 4 nút ngắn). Ô chỉ
hiện chữ và bảng, không có số dòng, là chưa ở chế độ sửa: `Ctrl+V` lúc đó không vào đâu. Chạy ô: **`Ctrl+Enter`
khi con trỏ đang trong khung soạn**.

**Sửa ô có sẵn** (G26): bấm vào ô → bút chì → bấm vào khung có số dòng → `Ctrl+A` → `Ctrl+V` → `Ctrl+Enter`.

**Thêm ô VQL** (G22, G27, G32). **Ô mới luôn chèn ngay TRÊN ô đang chọn**, không phải dưới (đo trên ảnh
2026-11-27). Muốn ô mới nằm dưới ô A thì chọn ô **ngay dưới** A:
1. Bấm vào ô Y (ô nằm ngay dưới chỗ muốn chèn) cho nó có viền và thanh nút. Mỗi take ghi sẵn Y.
2. Bấm `+▾` → chọn `VQL`.
3. Ô mới xuất hiện **ngay trên ô Y**, chưa có bảng (có thể hiện `Please specify a query to run`).
4. Bấm bút chì của ô mới → hiện khung có số dòng.
5. Bấm vào khung → `Ctrl+V`. Dòng đầu phải là `/*` hoặc `#`.
6. `Ctrl+Enter`.

`Mong đợi:`
- Ô mới nằm ngay trên ô Y, sau `Ctrl+Enter` hiện bảng kết quả.
- Vẫn `Please specify a query to run` → khung chưa mở hoặc `Ctrl+V` chưa vào; làm lại bước 4-5.
- Dán ra câu của take trước → clipboard cũ; chạy lại `./infra/quay_b.sh G<số take>` rồi dán lại.
- Ô mới nằm sai chỗ → bước 1 chọn nhầm ô; xoá ô đó và làm lại.

### 3.6 Bảng trong ô: Sort, Filter
- Rê chuột lên **chữ tiêu đề** của cột (dòng xám trên cùng của bảng) thì hiện nút nhỏ cạnh chữ: `Sort`, `Filter`.
- `Filter`: rê tiêu đề → `Filter` → gõ biểu thức → `Enter`.
- Bộ lọc đang bật hiện thành nút ở góc phải trên của bảng (dạng `Host ( DB01 ) ▼`); bấm nút đó để bỏ.
- Chân bảng hiện `0-10/18` = đang xem 10 hàng đầu trong 18 hàng; lọc xong còn `0-4/4`. Màn hình thật bắt đầu từ `0-`.

### 3.7 Flow (thu thập) của một client
Trang client → nút `Collected` → bảng flow, dòng mới nhất ở đầu. **Bấm dòng flow** → các tab `Artifact
Collection`, `Uploaded Files`, `Requests`, `Results`, `Log`. `Results` có ô chọn nguồn khi flow có nhiều
artifact. Dấu `+` (`New Collection`) ở hàng nút phía trên bảng flow mở một wizard giống 3.4 nhưng cho một máy.

### 3.8 Cách ly và gỡ cách ly
- Cách ly: trang client → **hộp cứu thương** → hộp thoại `Quarantine host` (có ô `Quarantine Message` và hai
  nút `Close`, `Yes do it!`) → **`Yes do it!`**. Sau ~5 s chip `Quarantine` hiện ở `Labels` và nút đổi thành
  virus gạch chéo.
- Gỡ: nút **virus gạch chéo** (`Unquarantine Host`). Buổi A không hiện hộp xác nhận; nếu hiện thì bấm đồng ý.
  **Không bấm × trên chip `Quarantine`**: × chỉ xoá nhãn, không tạo flow gỡ luật, máy vẫn bị chặn.
- Hộp thoại cách ly trên máy Linux giống máy Windows (cùng trang client); flow là `Linux.Remediation.Quarantine`.

---

## 4. Các take

### G21 · Hai máy Linux đang được giám sát · 0:30 · `G21-clients-linux.mp4`

**Ở:** A, tab 1 (`#/search/all`).
**Đúng:** web01 và db01 chấm xanh.

- `00:00-00:10` rê chuột dọc cột trái của bảng, qua hai chấm xanh web01 rồi db01.
  > "Buổi thứ hai là hai máy Linux: máy chủ web WEB01 trong vùng DMZ và máy cơ sở dữ liệu DB01 trong
  > vùng SERVER. Các máy Windows tắt nên hiện tam giác."
- `00:10-00:22` bấm chip `Client ID` màu xanh của dòng web01 → trang client mở. Rê chuột qua dòng `Labels` và
  dòng `Last Seen IP`. Chỉ rê, không bấm chip nhãn.
  > "WEB01 mang nhãn Linux-Web, DB01 mang nhãn Linux-DB. Nhãn quyết định máy nhận luật giám sát nào."
- `00:22-00:30` `Alt+←` về bảng client.

`Mong đợi:` web01 hoặc db01 hiện tam giác → máy chưa check-in, chờ 1 phút rồi `F5`; vẫn tam giác thì chạy lại
`./infra/quay_b.sh prep <IP_KALI>`.

---

### G22 · Nhãn nào nhận luật nào, đọc log gì · 0:45 · `G22-giam-sat.mp4`

**Trước:** `./infra/quay_b.sh G22`. `Mong đợi:` `[ok] Đã chép b0_giam_sat.vql vào clipboard Windows`.
**Ở:** A.
**Đúng:** bảng có hàng `Custom.Velolab.Linux.MariaDBEvents`.

- `00:00-00:12` tạo notebook rồi thêm ô:
  1. bấm biểu tượng cuốn sổ ở thanh trái → trang Notebooks;
  2. bấm nút `+` đầu tiên bên trái hàng nút phía trên danh sách → hộp thoại `New Notebook`;
  3. bấm vào ô `Name`, `Ctrl+A`, gõ `Buoi B giam sat`;
  4. bấm `Launch` ở thanh bước đáy hộp thoại;
  5. bấm dòng `Buoi B giam sat` trong danh sách → hiện ô `Welcome to Velociraptor notebooks!`;
  6. **Thêm ô VQL** (3.5) với Y = ô `Welcome…`: bấm vào ô `Welcome…` → `+▾` → `VQL` → bút chì của ô mới →
     bấm vào khung có số dòng → `Ctrl+V` → `Ctrl+Enter`.
  > "Velociraptor không có sẵn luật cho log Apache hay MariaDB, nên nhóm tự viết artifact."
- `00:12-00:40` rê chuột từng hàng của bảng kết quả: cột `Artifact` rồi cột `MoTa`.
  > "Ba nguồn log khác nhau trên hai máy: log truy cập của Apache, lời gọi chạy chương trình của nhân
  > Linux qua auditd, và general log của MariaDB. Mỗi artifact là một câu VQL chạy liên tục trên máy,
  > thấy dòng khớp là gửi về server ngay."
- `00:40-00:45` giữ yên.

`Mong đợi:` nhánh hỏng xem 3.5 (**Thêm ô VQL**). Bảng trống → bảng giám sát bị gỡ, chạy lại `prep`.
Mục tạo notebook: `Launch` bấm rồi mà danh sách vẫn trống → bấm lại biểu tượng cuốn sổ để làm mới.

---

### G23 · KS2: bản tin IOC buổi sáng · 0:25 · `G23-ks2-advisory.mp4`

**Trước:** `./infra/quay_b.sh G23` (mở `evidence/KS2/advisory.txt` bằng Notepad), sắp bố cục N.
**Đúng:** Notepad có dòng `IOC_File_Signature: VELOLAB-KS2-VULNLIB`.

- `00:00-00:25` rê chuột (không bấm) lần lượt qua dòng `IOC_File_Signature`, `IOC_Log_Regex`, `IOC_C2_IP`.
  > "Tình huống thứ tư: sáng nay có bản tin lỗ hổng của một thư viện ghi log. Bản tin cho ba dấu hiệu:
  > chuỗi đặc trưng trong file thư viện, chuỗi kẻ tấn công để lại trong log web khi dò, và địa chỉ IP
  > của kẻ tấn công. Câu hỏi là máy nào của mình dính."

Đóng Notepad sau take (nút ✕ góc trên phải cửa sổ Notepad, không lưu gì).

---

### G24 · KS2: một hunt, ba câu hỏi · 1:30 · `G24-ks2-wizard.mp4`

**Trước:** `./infra/quay_b.sh G24`. `Mong đợi:` `[ok] Đã chép ks2_yara.txt vào clipboard Windows`.
**Ở:** A, Hunt Manager (tâm ngắm).
**Đúng:** bảng hunt có dòng `KS2 - IOC …` với `Scheduled` 2.

- `00:00-00:12` bấm dấu `+` ở đầu hàng nút phía trên bảng hunt (`New Hunt`) → bước `Configure Hunt`:
  1. bấm ô `Description`, gõ `KS2 - IOC VELOLAB-ADV-2026-001`, đọc lại;
  2. `Include Condition` → bấm ô chọn → `Operating System`;
  3. ô `Operating System Included` vừa hiện → bấm → `Linux`;
  4. tick `Start Hunt Immediately`. Dải xanh `Estimated affected clients` hiện số máy Linux.
  > "Hỏi mọi máy Linux cùng lúc. Máy Windows đang tắt không bị gửi việc, nên hunt không phải chờ máy
  > không trả lời."
- `00:12-00:35` bấm tên bước `Select Artifacts` ở đáy. Cho từng artifact (3 lần): bấm ô `Search for artifacts...`
  → `Ctrl+A` → gõ tên → bấm đúng dòng có tên đó. Lần lượt: `Generic.Detection.Yara.Glob`,
  `Linux.Sys.LogHunter`, `Linux.Network.NetstatEnriched`.
  > "Ba câu hỏi ứng với ba dấu hiệu: YARA tìm file mang chuỗi đặc trưng, LogHunter tìm chuỗi dò trong
  > log, Netstat xem có kết nối nào tới IP kẻ tấn công."
- `00:35-01:10` bấm tên bước `Configure Parameters`. Ba dòng accordion hiện ra theo thứ tự đã chọn:
  1. bấm dòng `Generic.Detection.Yara.Glob` để mở. Ô `PathGlob`: bấm vào ô → `Ctrl+A` → gõ `/var/www/**`. Ô
     `YaraRule`: bấm vào ô → `Ctrl+A` → `Ctrl+V` (ô có thể nằm dưới, cuộn xuống hoặc gõ `YaraRule` vào ô lọc
     `Filter artifact parameter name`). Các tham số khác để nguyên;
  2. bấm lại dòng `Generic.Detection.Yara.Glob` để đóng, bấm dòng `Linux.Sys.LogHunter` để mở. Ô
     `TargetFiles`: bấm → `Ctrl+A` → gõ `/var/log/apache2/*`. Ô `SearchRegex`: bấm → `Ctrl+A` → gõ
     `VELOLAB-KS2-PROBE`, rồi bấm chuột ra vùng trống (không Enter);
  3. dòng `Linux.Network.NetstatEnriched`: không đổi gì.
  > "Luật YARA chỉ một dòng, lấy nguyên chuỗi trong bản tin. LogHunter đọc mọi file log của Apache,
  > kể cả file đã xoay vòng."
- `01:10-01:25` bấm tên bước `Review`. Rê chuột trong khối JSON qua `"PathGlob"`, `"YaraRule"`, `"TargetFiles"`,
  `"SearchRegex"`: phải có đủ bốn dòng với đúng giá trị. Thiếu dòng nào thì bấm lại `Configure Parameters` sửa.
- `01:25-01:30` bấm `Launch`.

`Mong đợi:`
- Ô `YaraRule` sau `Ctrl+V` là một dòng bắt đầu `rule Velolab_KS2_VulnLib` (ô kiểu `yara`, chưa đối chiếu ảnh
  xem là ô chữ hay trình soạn thảo; nếu `Ctrl+V` không vào, bấm đúng vào vùng chữ của ô rồi dán lại).
- Không thấy `TargetFiles`/`SearchRegex` → bấm nhầm dòng artifact; bấm đúng dòng `Linux.Sys.LogHunter` để mở.
- Tên tham số lấy từ định nghĩa artifact trên server (`Generic.Detection.Yara.Glob`: `PathGlob`, `YaraRule`,
  `UploadHits`…; `Linux.Sys.LogHunter`: `TargetFiles`, `SearchRegex`, `FilterRegex`…); vị trí ô trên màn hình
  chưa đối chiếu ảnh.
- `Estimated affected clients` ≠ 2 → fw01 (dữ liệu offline) hoặc máy Windows có thể được tính; đọc số đang hiện,
  `Scheduled` sau Launch mới là số máy thật (phải 2).
- Gõ vào ô regex bật bảng gợi ý → không bấm Enter/Tab, bấm chuột ra ngoài.

---

### G25 · KS2: theo dõi hunt · 0:30 · `G25-ks2-progress.mp4`

**Ở:** A, Hunt Manager.
**Đúng:** `Finished` 2.

- `00:00-00:12` bấm dòng `KS2 - IOC …` ở đầu bảng hunt (dòng tô xanh) → tab `Overview` dưới bảng. Rê chuột
  qua `Total scheduled`, `Finished`.
  > "Hai máy xong gần như ngay lập tức."
- `00:12-00:30` bấm tab `Clients` → rê chuột qua cột `Duration` và `TotalRows`.
  > "Mỗi máy trả lời ba câu hỏi trong chưa tới hai giây. Cả hai đều có hàng vì Netstat luôn trả các
  > kết nối đang mở; cần đọc kết quả mới biết máy nào dính."

---

### G26 · KS2: kết quả từng máy · 1:00 · `G26-ks2-ketqua.mp4`

**Trước:** `./infra/quay_b.sh G26`. `Mong đợi:` `[ok] Đã chép ks2_1_ket_qua.vql …`.
**Ở:** A, Hunt Manager → dòng `KS2 - IOC …` đang tô xanh → tab `Notebook` (URL có `#/hunts/H.…/notebook`).
**Đúng:** hàng web01 `File_YARA` = 1.

- `00:00-00:08` **Sửa ô có sẵn** ở ô trên cùng: bấm vào ô → bút chì → bấm vào khung có số dòng → `Ctrl+A` →
  `Ctrl+V` → `Ctrl+Enter`.
  > "Gộp ba câu trả lời thành một bảng, mỗi máy một hàng."
- `00:08-00:22` rê chuột hàng web01: `File_YARA` → `Log_IOC` → `Log_IOC_hom_nay`.
  > "WEB01 có file thư viện dính lỗ hổng. Log web có các dòng dò mang chuỗi trong bản tin, trong đó
  > một số là hôm nay; các dòng còn lại là lượt dò những ngày trước, vẫn nằm trong file log đã xoay vòng."
- `00:22-00:40` rê chuột `Ket_noi_toi_IP_IOC` rồi `Ket_noi_toi_VR_SRV` ở cả hai hàng.
  > "Không máy nào đang nối tới IP kẻ tấn công. Số không này đáng tin vì cùng câu đó vẫn thấy kết nối
  > của agent về server Velociraptor, tức Netstat có đọc được."
- `00:40-01:00` rê chuột cả hàng db01.
  > "DB01 đã quét và sạch cả ba câu, khác với máy không trả lời. Một hunt, chưa tới hai giây, trả lời
  > xong câu hỏi máy nào dính."

`Mong đợi:` `Log_IOC` (~23) lớn hơn `Log_IOC_hom_nay` (~15) là bình thường (lượt cũ); db01 toàn 0; đọc đúng số đang hiện.
`Ket_noi_toi_VR_SRV` = 0 → câu Netstat không đọc được cột, đừng nói "không có kết nối tới Kali"; quay lại prep.

---

### G27 · KS2: nâng IOC thành luật giám sát · 0:50 · `G27-ks2-luat.mp4`

**Trước:** `./infra/quay_b.sh G27`. `Mong đợi:` `[ok] Đã chép ks2_2_luat.vql …`.
**Ở:** A, trang Notebooks → bấm dòng `Buoi B giam sat` (notebook đã tạo ở G22).
**Đúng:** bảng 5 hàng, hàng cuối `KS2_IOC`.

- `00:00-00:08` **Thêm ô VQL** với Y = ô dưới cùng của notebook (ô `Welcome…`): bấm vào ô `Welcome…` → `+▾` →
  `VQL` → bút chì của ô mới → bấm vào khung → `Ctrl+V`. **Chưa chạy.** Ô mới nằm trên ô `Welcome…`, tức ngay
  dưới ô G22 (nếu G22 vẫn còn trong notebook).
  > "Hunt trả lời chuyện đã xảy ra. Còn lần dò sau thì phải biết ngay lúc nó xảy ra."
- `00:08-00:25` rê chuột khối `Rules`, dừng ở dòng `KS2_IOC,VELOLAB-KS2-PROBE`.
  > "Luật của ApacheEvents là một bảng tham số: mỗi dòng một nhãn và một biểu thức. Em chỉ thêm một
  > dòng mang chuỗi trong bản tin, câu VQL của artifact giữ nguyên."
- `00:25-00:32` rê chuột hai dòng `rm_client_monitoring`, `add_client_monitoring`.
  > "Rồi áp lại cho nhãn Linux-Web: mọi máy mang nhãn này nhận luật mới."
- `00:32-00:36` `Ctrl+Enter` (con trỏ vẫn trong khung), bỏ tay khỏi chuột.
- `00:36-00:50` rê chuột hàng cuối của bảng kết quả.
  > "Bảng đọc ngược từ server: luật KS2_IOC đã nằm trong bảng giám sát."

`Mong đợi:` bảng 5 hàng có `KS2_IOC`. Bảng 4 hàng → `add_client_monitoring` chưa chạy, xem ô có báo lỗi không.
**Không bấm nút làm mới (`Recalculate`) của ô này lần nữa** (chạy lại vô hại, nhưng mất thời gian).

---

### G28 · KS2: kẻ tấn công thử lại, cảnh báo về · 0:35 · `G28-ks2-watch.mp4`

**Trước (không quay):** `./infra/quay_b.sh G28`. `Mong đợi:` `WEB01 đã nạp lại bảng sự kiện, audit procmon
có, enabled 1` rồi `WEB01 đã nhận luật KS2_IOC`. Dòng `Bảng giám sát chưa có KS2_IOC` → G27 chưa chạy.
Sắp bố cục B; Discord cuộn tới tin mới nhất; terminal 2 `clear`, gõ sẵn `./infra/quay_b.sh probe`, chưa Enter.

**Đúng:** Discord có tin `[KS2_IOC][Apache]` trong 30 s.

- `00:00-00:05` bấm vào cửa sổ terminal, `Enter`.
  > "Kẻ tấn công quay lại dò tiếp."
- `00:05-00:25` đưa chuột sang cửa sổ Discord, chờ tin `[KS2_IOC]`, rê chuột qua nhãn và IP.
  > "Vài giây sau cảnh báo về Discord, mang đúng nhãn KS2_IOC và IP nguồn."
- `00:25-00:35` giữ yên.

`Mong đợi:` tin về sau 6-10 s (đo 28/11: 9 s). Quá 30 s chưa có tin → dừng quay, chạy `./infra/quay_b.sh G28` lần nữa rồi quay lại take.

---

### G29 · KS5: upload web shell, ba cảnh báo · 1:20 · `G29-ks5-attack.mp4`

**Trước:** bố cục B. Discord cuộn tới tin mới nhất. Terminal 2: `clear`, gõ sẵn `./infra/quay_b.sh attack`.
**Không cắt ở giữa take** (tua nhanh được).

**Đúng:** Discord có tin `[high][WebShellExec]`.

- `00:00-00:25` `Enter` ở terminal; rê chuột dòng upload và dòng `uid=33(www-data)`.
  > "Tình huống thứ năm: kẻ tấn công vào trang web của công ty, lợi dụng chức năng tải ảnh để đưa lên
  > một file PHP, rồi gọi nó để chạy lệnh trên máy chủ."
- `00:25-01:00` đưa chuột sang Discord, rê lần lượt ba loại tin.
  > "Ba cảnh báo đúng trình tự: tải file PHP lên, gọi file đó, và lệnh hệ điều hành chạy dưới user của
  > web server. Hai tin đầu đọc từ log Apache; tin thứ ba đọc từ auditd, không phụ thuộc log web."
- `01:00-01:20` giữ khi terminal in `Có N cảnh báo WebShellExec`.

`Mong đợi:` đủ 3 tin Upload, WebShellCall, WebShellExec trong ~10 s (đo 28/11). Có Upload, WebShellCall mà không có WebShellExec → audit của nhân tắt; sau take chạy lại
`./infra/quay_b.sh G28` (nạp lại WEB01) rồi `./infra/t81_kb4.sh cleanup` và `./infra/quay_b.sh prep <IP_KALI>`
(cleanup gỡ luôn bảng giám sát), rồi quay lại G29.

---

### G30 · KS5: đọc mật khẩu, dump DB01 · 1:15 · `G30-ks5-dump.mp4`

**Trước:** giữ bố cục B. Terminal 2: `clear`, gõ sẵn `./infra/quay_b.sh dump`, chưa Enter.
**Đúng:** terminal in `dump.sql có N byte` với N > 0.

- `00:00-00:20` `Enter`; rê chuột 4 dòng `db_…`.
  > "Qua web shell, kẻ tấn công đọc file cấu hình của web và lấy được tài khoản database."
- `00:20-00:40` rê chuột dòng `thử mật khẩu sai`, rồi dòng `dump.sql có … byte`.
  > "Thử sai một lần, rồi dùng mật khẩu thật để dump toàn bộ database từ DB01 sang."
- `00:40-01:00` rê chuột 4 dòng `SQL_NO_CACHE`.
  > "Trên DB01, general log ghi lại các câu SELECT có SQL_NO_CACHE: dấu vết riêng của công cụ dump,
  > mỗi bảng một câu. Bắt được hành vi dump từ log database, không phải đoán từ log web."
- `01:00-01:15` sang Discord, rê chuột tin `mariadb-dump … -p***`.
  > "Cảnh báo chạy lệnh dump về ngay. Mật khẩu trong dòng lệnh được che trước khi gửi ra kênh chat."

`Mong đợi:` `dump.sql 0 byte` → FW chặn 3306 hoặc sai mật khẩu; dừng, xem `docs/report_KB4-KB7.md` KB5.
Thấy chữ mật khẩu thật trong Discord → prep bước 4 chưa nạp artifact Discord; **xoá tin đó trong Discord và
quay lại take**.

---

### G31 · KS5: cách ly WEB01 · 1:10 · `G31-ks5-quarantine.mp4`

**Trước:** bố cục C, Firefox tab 2 (trang client web01). Terminal 2: `clear`, gõ sẵn `./infra/quay_b.sh web 25`.
**Đúng:** terminal chuyển từ `200` sang `000`.

- `00:00-00:10` bấm cửa sổ terminal, `Enter` (vòng lặp chạy ~1 phút).
  > "Từ ngoài Internet trang web vẫn mở được."
- `00:10-00:25` ở trang web01: bấm **hộp cứu thương** (nút thứ tư trên thanh công cụ, sau `Interrogate`, `VFS`,
  `Collected`; rê chuột thấy chú thích `Quarantine Host`) → hộp thoại `Quarantine host` → bấm **`Yes do it!`**.
  Không bấm nút thẻ bên cạnh.
  > "Người trực cách ly WEB01 bằng một nút, như với máy Windows."
- `00:25-00:45` chờ terminal chuyển `000`, rê chuột dòng chuyển.
  > "Trên Linux cách ly là bảng luật nftables do agent cài: web không còn ra vào được."
- `00:45-01:10` bấm `Collected` → bấm dòng `Linux.Remediation.Quarantine` ở đầu bảng → tab `Results` → rê
  chuột cột `Result` → `Filter` → gõ `10.10.99.10` → `Enter` (còn 2 hàng: một `inbound_chain`, một
  `outbound_chain`) → rê chuột dòng `outbound_chain … dport { 8000 }`; rồi bấm tab 1 → `Show All`, rê
  chuột chấm xanh web01.
  > "Chỉ chừa đường về server Velociraptor cổng 8000, nên WEB01 vẫn online để điều tra tiếp."

`Mong đợi:` `000` sau 5-20 s (đo 28/11: 4 s); flow `FINISHED` sau ~10 s, `Results` 14 hàng, dòng cuối `forbidden connection test successful`.
- Nút hộp cứu thương trên máy Linux **chưa đối chiếu ảnh** (trang client Linux dùng cùng thanh công cụ như
  Windows). Không thấy nút, hoặc bấm mà không có flow `Linux.Remediation.Quarantine` → dùng đường dự phòng:
  `Collected` → dấu `+` (`New Collection`) → gõ `Linux.Remediation.Quarantine` → `Launch` (thiếu chip `Quarantine`
  thì `down` vẫn gỡ được, xem mục 5).
- Flow còn `RUNNING` lâu (đã có lượt báo xong sau 17 phút ở prep) → bỏ đoạn `Results`, lấy bằng chứng ở terminal
  `000` và ở G32. Cách ly vẫn có hiệu lực khi flow chưa báo xong.
- Terminal vẫn `200` sau 30 s → cách ly chưa áp; xem tab `Log` của flow (không phải flow Discord).

---

### G32 · KS5: dòng thời gian hai máy · 1:00 · `G32-ks5-timeline.mp4`

**Trước:** `./infra/quay_b.sh G32`. `Mong đợi:` `[ok] Đã chép ks5_1_dong_thoi_gian.vql …`.
**Ở:** A.
**Đúng:** bảng có hàng DB01 `DumpTool`.

- `00:00-00:12` tạo notebook mới rồi thêm ô:
  1. biểu tượng cuốn sổ → bấm `+` đầu tiên bên trái hàng nút phía trên danh sách;
  2. ô `Name`: `Ctrl+A`, gõ `KS5 dong thoi gian`;
  3. bấm `Launch` ở đáy hộp thoại → bấm dòng `KS5 dong thoi gian` trong danh sách;
  4. **Thêm ô VQL** với Y = ô `Welcome…`: bấm vào ô `Welcome…` → `+▾` → `VQL` → bút chì của ô mới → bấm
     vào khung → `Ctrl+V` → `Ctrl+Enter`.
  > "Ghép ba nguồn log của hai máy vào một trục thời gian, chỉ từ dữ liệu đã nằm trên server."
- `00:12-00:40` rê chuột từ trên xuống, dừng 3 s ở `Upload`, `sh -c -- id`, `config.inc.php`, `AuthFail`,
  `DumpTool`, `Cach ly`.
  > "Tải web shell, chạy lệnh, đọc cấu hình, thử sai mật khẩu, dump bốn bảng trên DB01, rồi cách ly.
  > Dòng AuthFail trên DB01 ghi địa chỉ nguồn 10.10.30.10, chính là WEB01: chuỗi tấn công đi từ DMZ
  > sang vùng SERVER."
- `00:40-01:00` rê chuột chữ `Host` ở dòng tiêu đề → `Filter` → gõ `DB01` → `Enter`.
  > "Lọc riêng DB01: biết chính xác bảng nào đã bị lấy ra."

`Mong đợi:` ~18 hàng, không có chuỗi mật khẩu ngoài `***`. Bảng trống → ô không tìm thấy cảnh báo Upload trong 24 giờ (G29 chưa chạy hoặc Discord lỗi).
Thiếu hàng MariaDB → tin DB01 chưa về hết, chờ 1 phút rồi bấm lại `Ctrl+Enter` trong khung soạn của ô.
Cột `Gio` kết thúc bằng `Z` là giờ UTC (Việt Nam = UTC + 7): đọc "giờ UTC".

---

### G33 · KS5: hunt web shell trên mọi máy Linux · 1:10 · `G33-ks5-hunt.mp4`

**Trước:** `./infra/quay_b.sh G33`. `Mong đợi:` `[ok] Đã chép ks5_yara.txt …`.
**Ở:** A, Hunt Manager. WEB01 **vẫn đang cách ly**.
**Đúng:** lọc `uploads` còn 1 hàng `…/uploads/avatar.php`.

- `00:00-00:30` bấm dấu `+` (`New Hunt`) ở đầu hàng nút phía trên bảng hunt:
  1. `Configure Hunt`: ô `Description` gõ `KS5 - web shell PHP`; `Include Condition` → `Operating System`; ô
     `Operating System Included` → `Linux`; tick `Start Hunt Immediately`;
  2. bấm tên bước `Select Artifacts`: ô `Search for artifacts...` → `Ctrl+A` → gõ `Generic.Detection.Yara.Glob`
     → bấm đúng dòng đó;
  3. bấm tên bước `Configure Parameters` → bấm dòng `Generic.Detection.Yara.Glob`: ô `PathGlob` → `Ctrl+A` → gõ
     `/{var/www,tmp,dev/shm}/**`; ô `YaraRule` → `Ctrl+A` → `Ctrl+V`; bấm **công tắc `UploadHits`** (xanh = bật);
  4. bấm `Review`, rê chuột đối chiếu `"PathGlob"`, `"YaraRule"`, `"UploadHits": "Y"` trong JSON;
  5. bấm `Launch`.
  > "Web shell này có nằm ở máy nào khác không? Quét mọi máy Linux bằng luật chung cho web shell PHP,
  > không dùng tên file đã biết."
- `00:30-00:45` (cắt chờ) bấm dòng hunt mới ở đầu bảng → tab `Clients`, rê chuột cột `TotalRows`.
  > "WEB01 vẫn trả lời dù đang bị cách ly. DB01 đã quét, không có."
- `00:45-01:10` bấm tab `Notebook` → ô `Generic.Detection.Yara.Glob` → rê chuột chữ `OSPath` ở dòng tiêu đề →
  `Filter` → gõ `uploads` → `Enter`.
  > "Luật chung bắt bảy file: sáu file mã nguồn của DVWA vốn có hàm chạy lệnh, và một file trong thư
  > mục upload của người dùng. File đó là web shell, đã được tải về server làm bằng chứng."

`Mong đợi:` notebook mặc định của hunt chỉ đọc kết quả YARA, không có `CmdLine` nên không lộ mật khẩu.
Số hàng web01 khác 7 → đọc số đang hiện; `uploads` lọc ra 0 hàng → G29 chưa upload hoặc đã `cleanup`.
Công tắc `UploadHits` chưa bật → `Review` không có dòng `UploadHits`; bấm lại `Configure Parameters`.

---

### G34 · Gỡ cách ly · 0:25 · `G34-ks5-unquarantine.mp4`

**Trước:** bố cục C, tab 2 (trang client web01). Terminal 2: `clear`, gõ sẵn `./infra/quay_b.sh web 12`.
**Đúng:** terminal chuyển từ `000` về `200`.

- `00:00-00:08` bấm cửa sổ terminal, `Enter`; ở trang web01 bấm **nút virus gạch chéo** (nút thứ tư trên thanh
  công cụ, `Unquarantine Host`). Hộp xác nhận (nếu có) thì bấm đồng ý. **Không bấm × trên chip `Quarantine`.**
  > "Điều tra xong, xoá web shell, gỡ cách ly."
- `00:08-00:25` chờ terminal ra `200`.
  > "Web phục vụ trở lại."

`Mong đợi:` còn `000` sau 30 s → `Collected` → `+` (`New Collection`) → `Linux.Remediation.Quarantine` →
`Configure Parameters` bật công tắc `RemovePolicy` → `Launch` (hoặc để `down` gỡ).

---

## 5. Xong buổi

**[WSL - terminal 2]**
```bash
./infra/quay_b.sh down
```
`Mong đợi:` (nếu còn) `WEB01 còn nhãn Quarantine: gỡ cách ly qua API`; `cleaned: SACH`; `Đã dọn sạch KS2`;
`Dọn xong`; dòng cuối `Total running VMs: 0`.

**Dựng:**
- Cắt đoạn chờ ở G25, G31 (giữ lúc `200` chuyển `000`), G33. G29, G30 chỉ tua nhanh kèm chữ "×2".
- Ghép G21-G34 sau G20 của buổi A.

**Xem lại trước khi xuất:**
- G30, G32: không có chuỗi mật khẩu nào sau `-p` ngoài `***`, terminal chỉ có `***REDACTED***`.
- G26: cột `Ket_noi_toi_VR_SRV` ≥ 1 ở cả hai hàng.
- Không khung nào có cửa sổ Kali, `secrets.env`, hay chip nhãn bị bấm nhầm.
