Báo cáo sơ bộ – Đề tài A23: Velociraptor
Oct 15, 2026
 · 
@Someone


1. Thông tin chung


Velocicraptor là công cụ dùng để điều tra số và ứng cứu sự cố trên máy tính. Nó cũng dùng để chủ động săn tìm mối đe dọa

Mỗi mãy cần giám sát cài một agent. agent tự chủ động kết nối về server để báo thông tin trên máy

VQL: Là ngôn ngữ truy vấn giống SQL, dùng để truy vấn tới hệ điều hành để độc file, registry, event log, tiến trình bộ  nhớ.

Artifact: là các gói VQL viết sẵn dưới dạng YAML cho từng tác vụ, ví dụ thu thập lịch sử trình duyệt, quét YARA, cách ly máy

Những việc velocicraptor làm:

Thu thập chứng cứ từ xa

Hunt trên toàn bộ các máy cùng lúc

Giám sát liên tục

Phản ứng: dừng tiến trình, cách li máy



Nhóm sẽ dựng một mạng doanh nghiệp nhỏ trên KVM, triển khai Velociraptor làm lõi điều tra và phản ứng (EDR/DFIR), kết hợp Sysmon, Sigma/Hayabusa, YARA và cảnh báo Discord. Sau đó nhóm kiểm chứng hệ thống bằng một kịch bản sự cố mô phỏng theo MITRE ATT&CK.

Mục tiêu, theo 5 yêu cầu của đề bài:

Thiết kế và dựng mô hình mạng mô phỏng doanh nghiệp nhỏ, có Active Directory và phân vùng mạng.

Tìm hiểu tính năng và triển khai Velociraptor theo mô hình client–server on-premise.

Trình bày nguyên lý hoạt động: kiến trúc, cơ chế giao tiếp, VQL, artifact.

Thử nghiệm tính năng qua một kịch bản ứng cứu sự cố hoàn chỉnh.

Tích hợp Velociraptor với một số công cụ trong hệ sinh thái và so sánh với Wazuh, Apex One.

2. Đặt vấn đề và định vị giải pháp
Velociraptor chuyên về DFIR, threat hunting và giám sát endpoint. Vì vậy, đề tài trình bày Velociraptor như lớp phát hiện, điều tra và phản ứng trong chiến lược Endpoint Protection nhiều lớp.

1. Nguồn dữ liệu: Sysmon
Sysmon là công cụ miễn phí của Microsoft. Nó ghi log rất chi tiết những gì xảy ra trên máy Windows: tiến trình nào chạy, ai sửa registry, kết nối mạng nào được mở… Log mặc định của window khá sơ sài, không chi tiết. Sysmon sẽ giúp cung cấp chi tỉết hơn

2. Phát hiện: Sigma / Hayabusa

Sigma: ngôn ngữ chung để viết luật phát hiện
Sigma là một định dạng chuẩn, viết bằng YAML, để mô tả “hành vi đáng ngờ trông như thế nào trong log”. Nó giống một công thức nấu ăn viết một lần, dùng được cho nhiều bếp.

Vì sao cần: mỗi hệ thống SIEM có ngôn ngữ truy vấn riêng (Splunk, Elastic, Wazuh…). Nếu không có Sigma, một luật phải viết lại cho từng hệ thống. Với Sigma, bạn viết một lần rồi chuyển đổi sang hệ thống nào cũng được.

Kho luật: dự án SigmaHQ trên GitHub có hàng nghìn luật miễn phí do cộng đồng viết. Đa số luật gắn nhãn kỹ thuật MITRE ATT&CK tương ứng.

Hayabusa: công cụ quét event log Windows bằng luật Sigma
Chức năng: đọc event log của Windows rồi áp hàng nghìn luật Sigma lên đó. Kết quả là dòng thời gian các sự kiện đáng ngờ, xếp theo mức nghiêm trọng.

Dùng khi nào: chủ yếu trong điều tra, khi cần quét nhanh log của một máy để biết “đã có chuyện gì xảy ra”. Nó chạy được cả trên máy đang sống lẫn trên log đã thu về.

Điểm khác Sigma: Sigma chỉ là văn bản mô tả luật, tự nó không chạy được. Hayabusa là chương trình thực thi những luật đó trên log Windows. Hayabusa còn kèm bộ luật riêng và đã chọn lọc sẵn luật Sigma phù hợp.

