#!/usr/bin/env bash
# Phase 3 (KB3 phần 3a, 3b): đo độ trễ từng chặng T0 -> T3 của Custom.Velolab.Windows.ProbeEvents trên
# WIN-01 dưới bốn cấu hình, rồi dồn 500 sự kiện. Kết quả ghi vào evidence/KB3/.
#   ./t31_kb3.sh check            T3.1: lưu lại artifact 4.2, 4.6, 4.7, kiểm event table, xuất mức nghỉ
#   ./t31_kb3.sh utc              T3.2: một probe, so T1 với System.TimeCreated của cùng sự kiện
#   ./t31_kb3.sh run A|B|C|D      T3.3-T3.6: đặt cấu hình lượt, 10 probe cách 30 giây, chờ đủ 10 hàng
#   ./t31_kb3.sh summary A|B|C|D  tính lại ô tổng hợp của lượt đã chạy
#   ./t31_kb3.sh burst EVTX|ETW   T3.7: 500 sự kiện liền nhau, chỉ ghi T2 (LatencyLog), không gửi Discord
#   ./t31_kb3.sh flush            V3.1: đo lúc bản ghi probe có trong file EVTX (trễ trước watch_evtx)
#   ./t31_kb3.sh restore          T3.8: dọn khoá Run, trả defaults: của server và monitoring như lượt A
#   ./t31_kb3.sh counter          T4.0: counter nftables đếm gói WIN-01 -> VR-SRV:8000 trong hai
#                                 khung 5 phút (defaults: mặc định rồi event_max_wait: 5), ~18 phút
# Mỗi lần đổi event table thì khởi động lại client WIN-01 (client chỉ chắc nhận bảng mới khi nối lại).
# Custom.Velolab.LatencyLog chạy song song với Alert.Discord suốt phần 3a: T2 của nó không phụ thuộc
# thời gian gọi webhook, dùng để kiểm V3.3.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KB3"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
PROBE=Custom.Velolab.Windows.ProbeEvents
DISCORD=Custom.Velolab.Alert.Discord
LATLOG=Custom.Velolab.LatencyLog
CONF=/etc/velociraptor/server.config.yaml
UNIT=velociraptor_server
SYSMON_EVTX='C:/Windows/System32/winevt/Logs/Microsoft-Windows-Sysmon%4Operational.evtx'
WIN01=$(client_of WIN-01); [ -n "$WIN01" ] || die "Chưa thấy client WIN-01"

srv_now() { vql "SELECT now() AS N FROM scope()" | tr -dc 0-9; }
winps() { "$INFRA_DIR/win_build.sh" ps win01 "$INFRA_DIR/remote/win/$1" "${@:2}"; }

# ---- event table ----
# get_client_monitoring(), get_server_monitoring() là function ở 0.77.3
probe_specs() {
    vql "SELECT _value.label AS Label, _value.artifacts.specs AS Specs
         FROM foreach(row=get_client_monitoring().label_events) WHERE Label = 'Windows-User'"
}
# $1 Mode, $2 EVTX_FREQUENCY, $3 NameRegex. add_client_monitoring() thêm mục mới chứ không thay,
# nên xoá mục cũ trước; kiểm Windows-User còn đúng một mục ProbeEvents mang tham số mới.
set_probe() {
    vql "SELECT rm_client_monitoring(artifact='$PROBE', label='Windows-User') FROM scope()" >/dev/null 2>&1 || true
    vql "SELECT add_client_monitoring(artifact='$PROBE', label='Windows-User',
           parameters=dict(Mode='$1', EVTX_FREQUENCY='$2', NameRegex='$3')) FROM scope()" >/dev/null
    local s; s=$(probe_specs); echo "$s"
    [ "$(grep -o "\"artifact\":\"$PROBE\"" <<<"$s" | wc -l)" = 1 ] || die "Windows-User không có đúng một mục $PROBE"
    grep -q Hayabusa <<<"$s" && die "Windows-User đang có Windows.Hayabusa.Monitoring (KB3 phải chạy khi chưa bật)"
    grep -q "\"key\":\"Mode\",\"value\":\"$1\"" <<<"$s" && grep -q "\"key\":\"EVTX_FREQUENCY\",\"value\":\"$2\"" <<<"$s" || die "Tham số Mode=$1 EVTX_FREQUENCY=$2 chưa vào event table"
}
srv_mon() { vql "SELECT get_server_monitoring().artifacts AS Artifacts FROM scope()"; }
srv_add() { srv_mon | grep -q "\"$1\"" || vql "SELECT add_server_monitoring(artifact='$1') FROM scope()" >/dev/null; }
srv_rm()  { if srv_mon | grep -q "\"$1\""; then vql "SELECT rm_server_monitoring(artifact='$1') FROM scope()" >/dev/null; fi; }

