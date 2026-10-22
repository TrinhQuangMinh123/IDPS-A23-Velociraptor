# Velociraptor: tính năng và các công cụ ghép thêm (theo slide_final_proposal.pdf)

Ghi chép tra cứu, làm nền cho `design.md`. Mỗi ý có ghi nguồn; chỗ nào em đọc từ mã nguồn
thì ghi đường dẫn file trong repo `Velocidex/velociraptor` nhánh `master`.

- Phiên bản đối chiếu: **v0.77.3** (release mới nhất trên GitHub, phát hành 2026-10-05; trang
  docs đang treo cảnh báo nâng từ 0.77.2 lên 0.77.3 vì nhiều CVE).
- Ngày tra: 2026-10-21.
- Nguồn đã đọc: docs.velociraptor.app (overview, client monitoring, VQL fundamentals, event
  queries, artifacts, config reference), sigma.velocidex.com (danh sách artifact, model
  Linux Base), mã nguồn artifact và Go trong repo, gói `Velociraptor-Hayabusa-Monitoring.zip`
  bản build 2025-05-11.
- Không tìm: so sánh học thuật (paper) về Velociraptor; tìm nhanh không thấy paper peer-review
  nào đo Velociraptor, nên mọi số ở đây là từ tài liệu hoặc mã nguồn của chính dự án.

## 1. Velociraptor là gì

- Nền tảng mã nguồn mở cho endpoint monitoring, digital forensics và cyber response
  (trang overview).
- Một file thực thi duy nhất chạy được cả vai server lẫn client. Client chạy dạng service,
  chủ động kết nối ra server và giữ kết nối để "ready to be tasked".
- Server không dùng database ngoài, mọi kết quả là file trong thư mục datastore.

## 2. Các tính năng lõi

### 2.1. VQL - Velociraptor Query Language

Mọi việc Velociraptor làm (thu thập, giám sát, phản ứng, tự động hoá trên server) đều là
một truy vấn VQL. Thêm khả năng mới thì viết thêm VQL, không cần bản build mới.

Cú pháp cần nắm (trang VQL Fundamentals):

- `SELECT <cột> FROM <plugin>(<tham số>) WHERE <điều kiện>`, không có dấu `;`.
- **Plugin** sinh ra hàng và đứng sau `FROM`: `pslist()`, `glob()`, `parse_evtx()`,
  `yara()`, `sigma()`, `http_client()`.
- **Function** biến đổi giá trị trong cột: `timestamp()`, `format()`, `grok()`,
  `serialize()`, `now()`, `alert()`.
- `LET x = SELECT ...` là truy vấn lưu lười, chỉ chạy khi được gọi; `LET x <= SELECT ...`
  chạy ngay và giữ kết quả trong bộ nhớ.
- `foreach(row=..., query=...)` thay cho JOIN: với mỗi hàng của truy vấn ngoài thì chạy
  truy vấn trong.
- `if(condition=..., then=..., else=...)` chỉ đánh giá nhánh được chọn.
- Truy vấn con viết trong `{ }`; `AND` đánh giá trái sang phải và dừng sớm.
- Tham số kiểu **accessor** cho biết đọc từ đâu: `file`, `ntfs`, `registry`, `data`.

Ví dụ trong tài liệu, `log()` không chạy cho hàng đã trượt điều kiện đầu nhờ đánh giá lười:

**[VR-SRV - GUI notebook]**
```sql
SELECT OS, log(message="I Ran!") AS Log FROM info() WHERE OS = "Unknown" AND Log
```

#### Truy vấn thường và truy vấn sự kiện

- Truy vấn thường trả hết kết quả rồi kết thúc (`pslist()`, `glob()`).
- **Event query** chọn từ một event plugin, không tự kết thúc, cứ mỗi sự kiện thì nhả ra một
  hàng: `clock()`, `watch_evtx()`, `watch_etw()`, `watch_syslog()`, `watch_journald()`,
  `watch_ebpf()`, `audit()`, `watch_monitoring()`.
- Ví dụ nhỏ nhất: `SELECT Unix FROM clock()` nhả một hàng mỗi giây, chạy trong notebook tới
  khi hết thời gian chờ 10 phút hoặc bấm Stop.