3. Phát hiện trong file: YARA
YARA là luật nhận diện mã độc theo nội dung file (chuỗi, byte đặc trưng). Velociraptor dùng nó để quét file trên các máy khi điều tra, qua hàm yara().



Sigma

YARA

Hayabusa

Là gì

Luật

Luật

Công cụ 

Nhìn vào đâu

Log: những gì đã xảy ra

File, bộ nhớ: một thứ là cái gì

Event log Windows

Trả lời câu hỏi

“Có hành vi đáng ngờ nào không?”

“File này có phải mã độc đã biết không?”

“Trong log máy này có gì đáng ngờ, theo thứ tự thời gian?”

Ví dụ

“Có tiến trình ghi vào khóa Run”

“File chứa chuỗi byte đặc trưng của mã độc X”

Quét log WIN-01 bằng hàng nghìn luật Sigma, xuất ra timeline

4. Cảnh báo: Discord
Khi có phát hiện, server Velociraptor tự gửi tin nhắn tới kênh Discord qua webhook, để người điều tra biết ngay mà không phải ngồi canh giao diện.

3. Mô hình mạng doanh nghiệp nhỏ
Mạng chia 4 vùng qua một router/firewall Linux (nftables + dnsmasq): USER, SERVER, DMZ và SOC. Có Active Directory tinh gọn velolab.local. Mặc định các vùng bị chặn lẫn nhau, chỉ mở những luồng cần thiết.



Các luồng mạng chính:

Mọi endpoint chỉ được chủ động kết nối ra VR-SRV qua TCP 8000. Không vùng nào được đi ngược vào SOC.

USER tới DC01 qua các cổng dịch vụ AD (DNS, Kerberos, LDAP, SMB) giống doanh nghiệp thật.

DMZ không được đi vào USER và SERVER. Internet chỉ tới được WEB01 qua port forward 80/443.

Giao diện quản trị Velociraptor (cổng 8889) chỉ mở trong vùng SOC, theo khuyến nghị bảo mật của Velociraptor.

5. Nguyên lý hoạt động
Velociraptor dùng một file thực thi duy nhất cho cả server lẫn client. Client cài trên endpoint và luôn chủ động kết nối ra server qua HTTPS. Client nhận việc dưới dạng truy vấn VQL, chạy ngay trên máy, rồi gửi kết quả về server lưu trữ. Kết quả gồm các hàng dữ liệu và file thu được.

5.1. Các thành phần
Thành phần

Chạy ở đâu

Nhiệm vụ

Giao tiếp với

Cổng / giao thức

Client (agent)

Mọi endpoint; service quyền SYSTEM hoặc root

Chạy VQL, giám sát sự kiện, gửi file

Frontend

Kết nối ra TCP 8000, HTTPS

Frontend

VR-SRV

Nhận kết nối của client, giao việc, nhận kết quả

Client, datastore

TCP 8000

GUI

VR-SRV

Giao diện web cho người điều tra

Trình duyệt, datastore

TCP 8889, HTTPS

API

VR-SRV

Cho script hoặc công cụ khác điều khiển server

Script Python, SOAR

gRPC; mặc định chỉ nghe trên 127.0.0.1

Datastore

Thư mục trên ổ đĩa VR-SRV

Lưu thông tin client, kết quả, file thu về, hunt, notebook

Frontend, GUI

Không cần database

CA nội bộ

Trong file cấu hình server

Ký chứng chỉ server, làm gốc tin cậy cho client

—

—











5.2. Các dạng dữ liệu cần nắm
Dữ liệu

Định dạng

Ai tạo, ai dùng

Ví dụ

Cấu hình

YAML (server.config.yaml, client.config.yaml)

Admin tạo; server và client đọc khi khởi động