# ---- defaults: của server (lượt C, D) ----
server_defaults() { ssh_lab vr-srv "sudo grep -A5 '^defaults:' $CONF"; }
# $1 = orig (không có event_max_wait, như lượt A) | fast (event_max_wait 5, jitter 1). Đổi thì restart
# server và chờ API trả lời lại; bản gốc giữ ở $CONF.kb3-orig.
set_server() {
    local cur=orig
    server_defaults | grep -q 'event_max_wait' && cur=fast
    if [ "$cur" != "$1" ]; then
        ssh_lab vr-srv "sudo bash -s" <<EOF
set -euo pipefail
cp -n $CONF $CONF.kb3-orig
sed -i '/^  event_max_wait\(_jitter\)\?: /d' $CONF
[ "$1" = fast ] && sed -i 's/^defaults:\$/defaults:\n  event_max_wait: 5\n  event_max_wait_jitter: 1/' $CONF
systemctl restart $UNIT
EOF
        local i; for i in $(seq 24); do vql "SELECT 1 AS One FROM scope()" 2>/dev/null | grep -q One && break; sleep 5; done
    fi
    ssh_lab vr-srv "systemctl is-active $UNIT"
    server_defaults
}

restart_client() {
    winps vr_restart.ps1
    # chờ client nối lại, tải event table và watch_evtx/watch_etw bắt đầu theo dõi
    sleep 45
}

# ---- đọc kết quả ----
# $1 artifact server, $2 điều kiện WHERE, $3 từ giây (đồng hồ server): số sự kiện khác nhau, khoá là
# T0 + tên giá trị (What ở Alert.Discord, TargetObject ở LatencyLog), chỉ T0 >= $3. Đếm hàng thì sai vì
# watch_evtx() gửi lặp và vòng probe cũ bị suspend có thể chạy tiếp khi máy resume (lượt B lần đầu);
# đếm riêng T0 cũng sai vì DateTime.UtcNow của Windows nhảy ~15,6 ms (phần 3b: 500 hàng, 421 T0).
count_rows() {
    vql "SELECT T0, TargetObject, What FROM source(artifact='$1', start_time=$3, end_time=now() + 60)
         WHERE $2 AND T0 >= $3 GROUP BY T0, TargetObject, What" | grep -c . || true
}
# như count_rows, chờ tới khi đủ $4 sự kiện hoặc hết $5 giây; in số sự kiện cuối
wait_rows() {
    local n=0 i
    for i in $(seq $(( $5 / 10 ))); do
        n=$(count_rows "$1" "$2" "$3"); [ "$n" -ge "$4" ] && break
        sleep 10
    done
    echo "$n"
}
# chạy VQL trên WIN-01 bằng Generic.Client.VQL, in hàng kết quả
win_vql() {
    local f st
    f=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='Generic.Client.VQL',
               env=dict(Command='''$1''')).flow_id AS F FROM scope()" | flow_of)
    st=$(wait_flow "$WIN01" "$f" 300)
    [ "$st" = FINISHED ] || warn "Flow $f trên WIN-01: $st"
    vql "SELECT * FROM source(client_id='$WIN01', flow_id='$f', artifact='Generic.Client.VQL')"
}
# $1 từ, $2 tới (giây): Generic.Client.Stats của WIN-01, CSV
stats_csv() {
    VQL_FORMAT=csv vql "SELECT Timestamp, CPU, CPUPercent, RSS FROM source(client_id='$WIN01',
        artifact='Generic.Client.Stats', start_time=$1, end_time=$2)"
}