### 2.2. Artifact

Artifact là file YAML đóng gói một hoặc nhiều truy vấn VQL có tham số, để người khác chạy
lại bằng GUI mà không cần đọc VQL.

Các trường chính:

- `name`: tên phân cấp bằng dấu chấm, ví dụ `Windows.System.Pslist`.
- `description`: mô tả, GUI tìm theo trường này.
- `type`: sáu giá trị
  - `CLIENT`: chạy một lần trên endpoint (mặc định, dùng nhiều nhất).
  - `CLIENT_EVENT`: event query chạy mãi trên endpoint, đổ vào hàng đợi giám sát của client.
  - `SERVER`: chạy một lần trên server (quản trị, import artifact, tạo bộ cài).
  - `SERVER_EVENT`: event query chạy mãi trên server, thường xử lý sự kiện client gửi về.
  - `NOTEBOOK`: mẫu notebook.
  - `INTERNAL`: hàng đợi nội bộ, ít khi tự viết.
- `parameters`: biến người dùng nhập trên GUI; có `type` như `int`, `bool`, `regex`, `csv`,
  `glob`, `upload`, `choices`.
- `precondition`: truy vấn chạy trước, không ra hàng thì bỏ qua source (ví dụ chỉ chạy trên
  Linux: `SELECT OS From info() where OS = 'linux'`).
- `sources`: mỗi source một bảng kết quả; trong `query` có thể nhiều `LET` nhưng chỉ một
  `SELECT` cuối.
- `required_permissions`: quyền người chạy phải có, ví dụ `EXECVE` khi artifact gọi chương
  trình ngoài, `NETWORK` khi đổi luật mạng.
- `tools`: file nhị phân ngoài mà server tải và phát cho client (ví dụ `sysmon64.exe`).
- `export` / `imports`: chia sẻ `LET` giữa các artifact.

Nguồn artifact:

- Built-in: thư mục `artifacts/definitions/` trong repo, em đếm được 424 file YAML trên
  nhánh `master` lúc tra.
- Kho ngoài nạp bằng `Server.Import.Extras`: Velociraptor Sigma Project, Artifact Exchange,
  Rapid7 Labs, Registry Hunter, SQLite Hunter, Triage Artifacts.
- Custom artifact do nhóm tự viết, đặt tên bắt đầu bằng `Custom.`.

### 2.3. Collection (thu thập trên một máy)

- Người điều tra chọn artifact cho một client trên GUI, nhập tham số; server tạo một
  **flow** (ID dạng `F.xxxx`) và ghi audit log.
- Client đang giữ kết nối nên nhận việc gần như ngay; kết quả gồm bảng hàng và file upload.

### 2.4. Hunt (chạy một artifact trên nhiều máy)

- Một hunt tạo một flow cho từng client khớp điều kiện (theo label, theo hệ điều hành).
- Máy offline sẽ nhận việc khi online lại nếu hunt chưa hết hạn.
- Kết quả mọi máy gom vào một bảng, thêm cột cho biết hàng thuộc máy nào; xử lý tiếp bằng
  notebook của hunt.

### 2.5. Client Monitoring (giám sát liên tục trên endpoint)

- Server đẩy xuống client một **event table**: danh sách artifact `CLIENT_EVENT` chạy song
  song. Có thể gán theo label, ví dụ chỉ máy có label `Linux-Web`.
- Client lưu event table trong writeback file nên giám sát chạy ngay khi khởi động, kể cả lúc
  chưa nối được server.
- Lúc mất mạng, hàng kết quả xếp vào bộ đệm cục bộ `Client.local_buffer` (mặc định trong bảng
  tham chiếu: bộ nhớ 52428800 byte, đĩa 1073741824 byte) và gửi khi nối lại.
- Client **không gửi từng hàng**, mà gom theo lô rồi POST một lần (xem mục 4 về độ trễ).

### 2.6. Server Monitoring và cảnh báo

- Artifact `SERVER_EVENT` chạy liên tục trên server, đọc hàng đợi giám sát của client bằng
  `watch_monitoring(artifact=...)`, rồi làm việc tiếp: gửi webhook, tạo hunt, ghi hàng đợi
  khác.