server_urls: [https://10.10.99.10:8000/]

Artifact

YAML chứa truy vấn VQL

Người điều tra viết; server biên dịch thành VQL thô

Windows.System.Pslist

Message trên đường truyền

Protobuf MessageList, mã hóa AES-128-CBC, bọc trong TLS

Client và Frontend trao đổi

Bắt bằng Wireshark chỉ thấy dữ liệu mã hóa

Kết quả truy vấn

Các hàng dữ liệu; xem và xuất được dạng JSON, CSV

Client sinh ra; server lưu; GUI và notebook hiển thị

{"Pid": 4120, "Name": "powershell.exe"}

File thu thập

File gốc, kèm metadata và hash

Client upload lên server

Microsoft-Windows-Sysmon%4Operational.evtx


5.4. Luồng 2: thu thập một artifact trên một máy
Người điều tra chọn artifact cho WIN-01 trên GUI và nhập tham số.

Server kiểm tra quyền (RBAC) và biên dịch artifact YAML thành VQL thô. Server tạo một flow (ID dạng F. + chuỗi ký tự) và ghi audit log.

Server báo cho client. Client đang giữ kết nối nên nhận việc gần như tức thì; cơ chế dự phòng là poll mỗi 600 giây.

Client chạy VQL ngay trên WIN-01. Mỗi đối tượng tìm được thành một hàng dữ liệu.

Client gửi các hàng về theo lô, đóng trong MessageList đã mã hóa và ký.

Server giải mã, kiểm tra chữ ký, rồi ghi vào datastore. GUI hiển thị bảng kết quả; notebook dùng VQL để lọc và thống kê tiếp.

Ví dụ một custom artifact tìm tiến trình PowerShell, nhóm sẽ viết và chạy thử:

name: Custom.Velolab.FindPowerShell
type: CLIENT
parameters:
  - name: ProcessRegex
    default: powershell
sources:
  - query: |
      SELECT Pid, Ppid, Name, CommandLine, Username
      FROM pslist()
      WHERE Name =~ ProcessRegex
Kết quả trả về có dạng một hàng cho mỗi tiến trình. Dưới đây là một hàng khi xuất ra JSON:

{"Pid": 4120, "Ppid": 3388, "Name": "powershell.exe",
 "CommandLine": "powershell.exe -NoProfile -EncodedCommand ...",
 "Username": "VELOLAB\\nhanvien01"}
5.5. Luồng 3: hunt trên nhiều máy
Hunt là chạy cùng một artifact trên nhiều máy. Hunt Manager tạo một flow cho từng client thỏa điều kiện.

Máy đang offline sẽ nhận việc khi online trở lại, miễn là hunt chưa hết hạn.

Kết quả của mọi máy được gom chung vào một bảng, có thêm cột cho biết hàng thuộc máy nào.

5.6. Luồng 4: giám sát liên tục (Client Monitoring)
Server gửi xuống client một event table. Đây là danh sách các artifact loại CLIENT_EVENT chạy mãi không dừng, ví dụ đọc log Sysmon liên tục bằng plugin watch_evtx().

Client lưu event table trong writeback file. Nhờ vậy việc giám sát vẫn chạy ngay khi máy khởi động, kể cả lúc mất mạng.

Mỗi sự kiện khớp điều kiện thành một hàng. Client đệm các hàng trên máy rồi gửi theo lô; theo tài liệu, mỗi lô khoảng 120 giây. Vì vậy cảnh báo có thể trễ tới khoảng 2 phút. 

6. Công cụ kết hợp


Mức

Công cụ

Chạy ở đâu

Trao đổi gì với Velociraptor

Định dạng và cơ chế

Lõi

Sysmon

WIN-01, DC01 (driver + service)

Ghi sự kiện hệ thống vào kênh Microsoft-Windows-Sysmon/Operational; Velociraptor đọc kênh này

EVTX. Velociraptor dùng watch_evtx() để đọc và tách mỗi sự kiện thành một hàng, gồm phần System và EventData

Lõi

Sigma / Hayabusa

Rule nạp vào server bằng Server.Import.CuratedSigma, gửi xuống client cùng artifact

Rule mô tả sự kiện đáng ngờ

YAML. Plugin sigma() chạy ngay trên endpoint và chỉ gửi về các sự kiện khớp rule

Lõi

YARA

Rule truyền vào artifact dưới dạng tham số

Mẫu nhận diện file hoặc vùng nhớ độc

Văn bản rule YARA. Plugin yara() trả về file, tên rule khớp và vị trí khớp

Lõi

Discord

Internet

Nhận cảnh báo từ server

JSON {"content": "..."} gửi bằng HTTPS POST tới webhook URL, qua hàm http_client() trong một artifact SERVER_EVENT

Lõi

Atomic Red Team

WIN-01, chạy bằng PowerShell module

Không trao đổi trực tiếp; chỉ tạo hành vi để Sysmon ghi lại

Mỗi bài test được định nghĩa bằng YAML theo mã kỹ thuật ATT&CK. Nhóm ghi lại thời điểm chạy để tính MTTD

6.1. Giới thiệu từng công cụ
Mỗi công cụ được giới thiệu theo cùng một khung: nó là gì, hoạt động thế nào, nhận và trả dữ liệu gì, đóng vai trò gì trong đề tài.

MITRE ATT&CK (khung tham chiếu)
ATT&CK là cơ sở tri thức mở của MITRE về cách kẻ tấn công hành động, được tổng hợp từ các vụ tấn công có thật. Đây không phải phần mềm, mà là "từ điển chung" để các công cụ và con người gọi tên cùng một hành vi.

Cấu trúc: chiến thuật (tactic) là mục đích, ví dụ Persistence (duy trì truy cập) hay Credential Access (đánh cắp thông tin đăng nhập). Kỹ thuật (technique) là cách thực hiện, có mã dạng T1547. Kỹ thuật con có mã dạng T1547.001.

Ví dụ: T1547.001 = "Registry Run Keys / Startup Folder", thuộc chiến thuật Persistence.

Vai trò trong đề tài: mỗi use case được gắn mã ATT&CK. Rule Sigma và bài test Atomic Red Team cũng dùng cùng mã này, nhờ vậy nhóm lập được bảng độ phủ: kỹ thuật nào đã mô phỏng, kỹ thuật nào phát hiện được.

Sysmon (System Monitor)
Sysmon là công cụ miễn phí trong bộ Sysinternals của Microsoft. Nó gồm một service và một driver, ghi lại chi tiết hoạt động của hệ thống vào Windows Event Log. Log mặc định của Windows thiếu nhiều thông tin, ví dụ hash của file chạy hay tiến trình cha. Sysmon bổ sung những thông tin đó.

Đầu ra: sự kiện trong kênh Microsoft-Windows-Sysmon/Operational, lưu dạng file EVTX.

Cấu hình: một file XML quy định ghi gì và bỏ qua gì, để log không quá nhiều. Nhóm sẽ dùng một cấu hình mẫu phổ biến của cộng đồng rồi chỉnh lại.

Vai trò trong đề tài: là nguồn dữ liệu chính cho rule Sigma trên WIN-01 và DC01. Velociraptor đọc kênh này bằng watch_evtx().

Event ID

Ghi lại

Dùng cho

1

Tạo tiến trình: đường dẫn, dòng lệnh, hash, tiến trình cha, user

Phát hiện PowerShell đáng ngờ (UC3)

3

Kết nối mạng: tiến trình nào kết nối tới IP, cổng nào

Phát hiện kết nối ra ngoài bất thường

10

Một tiến trình mở bộ nhớ của tiến trình khác

Phát hiện truy cập LSASS (UC4)

11

Tạo file

Phát hiện file lạ xuất hiện trong thư mục tạm

12, 13, 14

Tạo, sửa, đổi tên khóa hoặc giá trị registry

Phát hiện persistence qua khóa Run (UC3)

22

Truy vấn DNS

Biết máy đã tra cứu tên miền nào

Ví dụ một đoạn cấu hình: chỉ ghi các thay đổi registry liên quan tới khóa Run.

<Sysmon schemaversion="4.90">
  <EventFiltering>
    <RuleGroup name="" groupRelation="or">
      <RegistryEvent onmatch="include">
        <TargetObject condition="contains">\CurrentVersion\Run</TargetObject>
      </RegistryEvent>
    </RuleGroup>
  </EventFiltering>
</Sysmon>
Sigma
Sigma là định dạng rule mở, viết bằng YAML, dùng để mô tả một sự kiện đáng ngờ trong log.

Một rule gồm các phần chính:

Phần

Ý nghĩa

Ví dụ

title, id

Tên và mã định danh của rule

Registry Run Key Persistence

logsource

Rule áp cho loại log nào

product: windows, category: registry_set

detection

Điều kiện khớp: các nhóm điều kiện và biểu thức condition kết hợp chúng

TargetObject|contains: '\CurrentVersion\Run\'

level

Mức độ nghiêm trọng

low, medium, high, critical

tags

Liên kết tới MITRE ATT&CK

attack.persistence, attack.t1547.001



Cách Velociraptor chạy Sigma. Các hệ SIEM thường phải dịch rule Sigma sang ngôn ngữ truy vấn riêng của chúng. Velociraptor thì có sẵn bộ đánh giá rule, là plugin sigma(). Plugin cần hai thứ:

Log sources: ánh xạ mỗi loại log của Sigma tới một truy vấn VQL lấy log đó. Ví dụ */windows/sysmon ánh xạ tới truy vấn đọc file EVTX của Sysmon.

Field mapping: cho biết tên trường trong rule nằm ở đâu trong sự kiện. Ví dụ TargetObject nằm ở EventData.TargetObject.

Rule chạy ngay trên endpoint, và chỉ sự kiện khớp rule mới được gửi về server. Nhóm dùng bộ rule đã tuyển chọn sẵn của Velociraptor Sigma Project (sigma.velocidex.com), nạp bằng Server.Import.CuratedSigma.

Hayabusa
Hayabusa là công cụ mã nguồn mở của nhóm Yamato Security, viết bằng Rust. Sigma là một định dạng rule, còn Hayabusa là chương trình áp rule lên log. Nó đọc file log Windows (.evtx), áp hàng nghìn rule (rule Sigma cộng rule riêng của Hayabusa) rất nhanh, rồi xuất ra dòng thời gian các cảnh báo. Công cụ này hay được dùng để phân loại nhanh khi điều tra sự cố.

Đầu vào: file EVTX trên máy đang chạy, hoặc bản sao log thu về từ máy khác.

Đầu ra: bảng dòng thời gian (CSV hoặc JSON), mỗi dòng một cảnh báo, với các cột như thời điểm, tên rule, mức độ, tên máy, kênh log, Event ID và chi tiết.

Hai cách dùng trong Velociraptor:

Chỉ dùng bộ rule. Velociraptor Sigma Project tuyển chọn rule của Hayabusa rồi chạy bằng chính plugin sigma(). Artifact Sigma.Windows.Hayabusa.Rules quét toàn bộ EVTX trên máy. 

Đẩy chương trình Hayabusa xuống endpoint, chạy rồi thu kết quả về. Cách này dùng artifact Windows.EventLogs.Hayabusa trên Artifact Exchange.

Vai trò trong đề tài: cách 1 phục vụ giám sát liên tục. Cách 2 phục vụ điều tra sau sự cố: quét lại toàn bộ log của WIN-01 để tìm dấu vết mà giám sát có thể đã bỏ sót.

YARA
YARA là ngôn ngữ rule để nhận diện mẫu bên trong file hoặc bộ nhớ, do VirusTotal phát triển.  Sigma bắt hành vi trong log, còn YARA bắt đặc điểm nội dung: một chuỗi ký tự, một dãy byte hay một biểu thức chính quy đặc trưng của một họ mã độc.

Một rule gồm ba phần:

meta: thông tin mô tả (tác giả, mục đích).

strings: các mẫu cần tìm, dạng chuỗi, hex hoặc regex.

condition: điều kiện để coi là khớp, ví dụ "có ít nhất 2 trong 3 chuỗi".

Ví dụ rule nhận diện file thử nghiệm EICAR. Đây là một file vô hại mà mọi phần mềm antivirus đều coi như mã độc để phục vụ kiểm tra, nên nhóm dùng nó an toàn trong lab:

rule Velolab_EICAR_Test
{
  meta:
    description = "File thu nghiem EICAR"
  strings:
    $a = "EICAR-STANDARD-ANTIVIRUS-TEST-FILE"
  condition:
    $a
}
Trong Velociraptor: plugin yara() nhận rule dạng text và quét file hoặc bộ nhớ tiến trình. Kết quả mỗi hàng gồm file nào, khớp rule nào, ở vị trí nào. Chạy qua hunt thì quét được mọi máy cùng lúc.

Điểm mạnh và yếu: kẻ tấn công đổi tên file thì YARA vẫn bắt được. Nhưng mã độc mới chưa có mẫu thì YARA bỏ sót; khi đó cần Sigma bắt qua hành vi.

Vai trò trong đề tài: UC5 (tìm web shell trên WEB01 bằng rule web shell của cộng đồng) và UC6 (hunt toàn bộ máy tìm cùng một file).

Discord webhook
Webhook là một URL bí mật gắn với một kênh chat Discord. Bất kỳ chương trình nào gửi HTTPS POST một gói JSON tới URL này thì nội dung sẽ hiện thành tin nhắn trong kênh. Cách này không cần viết bot hay đăng nhập. Slack và Microsoft Teams cũng có cơ chế tương tự.

Dữ liệu gửi đi: JSON, tối thiểu là {"content": "nội dung tin nhắn"}. Có thể thêm embeds để hiển thị dạng thẻ có tiêu đề và màu theo mức độ.

Trong Velociraptor: hàm http_client() gửi request từ server. Artifact SERVER_EVENT theo dõi kết quả giám sát và gọi webhook cho mỗi phát hiện mới. URL webhook nên lưu bằng tính năng quản lý bí mật của Velociraptor, không viết thẳng vào artifact.

Vai trò trong đề tài: biến Velociraptor từ "lưu sự kiện để xem sau" thành cảnh báo theo thời gian thực. 

Atomic Red Team
Atomic Red Team là thư viện mã nguồn mở của Red Canary gồm các bài kiểm thử nhỏ. Mỗi bài tái hiện đúng một kỹ thuật ATT&CK một cách có kiểm soát. Mục đích của thư viện là giúp đội phòng thủ trả lời câu hỏi: "Nếu kỹ thuật này xảy ra, công cụ của mình có thấy không?"

Cấu trúc: các bài test được xếp theo mã ATT&CK (thư mục T1547.001, T1059.001…). Mỗi bài định nghĩa bằng YAML, gồm mô tả, nền tảng hỗ trợ, lệnh thực hiện và lệnh dọn dẹp để đưa máy về trạng thái cũ.

Cách chạy: qua PowerShell module Invoke-AtomicRedTeam trên WIN-01, chọn bài theo mã kỹ thuật, chạy xong thì dọn dẹp.

Dữ liệu: không trao đổi trực tiếp với Velociraptor. Bài test chỉ tạo ra hành vi; Sysmon ghi lại hành vi đó; Velociraptor phát hiện từ log.

Vai trò trong đề tài: là nguồn "tấn công" an toàn và lặp lại được 

7.1. Ví dụ chi tiết: dữ liệu đi qua từng bước trong UC3
Ví dụ này dùng một bài test Atomic Red Team cho kỹ thuật T1547.001. Bài test thêm một giá trị vào khóa Run trong registry, nghĩa là một chương trình sẽ tự chạy mỗi lần người dùng đăng nhập. Đây là cách duy trì truy cập (persistence) rất phổ biến. Dữ liệu đi qua 6 bước, từ lúc Sysmon ghi nhận tới lúc máy bị cách ly. Các giá trị dưới đây là minh họa

Hiểu nhanh qua một câu chuyện. Mỗi máy Windows có một "danh sách việc tự làm khi mở máy", giống tờ giấy dán trên tủ lạnh. Kẻ xấu thích lén ghi thêm một dòng vào danh sách này để chương trình độc tự bật mỗi lần máy khởi động. Hãy hình dung công ty như một tòa nhà:

Trong tòa nhà

Trong hệ thống

Phòng làm việc của nhân viên

Máy WIN-01

Sổ nhật ký ghi mọi việc xảy ra trong phòng

Sysmon

Bảo vệ túc trực ở từng phòng

Velociraptor client

Danh sách hành vi đáng ngờ mà bảo vệ cầm theo

Rule Sigma

Máy soi "dấu vân tay" để nhận ra đồ vật lạ, dù đã bị đổi tên

YARA

Ngôn ngữ phòng điều hành dùng để ra lệnh cho bảo vệ

VQL

Phòng điều hành an ninh

Server Velociraptor (VR-SRV)

Tin nhắn báo động vào điện thoại đội an ninh

Discord

Sổ nhật ký ghi lại: có người vừa thêm một dòng vào "danh sách việc tự làm khi mở máy".

Bảo vệ đối chiếu trang nhật ký với danh sách hành vi đáng ngờ và thấy khớp. Bảo vệ viết một phiếu báo cáo ngắn, chỉ gửi phiếu này chứ không gửi cả cuốn nhật ký.

Phiếu được bỏ vào phong bì niêm phong (mã hóa) và gửi về phòng điều hành, chậm tối đa khoảng 2 phút.

Trợ lý tự động ở phòng điều hành thấy phiếu mới và nhắn tin báo động vào nhóm chat.

Đội an ninh kiểm tra cả tòa nhà. Họ ra lệnh cho bảo vệ mọi phòng cùng xem danh sách tự khởi động của phòng mình (hunt). Họ cũng dùng máy soi vân tay (YARA) quét các ngăn kéo, xem có đồ vật nào giống file lạ không, kể cả khi nó đã bị đổi tên.

Khóa cửa phòng WIN-01, chỉ chừa một đường dây nóng tới phòng điều hành. Dọn sạch xong mới mở khóa.

Mọi mệnh lệnh trong các bước trên đều được viết bằng VQL: "đọc nhật ký", "so với danh sách", "nhắn tin", "kiểm tra mọi phòng", "soi vân tay", "khóa cửa". VQL không phải một bước riêng, mà là ngôn ngữ chạy bên dưới mọi bước. Phần kỹ thuật bên dưới giải thích từng bước với dữ liệu thật.

Bước 1. Sysmon ghi sự kiện (trên WIN-01). Sysmon ghi Event ID 13 (thay đổi giá trị registry) vào kênh Microsoft-Windows-Sysmon/Operational. Velociraptor đọc kênh này bằng watch_evtx() và tách sự kiện thành một hàng:

{"System": {"EventID": {"Value": 13},
            "Computer": "WIN-01.velolab.local",
            "Channel": "Microsoft-Windows-Sysmon/Operational"},
 "EventData": {"UtcTime": "2026-11-12 03:15:42.120",
               "Image": "C:\\Windows\\System32\\WindowsPowerShell\\v1.0\\powershell.exe",
               "TargetObject": "HKU\\S-1-5-21-...\\Software\\Microsoft\\Windows\\CurrentVersion\\Run\\AtomicTest",
               "Details": "C:\\Users\\nhanvien01\\AppData\\Local\\Temp\\test.exe",
               "User": "VELOLAB\\nhanvien01"}}
Bước 2. Sigma đối chiếu rule (vẫn trên WIN-01). Plugin sigma() so hàng trên với các rule. Field mapping cho biết trường TargetObject của rule nằm ở EventData.TargetObject của sự kiện. Một rule đơn giản hóa để minh họa:

title: Registry Run Key Persistence (minh họa)
logsource:
  product: windows
  category: registry_set
detection:
  selection:
    TargetObject|contains: '\CurrentVersion\Run\'
  condition: selection
level: medium
Khi khớp, client tạo một hàng phát hiện gồm tên rule, mức độ và chi tiết sự kiện. Chỉ hàng phát hiện được gửi về server, không phải toàn bộ log. Nhờ vậy băng thông và dung lượng lưu trữ rất nhỏ.

Bước 3. Gửi về server. Hàng phát hiện được đưa vào lô, đóng trong MessageList đã mã hóa và gửi tới VR-SRV:8000 (tối đa khoảng 120 giây sau). Server lưu hàng này vào datastore, trong kết quả monitoring của WIN-01.

Bước 4. Server gửi cảnh báo Discord. Nhóm viết một artifact SERVER_EVENT theo dõi kết quả monitoring của mọi client. Mỗi khi có hàng mới, artifact gửi một tin nhắn qua webhook.

SELECT * FROM foreach(
  row={ SELECT * FROM watch_monitoring(artifact=SigmaArtifactName) },
  query={
    SELECT * FROM http_client(
      url=DiscordWebhookURL,
      method='POST',
      headers=dict(`Content-Type`='application/json'),
      data=serialize(format='json',
        item=dict(content=format(format='[%v] %v trên %v',
                                  args=[Level, Title, ClientId]))))
  })
Discord nhận được một gói JSON như sau và hiển thị thành tin nhắn trong kênh của nhóm:

{"content": "[medium] Registry Run Key Persistence trên C.4f1c2a9b8e7d6c5b (WIN-01)"}
Bước 5. Điều tra bằng hunt. Người điều tra tạo một hunt trên mọi máy Windows để xem còn máy nào có cùng khóa Run đáng ngờ hay không. Ví dụ truy vấn registry bằng accessor registry:

SELECT OSPath, Data.value AS Command
FROM glob(globs='HKEY_USERS\\*\\Software\\Microsoft\\Windows\\CurrentVersion\\Run\\*',
          accessor='registry')
Kết quả của mọi máy gom vào một bảng. Trong hunt notebook, nhóm dùng GROUP BY Command để đếm số máy có cùng lệnh tự chạy. Nhóm cũng thu thêm file và log Sysmon làm bằng chứng.

Quét thêm bằng YARA. Truy vấn registry chỉ trả lời được câu "máy nào có dòng tự khởi động lạ". Kẻ xấu vẫn có thể đặt cùng một file độc dưới tên khác, ở thư mục khác, mà chưa kịp đăng ký tự chạy. YARA giải quyết việc này vì nó nhận diện file theo nội dung, không theo tên. Trong lab, file mà khóa Run trỏ tới là một file mẫu vô hại. Nhóm dùng rule YARA ở mục 6.1 và hunt trên mọi máy (VQL bản nháp):

SELECT * FROM foreach(
  row={ SELECT OSPath FROM glob(globs='C:/Users/*/AppData/**')
        WHERE NOT IsDir },
  query={ SELECT * FROM yara(rules=YaraRule, files=OSPath) })
glob() liệt kê mọi file trong thư mục dữ liệu của người dùng, còn yara() quét từng file với rule. Mỗi hàng kết quả cho biết máy nào, file nào, khớp rule nào, kể cả khi file đã bị đổi tên.

Lưu ý: nếu dùng file EICAR, Windows Defender sẽ tự xóa nó ngay. Trong lab cần loại trừ thư mục thử nghiệm khỏi Defender, hoặc thay EICAR bằng một file chứa chuỗi đánh dấu riêng của nhóm.

Bước 6. Ứng phó. Chạy Windows.Remediation.Quarantine trên WIN-01:

Artifact áp một IPSec policy chặn mọi kết nối, chỉ chừa đường tới VR-SRV.

Máy được gắn label Quarantine. Artifact giám sát Windows.Remediation.QuarantineMonitor áp lại policy định kỳ, nên máy vẫn bị cách ly sau khi khởi động lại.

Sau đó nhóm xóa giá trị registry bằng một artifact phản ứng (cần quyền EXECVE). Kiểm tra: WIN-01 không ping được DC01 nhưng vẫn online trên GUI Velociraptor. Cuối cùng gỡ cách ly.

VQL nằm ở đâu trong 6 bước. Không bước nào được lập trình cứng trong Velociraptor. Mọi việc đều là một truy vấn VQL, đóng gói trong artifact:

Bước

VQL làm gì

Chạy ở đâu

1. Ghi nhận

watch_evtx() đọc liên tục nhật ký Sysmon, mỗi sự kiện thành một hàng

WIN-01

2. Phát hiện

sigma() so từng hàng với rule Sigma, chỉ giữ hàng khớp

WIN-01

3. Gửi về

Kết quả của truy vấn bước 1–2 được client tự gửi về server

WIN-01 → VR-SRV

4. Cảnh báo

watch_monitoring() nhận hàng mới, http_client() gửi tin nhắn Discord

VR-SRV

5. Điều tra

glob() đọc registry và liệt kê file, yara() quét nội dung file, GROUP BY thống kê trong notebook

Mọi máy; VR-SRV

6. Ứng phó

Artifact Windows.Remediation.Quarantine, bên trong là VQL áp IPSec policy

WIN-01

Muốn thêm một khả năng phát hiện hay phản ứng mới, nhóm chỉ cần viết thêm VQL, không phải cài thêm phần mềm hay chờ hãng ra phiên bản mới. Đây là điểm mạnh lớn nhất của Velociraptor so với các công cụ đóng.