# ---- các bước ----
check() {
    say "Lưu lại 4.2, 4.6, 4.7 (mốc thời gian tới mili giây, tham số NameRegex)"
    "$INFRA_DIR/t15_artifacts.sh" "$PROBE" "$DISCORD" "$LATLOG" >/dev/null
    # server monitoring biên dịch artifact lúc thêm vào bảng: thêm lại để dùng định nghĩa vừa lưu
    srv_rm "$DISCORD"; srv_add "$DISCORD"; srv_rm "$LATLOG"; srv_add "$LATLOG"
    say "Mức nghỉ của WIN-01 trong 30 phút trước khi đo (Generic.Client.Stats)"
    local now; now=$(srv_now)
    stats_csv $((now - 1800)) "$now" > "$OUT/stats-idle-$STAMP.csv"
    ok "$(($(wc -l < "$OUT/stats-idle-$STAMP.csv") - 1)) hàng -> $OUT/stats-idle-$STAMP.csv"
    say "T3.1: event table trước khi đo"
    {
        echo "# Windows-User"; set_probe EVTX 15 VelolabProbe_
        echo "# server"; srv_mon
    } | tee "$OUT/T3.1-event-table-$STAMP.txt"
    grep -q "\"$DISCORD\"" "$OUT/T3.1-event-table-$STAMP.txt" || die "get_server_monitoring() thiếu $DISCORD"
    restart_client
    ok "T3.1 đạt: Windows-User có đúng một mục ProbeEvents, không có Hayabusa; server có $DISCORD"
}

utc() {
    say "T3.2: một probe ở cấu hình hiện tại, so T1 (UtcTime) với System.TimeCreated"
    winps probe_kb3.ps1 clean
    local start; start=$(srv_now)
    winps probe_kb3.ps1 Probe 1 0 | tee "$OUT/T3.2-probe-$STAMP.txt"
    say "Chờ hàng tới server (tối đa 5 phút)"
    [ "$(wait_rows "$LATLOG" "TargetObject =~ 'VelolabProbe_1$'" "$start" 1 300)" -ge 1 ] || die "Chưa có hàng trong $LATLOG"
    {
        echo "# hàng server nhận ($LATLOG)"
        vql "SELECT Mode, TargetObject, T0, T1, Tc, T2 FROM source(artifact='$LATLOG', start_time=$start, end_time=now() + 60)
             WHERE TargetObject =~ 'VelolabProbe_1$'"
        echo "# cùng sự kiện đọc thẳng từ file EVTX trên WIN-01"
        win_vql "SELECT System.TimeCreated.SystemTime AS TimeCreated, EventData.UtcTime AS UtcTime,
                        timestamp(string=EventData.UtcTime).UnixNano / 1000000000 AS T1,
                        EventData.TargetObject AS TargetObject
                 FROM parse_evtx(filename='$SYSMON_EVTX')
                 WHERE System.EventID.Value = 13 AND EventData.TargetObject =~ 'VelolabProbe_1$'
                   AND System.TimeCreated.SystemTime > $start - 5"
    } | tee "$OUT/T3.2-utc-$STAMP.txt"
}