- Hàm `alert(name=..., ...)` đẩy một cảnh báo có cấu trúc vào hàng đợi `Server.Internal.Alerts`.
  Theo `vql/functions/alerts.go`, tham số `dedup` mặc định **7200 giây**: cùng một cảnh báo
  lặp lại trong 2 giờ chỉ được ghi ở mức INFO chứ không phát lại.
- `Server.Alerts.Notification` (built-in) đọc `Server.Internal.Alerts` và POST tới webhook
  Slack/Teams/Discord.

### 2.7. Notebook

- Ô VQL và ô Markdown, chạy trên server, đọc lại kết quả flow, hunt, monitoring bằng
  `source(...)`; dùng để lọc, `GROUP BY`, vẽ biểu đồ, dựng timeline.
- Mỗi hunt và mỗi flow có notebook riêng; artifact có thể kèm gợi ý notebook
  (`vql_suggestion`), ví dụ `Generic.Client.Stats` kèm sẵn truy vấn vẽ CPU.

### 2.8. Phản ứng (response)

- `Windows.Remediation.Quarantine`: đặt IPsec policy chặn mọi kết nối trừ DNS, DHCP và đường
  về server Velociraptor; tự gỡ nếu sau khi áp không nối được về server; gỡ bằng
  `RemovePolicy`. Cần quyền `EXECVE` và `NETWORK`.
- `Windows.Remediation.QuarantineMonitor`: artifact giám sát áp lại policy cho máy mang label
  cách ly.
- `Linux.Remediation.Quarantine`: tạo bảng nftables `vrr_quarantine_table` với ba chain,
  chỉ chừa DNS và đường về server; cần gói `nftables` có `/usr/sbin/nft`; tham số
  `ForbiddenTestURL` dùng để tự kiểm.
- Ngoài ra: kill process, xoá file, xoá khoá registry viết bằng VQL (`execve()`,
  `rm()`), `Windows.Remediation.ScheduledTasks`, `Windows.Remediation.Sinkhole`.

### 2.9. Offline collector

- Server đóng gói sẵn một file chạy kèm danh sách artifact; chạy trên máy chưa cài client,
  kết quả là file ZIP mã hoá, có thể tự upload rồi import lại vào server
  (`Server.Utils.CreateCollector`, `Server.Utils.ImportCollection`).

### 2.10. API, phân quyền, audit

- API gRPC (Python, Go, shell) để script đọc kết quả và điều khiển thu thập; mặc định chỉ
  nghe trên loopback.
- RBAC theo role, audit log mọi thao tác (`Server.Audit.Logs`), multi-tenant (org).
- Giới hạn tài nguyên khi chạy: `cpu_limit`, `ops_per_second`, timeout; client còn có
  `Client.concurrency` (mặc định 2 truy vấn đồng thời).

### 2.11. Tự đo sức khoẻ

- `Generic.Client.Stats` (`CLIENT_EVENT`): mỗi `Frequency` giây (mặc định 10) ghi CPU và RSS
  của chính tiến trình client; notebook kèm sẵn truy vấn vẽ phần trăm CPU.
- `Server.Monitor.Health`: số liệu sức khoẻ server trên trang Dashboard.

## 3. Các công cụ ghép thêm trong slide

Slide "Tính năng" vẽ Velociraptor ở giữa, ba nguồn vào nối bằng nét liền (Sigma/Hayabusa,
YARA, Sysmon), một đầu ra (Discord) và Atomic Red Team nối nét đứt (chỉ để kiểm chứng).

### 3.1. Sysmon -> `watch_evtx()` / `watch_etw()`

- Sysmon ghi sự kiện vào kênh `Microsoft-Windows-Sysmon/Operational` (file
  `Microsoft-Windows-Sysmon%4Operational.evtx`).