run() {
    local mode freq srv
    case "${1:-}" in
        A) mode=EVTX; freq=15; srv=orig ;;
        B) mode=EVTX; freq=1;  srv=orig ;;
        C) mode=EVTX; freq=1;  srv=fast ;;
        D) mode=ETW;  freq=1;  srv=fast ;;
        *) die "Lượt '${1:-}' không có (A | B | C | D)" ;;
    esac
    say "Lượt $1: Mode=$mode, EVTX_FREQUENCY=$freq, defaults: $srv"
    set_server "$srv" | tee "$OUT/defaults-$1.txt"
    srv_add "$DISCORD"; srv_add "$LATLOG"
    # set_probe sau set_server: server gán event_max_wait cho query lúc biên dịch event table
    set_probe "$mode" "$freq" VelolabProbe_ | tee "$OUT/event-table-$1.txt"
    winps probe_kb3.ps1 clean
    restart_client
    local start end n
    start=$(srv_now)
    say "10 probe cách nhau 30 giây (khoảng 5 phút)"
    winps probe_kb3.ps1 Probe 10 30 | tee "$OUT/probe-$1.txt"
    say "Chờ đủ 10 sự kiện ở $DISCORD (tối đa 6 phút)"
    n=$(wait_rows "$DISCORD" "Src =~ 'Probe'" "$start" 10 360)
    [ "$n" -ge 10 ] && ok "$n sự kiện" || warn "Chỉ có $n/10 sự kiện sau 6 phút"
    end=$(( $(srv_now) + 1 ))
    echo "start=$start end=$end" > "$OUT/window-$1.txt"
    export_csv "$start" "$end" "$1"
    summary "$start" "$end" | tee "$OUT/summary-$1.txt"
}

# $1 từ, $2 tới (giây), $3 tên lượt: hàng thô của lượt ra $OUT/<lượt>.csv
export_csv() {
    # T2L: T2 của cùng hàng do LatencyLog ghi (không chờ webhook), để kiểm V3.3
    # cột của L đặt tên khác tham số của t2l(), không thì O = O luôn đúng (tasks.md điểm 19)
    VQL_FORMAT=csv vql "LET L = SELECT TargetObject AS LO, T0 AS LZ, T2 AS T2L FROM source(artifact='$LATLOG',
                          start_time=$1, end_time=$2) WHERE TargetObject =~ 'VelolabProbe_'
        LET t2l(O, Z) = SELECT T2L FROM L WHERE LO = O AND LZ = Z
        SELECT Src, What, T0, T1, Tc, T2, t2l(O=What, Z=T0)[0].T2L AS T2L, T3, HttpStatus
        FROM source(artifact='$DISCORD', start_time=$1, end_time=$2) WHERE Src =~ 'Probe' AND T0 >= $1 ORDER BY T0" \
        > "$OUT/$3.csv"
    ok "Hàng thô -> $OUT/$3.csv"
}

# watch_evtx() có lúc gửi lại cùng một bản ghi EVTX ở lần đọc sau (lượt A: 15 hàng cho 10 bản ghi),
# nên tổng hợp theo T0 (mỗi sự kiện một T0), lấy lần thấy đầu; Rows - N là số hàng lặp.
# sum() của VQL cộng theo số nguyên (sum của 0.4 ba lần ra 0): trung bình cộng mili giây nguyên.
# Không gói vào hàm LET: sum() trong hàm không gom theo nhóm của truy vấn ngoài, ra số sai.
summary() {
    vql "LET R = SELECT Src, T0, T1, min(item=Tc) AS Tc, min(item=T2) AS T2, min(item=T3) AS T3, count() AS Seen
                 FROM source(artifact='$DISCORD', start_time=$1, end_time=$2) WHERE Src =~ 'Probe' AND T0 >= $1 GROUP BY T0
         SELECT Src, count() AS N, sum(item=Seen) AS Rows,
           min(item=T1 - T0) AS MinLog, max(item=T1 - T0) AS MaxLog,
           min(item=Tc - T1) AS MinRead, max(item=Tc - T1) AS MaxRead, sum(item=int(int=(Tc - T1) * 1000)) / count() / 1000 AS AvgRead,
           min(item=T2 - Tc) AS MinBatch, max(item=T2 - Tc) AS MaxBatch, sum(item=int(int=(T2 - Tc) * 1000)) / count() / 1000 AS AvgBatch,
           sum(item=int(int=(T3 - T2) * 1000)) / count() / 1000 AS AvgWebhook, sum(item=int(int=(T3 - T0) * 1000)) / count() / 1000 AS AvgTotal
         FROM R GROUP BY Src"
}

burst() {
    case "${1:-}" in EVTX|ETW) ;; *) die "Chế độ '${1:-}' không có (EVTX | ETW)" ;; esac
    say "Phần 3b, Mode=$1: cấu hình C, 500 giá trị VelolabBurst_ liền nhau, không gửi Discord"
    set_server fast > "$OUT/burst-defaults-$1.txt"
    srv_rm "$DISCORD"; srv_add "$LATLOG"
    srv_mon | tee "$OUT/burst-server-monitoring-$1.txt" | grep -q "\"$DISCORD\"" && die "$DISCORD vẫn đang bật"
    set_probe "$1" 1 'Velolab(Probe|Burst)_' | tee "$OUT/burst-event-table-$1.txt"
    winps probe_kb3.ps1 clean
    restart_client
    local start end n
    start=$(srv_now)
    winps probe_kb3.ps1 Burst 500 0 | tee "$OUT/burst-probe-$1.txt"
    say "Chờ đủ 500 hàng ở $LATLOG (tối đa 4 phút)"
    n=$(wait_rows "$LATLOG" "TargetObject =~ 'VelolabBurst_'" "$start" 500 240)
    # thêm một chu kỳ Generic.Client.Stats (10 giây) sau hàng cuối để thấy CPU về mức nghỉ
    sleep 60
    end=$(srv_now)
    echo "start=$start end=$end" > "$OUT/burst-window-$1.txt"
    {
        echo "# server nhận: $n hàng"
        vql "SELECT count() AS N, min(item=T2) AS FirstT2, max(item=T2) AS LastT2, max(item=T2) - min(item=T2) AS SpanT2,
                    sum(item=int(int=(Tc - T1) * 1000)) / count() / 1000 AS AvgRead, max(item=Tc - T1) AS MaxRead,
                    sum(item=int(int=(T2 - Tc) * 1000)) / count() / 1000 AS AvgBatch, max(item=T2 - Tc) AS MaxBatch
             FROM source(artifact='$LATLOG', start_time=$start, end_time=$end)
             WHERE TargetObject =~ 'VelolabBurst_' GROUP BY 1"
        echo "# Sysmon EID 13 VelolabBurst_ trong file EVTX của WIN-01, cùng khung giờ"
        win_vql "SELECT count() AS EID13 FROM parse_evtx(filename='$SYSMON_EVTX')
                 WHERE System.EventID.Value = 13 AND EventData.TargetObject =~ 'VelolabBurst_'
                   AND System.TimeCreated.SystemTime > $start AND System.TimeCreated.SystemTime < $end GROUP BY 1"
    } | tee "$OUT/burst-count-$1.txt"
    VQL_FORMAT=csv vql "SELECT Mode, TargetObject, T0, T1, Tc, T2 FROM source(artifact='$LATLOG',
        start_time=$start, end_time=$end) WHERE TargetObject =~ 'VelolabBurst_' ORDER BY T0" > "$OUT/burst-$1.csv"
    stats_csv $((start - 120)) "$end" > "$OUT/burst-stats-$1.csv"
    ok "Hàng thô -> $OUT/burst-$1.csv; Generic.Client.Stats -> $OUT/burst-stats-$1.csv"
}

flush() {
    say "V3.1: bản ghi Sysmon xuất hiện trong file EVTX sau bao lâu (đọc file mỗi giây, ba lần đo)"
    local i f st
    for i in 1 2 3; do
        # vòng đọc trên WIN-01 chạy trước rồi mới ghi probe; LET hit = (không <=) chạy lại mỗi lần dùng
        f=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='Generic.Client.VQL', env=dict(Command='''
              LET hit = SELECT EventData.UtcTime AS U FROM parse_evtx(filename='$SYSMON_EVTX')
                        WHERE System.EventID.Value = 13 AND EventData.TargetObject =~ 'VelolabFlush${i}_1'
              SELECT * FROM foreach(row={ SELECT * FROM clock(period=1) LIMIT 120 },
                                    query={ SELECT now(ns=TRUE) / 1000000000 AS Seen, hit[0].U AS UtcTime FROM scope() })
              WHERE UtcTime LIMIT 1''')).flow_id AS F FROM scope()" | flow_of)
        sleep 10
        winps probe_kb3.ps1 "Flush$i" 1 0 >/dev/null
        st=$(wait_flow "$WIN01" "$f" 200)
        echo "# lần $i, flow $f, $st"
        vql "SELECT Seen, UtcTime, Seen - timestamp(string=UtcTime).UnixNano / 1000000000 AS InFileAfter
             FROM source(client_id='$WIN01', flow_id='$f', artifact='Generic.Client.VQL')"
    done | tee "$OUT/V3.1-evtx-flush-$STAMP.txt"
}