- Hai cách Velociraptor đọc kênh này:
  - `watch_evtx(filename=...)`: đọc file EVTX theo chu kỳ. Theo
    `vql/parsers/event_logs/watcher.go`, chu kỳ lấy từ biến `EVTX_FREQUENCY`, không đặt thì
    **15 giây**.
  - `watch_etw(guid='{5770385f-c22a-43e0-bf4c-06f5698ffbd9}')`: nhận sự kiện qua ETW trước khi
    vào file log. `Windows.Sysinternals.SysmonLogForward` dùng cách này và chú thích trong
    artifact ghi rõ là ETW "a little bit faster" so với `watch_evtx()`.
- `Windows.Sysinternals.SysmonInstall` cài Sysmon kèm cấu hình SwiftOnSecurity, tải qua mục
  `tools`.

### 3.2. Sigma và Hayabusa -> `sigma()`

- `sigma(rules=..., log_sources=..., field_mapping=..., rule_filter=..., default_details=...,
  debug=...)` là bộ đánh giá Sigma có sẵn, chạy ngay trên endpoint, chỉ gửi về hàng khớp luật.
- `sigma_log_sources()` ánh xạ `category/product/service` của luật sang một truy vấn VQL lấy
  log, ví dụ `*/windows/sysmon` -> `parse_evtx()` hoặc `watch_evtx()` trên file Sysmon.
- `field_mapping` là dict tên trường -> lambda, ví dụ `TargetObject` ->
  `x=>x.EventData.TargetObject`.
- Bộ luật tuyển chọn ở sigma.velocidex.com, gồm các artifact: `Windows.Hayabusa.Rules`,
  `Windows.Hayabusa.Monitoring`, `Windows.Sigma.Triage`, `Windows.ETW.Monitoring`,
  `Linux.Sigma.Triage`, `Linux.EBPF.Monitoring`, `MacOS.Sigma.Triage`.
- Nạp bằng `Server.Import.CuratedSigma` hoặc gói `Velociraptor.Sigma.Artifacts.zip` qua
  `Server.Import.Extras`.
- `Windows.Sigma.EventLogs` (built-in) là artifact minh hoạ nhỏ, nhận luật dán vào tham số
  `InlineSigmaRules`, hợp để demo một luật tự viết.

Em mở `Windows.Hayabusa.Monitoring.yaml` (bản build 2025-05-11) và đọc được:

- `type: CLIENT_EVENT`, gọi `Windows.Sigma.BaseEvents`; nguồn log trong BaseEvents đều là
  `watch_evtx()`.
- `RuleLevel` mặc định `Critical`, `RuleStatus` mặc định `Stable`.
- `EVTX_FREQUENCY` mặc định **60** giây.
- `RuleExclusions` mặc định tắt các luật chung bắn trên mọi sự kiện, trong đó có
  `Reg Key Value Set` (mọi Sysmon EID 13), `Proc Exec` (mọi EID 1), `File Created` (mọi EID 11).
- Hàng kết quả có các cột `Timestamp, Computer, Channel, EID, Level, Title, RecordID, Details,
  _Event`.
- Trong `sigma_rules.yml` có 4550 luật; luật về khoá Run như `CurrentVersion Autorun Keys
  Modification`, `Direct Autorun Keys Modification` mang `level: medium`, `status: test`.

=> Với tham số mặc định (Critical + Stable), kịch bản khoá Run trong slide sẽ **không** bắn
cảnh báo. Phải đặt `RuleLevel = "Critical, High, and Medium"` và
`RuleStatus = "Stable and Test"` (hoặc tạo một custom artifact với đúng một luật). Điều này
`design.md` đã đưa vào bước chuẩn bị của KB2.

Model `Linux Base` (sigma.velocidex.com) có log source: `*/linux/*`, `*/linux/sshd`,
`*/linux/cron`, `*/linux/auth`, `*/linux/syslog`, `*/linux/sudo` (đọc `auth.log`, `syslog`,
`secure`), `*/linux/auditd`, `network_connection/linux/*`, `process_creation/linux/*`
(đọc `audit.log`). Model này **không** có log web server hay database, nên log Apache và
MariaDB phải tự viết VQL (KB4, KB5 trong `design.md`).

Hayabusa nhị phân (Yamato Security) có hai cách dùng trong Velociraptor:

- Chỉ dùng bộ luật, chạy bằng `sigma()` (các artifact ở trên).
- Đẩy file `hayabusa.exe` xuống endpoint qua `tools` rồi thu CSV về; artifact
  `Windows.EventLogs.Hayabusa` ở Artifact Exchange.
- Blog Velociraptor 2023-11-15 tự báo cáo `sigma()` nhanh hơn Hayabusa khoảng 5 lần và dùng
  200-300 MB RAM so với 1-2 GB. Đây là số **tự công bố** của tác giả Velociraptor, chưa có đo
  độc lập; KB7c trong `design.md` đo lại trên lab.

### 3.3. YARA -> `yara()`

- `yara(rules=..., files=..., accessor=...)` quét file hoặc chuỗi dữ liệu; `proc_yara()` quét
  bộ nhớ tiến trình.
- Artifact có sẵn: `Generic.Detection.Yara.Glob` (đa nền tảng, quét theo glob),
  `Windows.Detection.Yara.Process`, `Linux.Detection.Yara.Process`,
  `Windows.Detection.Yara.NTFS`, `Windows.Detection.YaraX.Glob`.
- Hàng kết quả cho biết file, luật khớp, vị trí và chuỗi khớp; chạy qua hunt để quét mọi máy.

### 3.4. Discord -> `http_client()`

- `http_client(url=..., method='POST', headers=..., data=...)` gửi request từ server.
- Webhook Discord nhận JSON có trường `content`. Thêm `?wait=true` vào URL thì Discord trả
  về object tin nhắn có trường `timestamp`, dùng được để đo thời điểm tin tới Discord.
- `Server.Alerts.Notification` gửi JSON có trường `text` (định dạng Slack). Discord chỉ nhận
  dạng này ở đường dẫn tương thích Slack, tức URL webhook thêm hậu tố `/slack`. Dán URL Discord
  thường vào artifact này thì tin sẽ không tới.
- Nên cất URL webhook bằng server metadata (`server_metadata()`), không viết thẳng vào artifact.

### 3.5. Atomic Red Team

- Thư viện test của Red Canary, mỗi test tái hiện một kỹ thuật ATT&CK, chạy bằng module
  PowerShell `Invoke-AtomicRedTeam`, có lệnh dọn dẹp (`-Cleanup`).
- Không nói chuyện với Velociraptor; chỉ tạo hành vi để Sysmon ghi lại. Nhóm ghi thời điểm
  chạy để làm mốc T0 khi đo độ trễ.

## 4. Độ trễ của event monitoring: các tham số quyết định

Phần này là cơ sở cho kịch bản đo tốc độ mà thầy yêu cầu. Một sự kiện đi từ endpoint tới
Discord phải qua bốn chỗ chờ:

1. **Nguồn log ghi sự kiện**: Sysmon ghi EVTX, Apache ghi `access.log`, sshd ghi `auth.log`.
2. **Plugin đọc theo chu kỳ**:
   - `watch_evtx()`: biến `EVTX_FREQUENCY`, mặc định 15 giây trong mã; artifact Hayabusa
     Monitoring đặt 60 giây.
   - `watch_syslog()` / `watch_journald()`: `Defaults.watch_plugin_frequency` trong
     config, mặc định 3 giây (`config.proto`).
   - `watch_etw()`, `watch_ebpf()`, `audit()` nhận sự kiện đẩy tới, không chờ chu kỳ.
3. **Client gom lô trước khi POST**: theo `services/client_monitoring/client_monitoring.go`,
   mỗi event query được gán `MaxWait = Defaults.event_max_wait` (không đặt thì 120 giây) cộng
   một khoảng ngẫu nhiên trong `[0, Defaults.event_max_wait_jitter)` (không đặt thì 20 giây).
   Bảng tham chiếu cấu hình ghi giá trị mặc định khi sinh config là `event_max_wait: 100`,
   `event_max_wait_jitter: 30`. Chú thích trong mã nói rõ cố ý giữ tối thiểu khoảng 60 giây để
   giảm tải server.
4. **Server xử lý và gửi webhook**: `watch_monitoring()` thấy hàng mới, `http_client()` POST.

Chỗ các nguồn không khớp nhau, em ghi lại để kiểm trên chính server lab:

- Trang Client Monitoring ghi "mặc định 120 giây"; bảng tham chiếu ghi `event_max_wait`
  mặc định 100; mã dùng 120 khi khoá này bằng 0. Cách kiểm: đọc khoá `defaults:` trong
  `server.config.yaml` vừa sinh.
- `Client.max_poll`: `config.proto` ghi default 600, bảng tham chiếu ghi 60. Proposal cũ
  viết 600 giây. Khoá này chỉ ảnh hưởng việc client nhận task khi mất kết nối thường trực,
  không phải độ trễ gửi sự kiện.
- `Frontend.resources.client_event_max_wait` (mặc định 100) có chú thích "smaller means less
  latency"; em chưa tìm thấy chỗ mã dùng khoá này cho event table, nên thí nghiệm chỉnh độ trễ
  trong KB3 dùng `defaults.event_max_wait` là khoá đã thấy trong mã.

## 5. Đính chính so với proposal và slide

- Tên artifact `Sigma.Windows.Hayabusa.Rules` (proposal, lấy từ blog 2023) nay là
  `Windows.Hayabusa.Rules` trên sigma.velocidex.com.
- `Server.Import.CuratedSigma`: sigma.velocidex.com gọi là built-in, nhưng trong
  `artifacts/definitions/` nhánh `master` em không thấy file này; cần kiểm trên GUI bản
  0.77.3 sau khi cài, nếu không có thì nạp qua `Server.Import.Extras`.
- Slide ghi Sysmon -> `watch_evtx()`; đúng với bộ Hayabusa Monitoring, nhưng đường nhanh hơn
  là `watch_etw()` (mục 3.1). KB3 so sánh hai đường.
- Slide ghi Discord nhận "cảnh báo mức medium": chỉ đúng khi đã đổi `RuleLevel` và
  `RuleStatus` như mục 3.2.
- Proposal ghi poll dự phòng 600 giây; nguồn chính thức mâu thuẫn (mục 4).

## 6. Câu hỏi còn mở (kiểm khi dựng lab)

- Hàng kết quả monitoring có cột thời gian server nhận (`_ts`) hay không: chưa tìm thấy tài
  liệu. KB3 không dựa vào cột này mà tự ghi `now()` ở artifact `SERVER_EVENT`.
- `grok()` dùng thư viện `Velocidex/grok`; file `patterns.go` của thư viện có sẵn
  `COMMONAPACHELOG` và `COMBINEDAPACHELOG`, nên tách được log Apache. Chưa chạy thử trên lab.
- Ubuntu bản cài cho WEB01 có ghi `/var/log/auth.log` (rsyslog) hay chỉ có journald: quyết
  định dùng `Linux.Events.SSHBruteforce` hay `Linux.Events.Journal`.

## Nguồn

- Velociraptor overview: https://docs.velociraptor.app/docs/overview/
- Client Monitoring: https://docs.velociraptor.app/docs/clients/monitoring/
- VQL Fundamentals: https://docs.velociraptor.app/docs/vql/fundamentals/
- Event Queries: https://docs.velociraptor.app/docs/vql/events/
- Artifact basic fields: https://docs.velociraptor.app/docs/artifacts/basic_fields/
- Config reference: https://docs.velociraptor.app/docs/deployment/references/
- Sigma in Velociraptor (blog 2023-11-15): https://docs.velociraptor.app/blog/2023/2023-11-15-sigma_in_velociraptor/
- sigma() plugin: https://docs.velociraptor.app/vql_reference/popular/sigma
- Velociraptor Sigma Project: https://sigma.velocidex.com/ và model Linux Base https://sigma.velocidex.com/docs/models/linux_base/
- Mã nguồn: https://github.com/Velocidex/velociraptor (`config/proto/config.proto`,
  `services/client_monitoring/client_monitoring.go`, `vql/parsers/event_logs/watcher.go`,
  `vql/parsers/syslog/watcher.go`, `vql/functions/alerts.go`, `artifacts/definitions/`)
- Discord webhook: https://docs.discord.com/developers/resources/webhook
- Atomic Red Team: https://github.com/redcanaryco/atomic-red-team