restore() {
    say "T3.8: dọn khoá Run, defaults: như lượt A, monitoring như trước KB3"
    winps probe_kb3.ps1 clean | tee "$OUT/T3.8-clean-$STAMP.txt"
    set_server orig | tee "$OUT/T3.8-defaults-$STAMP.txt"
    srv_add "$DISCORD"; srv_rm "$LATLOG"
    set_probe EVTX 15 VelolabProbe_ >/dev/null
    restart_client
    { echo "# server"; srv_mon; echo "# Windows-User"; probe_specs; } | tee "$OUT/T3.8-monitoring-$STAMP.txt"
    grep -q 'left: 0' "$OUT/T3.8-clean-$STAMP.txt" && ok "Khoá Run không còn Velolab*" || warn "Khoá Run còn Velolab*"
    diff <(grep -v '^active' "$OUT/defaults-A.txt") <(grep -v '^active' "$OUT/T3.8-defaults-$STAMP.txt") \
        && ok "defaults: giống lượt A" || warn "defaults: khác lượt A"
    grep -q "\"$DISCORD\"" "$OUT/T3.8-monitoring-$STAMP.txt" && ! grep -q "\"$LATLOG\"" "$OUT/T3.8-monitoring-$STAMP.txt" \
        && ok "Server có $DISCORD, không còn $LATLOG" || warn "Server monitoring chưa đúng"
}

# ---- T4.0 (T3.10): cái giá của event_max_wait = 5, đếm gói WIN-01 -> VR-SRV:8000 ----
# design.md KB3 ghi số POST tăng thêm là "chưa đo". Đếm bằng counter nftables trên FW01 trong hai
# khung bằng nhau, cùng số sự kiện (10 probe cách 30 giây), chỉ khác defaults: của server.
CNT_TABLE=velolab_kb3
CNT_WIN=300
HAYA=Windows.Hayabusa.Monitoring

# Bảng đếm riêng, hook forward priority -150, policy accept: chỉ đếm, không sửa luật của T0.2.
# Tạo lại từ đầu mỗi lần gọi nên số đếm luôn bắt đầu từ 0; mất khi FW01 khởi động lại.
# "fwd" là từ khoá của nft (câu lệnh fwd to <dev>) nên chain phải mang tên khác: kb3cnt.
# Không dùng "nft -f -" qua SSH: sudo của lệnh trước ăn mất dòng đầu của ruleset trên stdin.
cnt_zero() {
    ssh_lab fw01 "sudo bash -s" <<EOF
nft list table inet $CNT_TABLE >/dev/null 2>&1 && nft delete table inet $CNT_TABLE
nft add table inet $CNT_TABLE
nft add chain inet $CNT_TABLE kb3cnt '{ type filter hook forward priority -150; policy accept; }'
nft add rule inet $CNT_TABLE kb3cnt ip saddr $IP_WIN01 ip daddr $IP_VR_SRV tcp dport 8000 counter comment "win01_to_vrsrv_8000"
nft add rule inet $CNT_TABLE kb3cnt ip saddr $IP_WIN01 ip daddr $IP_VR_SRV tcp dport 8000 ct state new counter comment "win01_ketnoi_moi_8000"
nft add rule inet $CNT_TABLE kb3cnt ip saddr $IP_VR_SRV ip daddr $IP_WIN01 tcp sport 8000 counter comment "vrsrv_8000_to_win01"
nft list table inet $CNT_TABLE
EOF
}
cnt_read() { ssh_lab fw01 "sudo nft list table inet $CNT_TABLE"; }
# Đếm POST thật ở phía server: frontend_received_count tăng 1 cho mỗi lô client gửi lên. Là số của
# cả server (DC01 cũng góp), nên chỉ dùng để so hai khung với nhau, không phải số riêng của WIN-01.
cnt_metrics() { ssh_lab vr-srv "curl -s http://127.0.0.1:8003/metrics | grep -E '^(frontend_received_(count|bytes)|frontend_http_status|client_comms_current_connections)'"; }
cnt_rm()   { ssh_lab fw01 "sudo nft delete table inet $CNT_TABLE 2>/dev/null; sudo nft list tables"; }

# Thêm ProbeEvents vào Windows-User mà giữ nguyên mục Hayabusa của T4.1: set_probe của KB3 cố tình
# die khi thấy Hayabusa nên không dùng lại được ở đây.
# Đo trong đúng điều kiện KB3: Windows-User chỉ có ProbeEvents, không Hayabusa. Hayabusa mức
# medium/test bắn 5-40 hàng mỗi phút nên nếu để bật thì byte đếm được là của nó, không phải của
# 10 probe (lượt đo 17:03 ngày 2026-11-15 đã mắc đúng chỗ này).
cnt_probe_add() {
    vql "SELECT rm_client_monitoring(artifact='$HAYA', label='Windows-User') FROM scope()" >/dev/null 2>&1 || true
    vql "SELECT rm_client_monitoring(artifact='$PROBE', label='Windows-User') FROM scope()" >/dev/null 2>&1 || true
    vql "SELECT add_client_monitoring(artifact='$PROBE', label='Windows-User',
           parameters=dict(Mode='EVTX', EVTX_FREQUENCY='1', NameRegex='VelolabProbe_')) FROM scope()" >/dev/null
    local s; s=$(probe_specs); echo "$s"
    [ "$(grep -o "\"artifact\":\"$PROBE\"" <<<"$s" | wc -l)" = 1 ] || die "Windows-User không có đúng một mục $PROBE"
    grep -q Hayabusa <<<"$s" && die "Hayabusa vẫn còn trong Windows-User, byte đếm được sẽ là của nó"
    true
}
# Dọn: trả ProbeEvents về đúng tham số T3.8 đã để lại (EVTX/15), giữ nguyên Hayabusa của T4.1
# Dọn: ProbeEvents về tham số T3.8 (EVTX/15) và Hayabusa về tham số T4.1
cnt_probe_restore() {
    vql "SELECT rm_client_monitoring(artifact='$PROBE', label='Windows-User') FROM scope()" >/dev/null 2>&1 || true
    vql "SELECT add_client_monitoring(artifact='$PROBE', label='Windows-User',
           parameters=dict(Mode='EVTX', EVTX_FREQUENCY='15', NameRegex='VelolabProbe_')) FROM scope()" >/dev/null
    vql "SELECT rm_client_monitoring(artifact='$HAYA', label='Windows-User') FROM scope()" >/dev/null 2>&1 || true
    vql "SELECT add_client_monitoring(artifact='$HAYA', label='Windows-User',
           parameters=dict(RuleLevel='Critical, High, and Medium', RuleStatus='Stable and Test')) FROM scope()" >/dev/null
    local s; s=$(probe_specs); echo "$s"
    grep -q '"key":"EVTX_FREQUENCY","value":"15"' <<<"$s" || die "ProbeEvents chưa về EVTX_FREQUENCY=15"
    [ "$(grep -o "\"artifact\":\"$HAYA\"" <<<"$s" | wc -l)" = 1 ] || die "Windows-User không có đúng một mục $HAYA (T4.1)"
    grep -q '"key":"RuleLevel","value":"Critical, High, and Medium"' <<<"$s" || die "Hayabusa chưa về RuleLevel của T4.1"
}

# $1 = orig | fast, $2 = nhãn khung
cnt_window() {
    local srv="$1" tag="$2" t0 t1
    say "Khung '$tag': defaults: $srv, $CNT_WIN giây"
    set_server "$srv" >/dev/null
    restart_client
    cnt_zero >/dev/null
    local m0 m1
    m0=$(cnt_metrics)
    t0=$(date +%s)
    winps probe_kb3.ps1 Probe 10 30 >/dev/null
    while [ $(( $(date +%s) - t0 )) -lt "$CNT_WIN" ]; do sleep 10; done
    t1=$(date +%s)
    m1=$(cnt_metrics)
    echo "--- khung '$tag': defaults=$srv, $(( t1 - t0 )) giây, 10 probe cách 30 giây"
    server_defaults
    cnt_read
    echo "# metrics server đầu khung"; echo "$m0"
    echo "# metrics server cuối khung"; echo "$m1"
    # _ts của monitoring() là mili giây; chứng minh khung chỉ chứa 10 probe và không hàng Hayabusa nào
    echo "# hàng client gửi lên trong khung"
    vql "SELECT count() AS ProbeRows FROM monitoring(client_id='$WIN01', artifact='$PROBE')
         WHERE _ts / 1000 >= $t0 AND _ts / 1000 <= $t1 GROUP BY 1"
    vql "SELECT count() AS HayaRows FROM monitoring(client_id='$WIN01', artifact='$HAYA')
         WHERE _ts / 1000 >= $t0 AND _ts / 1000 <= $t1 GROUP BY 1"
}

counter() {
    # không cần Alert.Discord: ProbeEvents là event artifact của client, hàng của nó đi lên server
    # bất kể server monitoring bật gì. Chỉ cần WIN-01 online, không thì cả hai khung đếm ra 0.
    local rep="$OUT/T3.10-post-counter-$STAMP.txt"
    local on; on=$(vql "SELECT now() - last_seen_at/1000000 < 300 AS Online FROM clients() WHERE client_id = '$WIN01'")
    grep -q '"Online":true' <<<"$on" || die "WIN-01 không online trong 5 phút qua, đếm sẽ ra 0: $on"
    {
        echo "# T4.0 (T3.10): cái giá của event_max_wait = 5 - số gói WIN-01 -> VR-SRV:8000 (design.md KB3)"
        echo "# counter nftables trên FW01, bảng riêng 'inet $CNT_TABLE' (hook forward, policy accept, chỉ đếm)"
        echo "# hai khung $CNT_WIN giây, mỗi khung 10 probe cách 30 giây, Mode=EVTX EVTX_FREQUENCY=1"
        echo "# Hayabusa tắt suốt phép đo (điều kiện KB3), đặt lại tham số T4.1 ở bước dọn"
        echo "# client khởi động lại trước mỗi khung rồi mới đặt counter về 0, nên không tính gói lúc nối lại"
        echo
        echo "--- event table lúc đo"
        cnt_probe_add
        echo
        cnt_window orig default
        echo
        cnt_window fast event_max_wait-5
        echo
        echo "--- dọn: gỡ ProbeEvents, defaults: về mặc định, xoá khoá Run, xoá bảng đếm"
        cnt_probe_restore
        set_server orig
        winps probe_kb3.ps1 clean
        cnt_rm
    } 2>&1 | tee "$rep"
    restart_client
    grep -q 'left: 0' "$rep" && ok "Khoá Run không còn Velolab*" || warn "Khoá Run còn Velolab*"
    ssh_lab fw01 "sudo nft list tables" | grep -q "inet $CNT_TABLE" \
        && warn "Bảng đếm còn trên FW01: sudo nft delete table inet $CNT_TABLE" \
        || ok "FW01 không còn bảng đếm"
    say "Hai số packets/bytes của hai khung:"
    grep -E "khung .|counter packets|frontend_received_count" "$rep"
    ok "T4.0 counter -> $rep"
}

case "${1:-}" in
    check)   check ;;
    utc)     utc ;;
    run)     run "${2:-}" ;;
    summary) . "$OUT/window-${2:-}.txt" 2>/dev/null || die "Chưa có $OUT/window-${2:-}.txt"
             export_csv "$start" "$end" "$2"; summary "$start" "$end" | tee "$OUT/summary-$2.txt" ;;
    burst)   burst "${2:-}" ;;
    flush)   flush ;;
    restore) restore ;;
    counter) counter ;;
    *) sed -n '2,15p' "$0"; exit 2 ;;
esac
