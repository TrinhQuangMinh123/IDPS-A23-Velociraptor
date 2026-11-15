#!/usr/bin/env bash
# Phase 4 (KB2): persistence qua khoá Run trên WIN-01, đủ sáu bước của slide. Kết quả ghi vào
# evidence/KB2/. Chạy sau khi Phase 3 đã trả cấu hình (./t31_kb3.sh restore).
#   ./t41_kb2.sh hayabusa          T4.1: bật Windows.Hayabusa.Monitoring cho Windows-User, tham số KB2
#   ./t41_kb2.sh atomic [exclude]  T4.2: cài Atomic Red Team trên WIN-01 (exclude: chỉ khi Defender chặn)
#   ./t41_kb2.sh list              liệt kê test T1547.001 để đọc số thứ tự "Reg Key Run"
#   ./t41_kb2.sh run <số>          T4.3: chạy test, chờ hàng Hayabusa ở Alert.Discord
#   ./t41_kb2.sh hunt              T4.4: hunt Windows.Sys.StartupItems trên mọi máy Windows, GROUP BY
#   ./t41_kb2.sh yara              T4.5: đặt hai file đánh dấu, hunt Generic.Detection.Yara.Glob
#   ./t41_kb2.sh quarantine        T4.6: cách ly WIN-01, kiểm 445 tới DC01, gỡ cách ly
#   ./t41_kb2.sh cleanup <số>      T4.6: dọn test Atomic, file đánh dấu, thu lại StartupItems
#   ./t41_kb2.sh negative <số>     V4.3: RuleLevel=Critical -> không có tin; đặt lại tham số T4.1
#   ./t41_kb2.sh probe             V4.4: hồi quy T1.7 - một probe EVTX vẫn ra tin Discord 200
# Hunt không lọc bằng include_labels (tasks.md điểm 21): nhắm os='windows', cần WIN-01, WIN-02, DC01 online.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KB2"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
HAYA=Windows.Hayabusa.Monitoring
DISCORD=Custom.Velolab.Alert.Discord
WIN01=$(client_of WIN-01); [ -n "$WIN01" ] || die "Chưa thấy client WIN-01"
YARA_RULE='rule Velolab_KB2_Marker { strings: $a = "VELOLAB-KB2-MARKER" condition: $a }'

srv_now() { vql "SELECT now() AS N FROM scope()" | tr -dc 0-9; }
winps() { "$INFRA_DIR/win_build.sh" ps win01 "$INFRA_DIR/remote/win/$1" "${@:2}"; }
restart_client() { winps vr_restart.ps1; sleep 45; }

# KB2 phải chạy sau T3.8: LatencyLog đã gỡ, Alert.Discord đang bật (Hayabusa gửi tin qua nó)
need_kb3_restored() {
    local m; m=$(vql "SELECT get_server_monitoring().artifacts AS A FROM scope()")
    grep -q '"Custom.Velolab.LatencyLog"' <<<"$m" && die "LatencyLog còn bật: chạy ./t31_kb3.sh restore trước"
    grep -q "\"$DISCORD\"" <<<"$m" || die "$DISCORD chưa bật"
    true
}

# máy Windows thấy trong 5 phút qua; hunt chỉ xong khi mọi máy nhận việc
windows_online() {
    vql "SELECT client_id, os_info.hostname AS Host, now() - last_seen_at / 1000000 < 300 AS Online
         FROM clients() WHERE os_info.system = 'windows'"
}
need_windows_online() {
    local w; w=$(windows_online); echo "$w"
    local h; for h in WIN-01 WIN-02 DC01; do
        grep "\"Host\":\"$h\"" <<<"$w" | grep -q '"Online":true' \
            || die "$h không online trong 5 phút qua (bật máy rồi chạy lại)"
    done
}

# $1 RuleLevel, $2 RuleStatus: thay mục Hayabusa của Windows-User (xoá trước, add thêm chứ không thay)
set_hayabusa() {
    vql "SELECT rm_client_monitoring(artifact='$HAYA', label='Windows-User') FROM scope()" >/dev/null 2>&1 || true
    vql "SELECT add_client_monitoring(artifact='$HAYA', label='Windows-User',
           parameters=dict(RuleLevel='$1', RuleStatus='$2')) FROM scope()" >/dev/null
    local s; s=$(vql "SELECT _value.label AS Label, _value.artifacts.specs AS Specs
                      FROM foreach(row=get_client_monitoring().label_events) WHERE Label = 'Windows-User'")
    echo "$s"
    [ "$(grep -o "\"artifact\":\"$HAYA\"" <<<"$s" | wc -l)" = 1 ] || die "Windows-User không có đúng một mục $HAYA"
    grep -q "\"key\":\"RuleLevel\",\"value\":\"$1\"" <<<"$s" && grep -q "\"key\":\"RuleStatus\",\"value\":\"$2\"" <<<"$s" \
        || die "Tham số RuleLevel/RuleStatus chưa vào event table"
}

# $1 hunt id, $2 số máy cần xong, $3 tối đa giây: chờ total_finished_clients
wait_hunt() {
    local i n=0
    for i in $(seq $(( $3 / 10 ))); do
        n=$(vql "SELECT stats.total_finished_clients AS N FROM hunts(hunt_id='$1')" | tr -dc 0-9)
        [ "${n:-0}" -ge "$2" ] && break
        sleep 10
    done
    echo "${n:-0}"
}
# $1 hunt id: giây từ lúc tạo hunt tới flow cuối cùng xong (active_time của flow, micro giây)
hunt_duration() {
    vql "LET h <= SELECT create_time FROM hunts(hunt_id='$1')
         SELECT count() AS Flows, (max(item=Flow.active_time) - h[0].create_time) / 1000000 AS Seconds
         FROM hunt_flows(hunt_id='$1') GROUP BY 1"
}
hunt_id_of() { sed -n 's/.*"H":"\([^"]*\)".*/\1/p'; }

# $1 artifact, $2 env (dict(...)): thu trên WIN-01, in state rồi các hàng
collect_win01() {
    local f st
    f=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='$1', env=$2).flow_id AS F FROM scope()" | flow_of)
    st=$(wait_flow "$WIN01" "$f" 300)
    echo "# $1, flow $f, $st"
    vql "SELECT * FROM source(client_id='$WIN01', flow_id='$f', artifact='$1')"
}

# Tên luật Sigma bắn khi ghi giá trị vào khoá Run (đo thật 2026-11-15, bài T1547.001-1 làm bắn ba
# luật: "CurrentVersion Autorun Keys Modification 2", "Direct Autorun Keys Modification 2",
# "Potential Persistence Attempt Via Run Keys Using Reg.EXE 2"). Phải lọc theo tên luật: kênh
# Discord còn hàng trăm cảnh báo Defender/PowerShell khác, "có hàng Hayabusa" không chứng minh gì.
RUNKEY='Autorun|Run Keys'

# $1 số test, $2 tên tệp: chạy test Atomic, chờ cảnh báo khoá Run của WIN-01 (tối đa $3 giây), in số hàng
run_atomic() {
    local start n=0 i
    start=$(srv_now)
    # tee ra stderr, không ra stdout: hàm này trả số hàng qua stdout cho $(...) ở ngoài
    winps atomic_kb2.ps1 run "$1" | tee "$OUT/$2-atomic-$STAMP.txt" >&2
    # Hayabusa đọc EVTX mỗi 60 giây, client gom lô 120 + jitter 20 giây
    for i in $(seq $(( $3 / 10 ))); do
        n=$(vql "SELECT _ts FROM source(artifact='$DISCORD', start_time=$start, end_time=now() + 60)
                 WHERE Src = 'Hayabusa' AND ClientId = '$WIN01' AND What =~ '$RUNKEY'" | grep -c . || true)
        [ "$n" -gt 0 ] && { sleep 30; break; }
        sleep 10
    done
    VQL_FORMAT=csv vql "SELECT Src, Level, What, T0, T1, Tc, T2, T3, HttpStatus
        FROM source(artifact='$DISCORD', start_time=$start, end_time=now() + 60)
        WHERE Src = 'Hayabusa' AND ClientId = '$WIN01' AND What =~ '$RUNKEY'" > "$OUT/$2-hayabusa-$STAMP.csv"
    # mọi tên luật khác trong cùng khung giờ, để thấy mức nhiễu của kênh
    VQL_FORMAT=csv vql "SELECT What, Level, count() AS N FROM source(artifact='$DISCORD', start_time=$start, end_time=now() + 60)
        WHERE Src = 'Hayabusa' AND ClientId = '$WIN01' GROUP BY What, Level" > "$OUT/$2-hayabusa-cac-luat-khac-$STAMP.csv"
    echo "start=$start" > "$OUT/$2-window-$STAMP.txt"
    echo "$n"
}

case "${1:-}" in
    hayabusa)
        need_kb3_restored
        say "T4.1: $HAYA cho Windows-User, RuleLevel 'Critical, High, and Medium', RuleStatus 'Stable and Test'"
        set_hayabusa 'Critical, High, and Medium' 'Stable and Test' | tee "$OUT/T4.1-event-table-$STAMP.txt"
        restart_client
        ok "Theo dõi kênh Discord vài phút: luật medium/test có thể bắn cả hoạt động thường của máy"
        ;;
    atomic)
        say "T4.2: cài Atomic Red Team trên WIN-01"
        winps atomic_install.ps1 "${2:-}" | tee "$OUT/T4.2-atomic-install-$STAMP.txt"
        grep -q 'Function.*Invoke-AtomicTest' "$OUT/T4.2-atomic-install-$STAMP.txt" \
            && ok "Có Invoke-AtomicTest" \
            || warn "Chưa có Invoke-AtomicTest: xem phần Defender trong $OUT/T4.2-atomic-install-$STAMP.txt"
        ;;
    list)
        winps atomic_kb2.ps1 list | tee "$OUT/T4.3-atomic-list-$STAMP.txt"
        ;;
    run)
        [ -n "${2:-}" ] || die "Thiếu số thứ tự test (đọc bằng ./t41_kb2.sh list)"
        need_kb3_restored
        say "T4.3: chạy T1547.001 test $2, chờ hàng Hayabusa (tối đa 8 phút)"
        n=$(run_atomic "$2" T4.3 480)
        [ "$n" -gt 0 ] && ok "$n hàng cảnh báo khoá Run -> $OUT/T4.3-hayabusa-$STAMP.csv" \
            || warn "Không có cảnh báo khoá Run sau 8 phút (các luật khác: $OUT/T4.3-hayabusa-cac-luat-khac-$STAMP.csv)"
        cat "$OUT/T4.3-hayabusa-$STAMP.csv"
        ;;
    hunt)
        need_windows_online | tee "$OUT/T4.4-clients-$STAMP.txt"
        say "T4.4: hunt Windows.Sys.StartupItems trên mọi máy Windows"
        h=$(vql "SELECT hunt(description='KB2 - khoa Run', artifacts=['Windows.Sys.StartupItems'],
                   os='windows', expires=now() + 3600).HuntId AS H FROM scope()" | hunt_id_of)
        [ -n "$h" ] || die "Không tạo được hunt"
        n=$(wait_hunt "$h" 3 600); say "Hunt $h: $n/3 máy xong"
        {
            echo "# hunt $h"; hunt_duration "$h"
            echo "# một hàng mẫu (tên cột)"
            vql "SELECT * FROM hunt_results(hunt_id='$h', artifact='Windows.Sys.StartupItems') LIMIT 1"
            # count() đếm HÀNG, không đếm máy: một máy có thể có cùng giá trị ở nhiều đường dẫn
            # (HKEY_USERS\\S-1-5-18 và HKEY_USERS\\.DEFAULT là cùng một key). Lọc trùng theo Fqdn trước.
            echo "# cùng lệnh tự chạy trên bao nhiêu máy"
            vql "LET r = SELECT Fqdn, Name, Details FROM hunt_results(hunt_id='$h',
                     artifact='Windows.Sys.StartupItems') WHERE OSPath =~ 'Run'
                 LET per = SELECT Name, Details, Fqdn FROM r GROUP BY Name, Details, Fqdn
                 SELECT Name, Details, count() AS Machines, enumerate(items=Fqdn) AS Hosts
                 FROM per GROUP BY Name, Details"
            echo "# mọi hàng Atomic: hive nào, máy nào"
            vql "SELECT Fqdn, OSPath, Name, Details, Enabled
                 FROM hunt_results(hunt_id='$h', artifact='Windows.Sys.StartupItems')
                 WHERE Name =~ 'Atomic'"
            echo "# tổng số hàng mỗi máy"
            vql "SELECT Fqdn, count() AS Rows FROM hunt_results(hunt_id='$h',
                     artifact='Windows.Sys.StartupItems') GROUP BY Fqdn"
        } | tee "$OUT/T4.4-hunt-$STAMP.txt"
        grep -i 'atomic' "$OUT/T4.4-hunt-$STAMP.txt" || warn "Không thấy hàng Atomic: xem nhánh hỏng KB2 bước 4"
        ;;
    yara)
        need_windows_online >/dev/null
        say "T4.5: đặt file đánh dấu ở đường dẫn khoá Run trỏ tới và một bản đổi tên trong C:\\Users\\Public"
        winps kb2_marker.ps1 add | tee "$OUT/T4.5-marker-$STAMP.txt"
        target=$(sed -n 's/^target=//p' "$OUT/T4.5-marker-$STAMP.txt")
        [ -n "$target" ] || die "Không đặt được file đánh dấu (chạy ./t41_kb2.sh run <số> trước?)"
        # C:\Path\x.exe -> glob C:/{Path,Users/Public}/*
        dir=$(dirname "$(tr '\\' '/' <<<"$target")"); dir=${dir#C:/}
        glob="C:/{$dir,Users/Public}/*"
        say "Hunt Generic.Detection.Yara.Glob, PathGlob $glob"
        h=$(vql "SELECT hunt(description='KB2 - YARA marker', artifacts=['Generic.Detection.Yara.Glob'],
                   spec=dict(\`Generic.Detection.Yara.Glob\`=dict(PathGlob='$glob', YaraRule='$YARA_RULE')),
                   os='windows', expires=now() + 3600).HuntId AS H FROM scope()" | hunt_id_of)
        [ -n "$h" ] || die "Không tạo được hunt"
        n=$(wait_hunt "$h" 3 600); say "Hunt $h: $n/3 máy xong"
        {
            echo "# hunt $h, PathGlob $glob"; hunt_duration "$h"
            vql "SELECT Fqdn, count() AS Hits, enumerate(items=OSPath) AS Files
                 FROM hunt_results(hunt_id='$h', artifact='Generic.Detection.Yara.Glob') GROUP BY Fqdn"
        } | tee "$OUT/T4.5-yara-$STAMP.txt"
        ;;
    quarantine)
        say "T4.6: 445 tới DC01 trước khi cách ly"
        { echo "# trước"; winps net_test.ps1 "$IP_DC01" 445; } | tee "$OUT/T4.6-quarantine-$STAMP.txt"
        say "Cách ly WIN-01 (Windows.Remediation.Quarantine)"
        collect_win01 Windows.Remediation.Quarantine 'dict()' | tee -a "$OUT/T4.6-quarantine-$STAMP.txt"
        sleep 20
        { echo "# trong cách ly"; winps net_test.ps1 "$IP_DC01" 445
          echo "# WIN-01 vẫn nối VR-SRV (Ago: giây từ lần thấy cuối)"; sleep 60
          vql "SELECT os_info.hostname AS Host, now() - last_seen_at / 1000000 AS Ago FROM clients() WHERE client_id = '$WIN01'"
        } | tee -a "$OUT/T4.6-quarantine-$STAMP.txt"
        say "Gỡ cách ly (RemovePolicy)"
        collect_win01 Windows.Remediation.Quarantine "dict(RemovePolicy='Y')" | tee -a "$OUT/T4.6-quarantine-$STAMP.txt"
        vql "SELECT label(client_id='$WIN01', labels=['Quarantine'], op='remove') AS R FROM scope()" >/dev/null
        sleep 10
        { echo "# sau khi gỡ"; winps net_test.ps1 "$IP_DC01" 445; } | tee -a "$OUT/T4.6-quarantine-$STAMP.txt"
        grep -c 'TcpTestSucceeded : True' "$OUT/T4.6-quarantine-$STAMP.txt" | grep -q '^2$' \
            && grep -q 'TcpTestSucceeded : False' "$OUT/T4.6-quarantine-$STAMP.txt" \
            && ok "True -> False -> True" || warn "Chuỗi kết quả 445 không đúng True/False/True, xem $OUT/T4.6-quarantine-$STAMP.txt"
        ;;
    cleanup)
        [ -n "${2:-}" ] || die "Thiếu số thứ tự test"
        say "T4.6: dọn test Atomic $2 và file đánh dấu, thu lại StartupItems trên WIN-01"
        { winps atomic_kb2.ps1 cleanup "$2"; winps kb2_marker.ps1 remove
          collect_win01 Windows.Sys.StartupItems 'dict()'; } | tee "$OUT/T4.6-cleanup-$STAMP.txt"
        grep '"Name"' "$OUT/T4.6-cleanup-$STAMP.txt" | grep -qi atomic && warn "StartupItems vẫn còn giá trị Atomic" \
            || ok "StartupItems của WIN-01 không còn giá trị Atomic"
        ;;
    probe)
        need_kb3_restored
        say "V4.4: một probe trên WIN-01, chờ tin [info][Probe-EVTX] ở Alert.Discord (tối đa 6 phút)"
        winps probe_kb3.ps1 clean >/dev/null
        start=$(srv_now)
        winps probe_kb3.ps1 Probe 1 0 | tee "$OUT/V4.4-probe-$STAMP.txt"
        n=0
        for i in $(seq 36); do
            # T1 > start: bỏ các sự kiện EVTX cũ được phát lại sau mỗi lần khởi động lại client
            n=$(vql "SELECT _ts FROM source(artifact='$DISCORD', start_time=$start, end_time=now() + 60)
                     WHERE Src =~ 'Probe' AND ClientId = '$WIN01' AND T1 > $start" | grep -c . || true)
            [ "$n" -gt 0 ] && break
            sleep 10
        done
        {
            echo "# start=$start, hàng Probe ở $DISCORD"
            VQL_FORMAT=csv vql "SELECT Src, Level, What, T0, T1, Tc, T2, T3, HttpStatus
                FROM source(artifact='$DISCORD', start_time=$start, end_time=now() + 60)
                WHERE Src =~ 'Probe' AND ClientId = '$WIN01' AND T1 > $start"
        } | tee -a "$OUT/V4.4-probe-$STAMP.txt"
        winps probe_kb3.ps1 clean | tee -a "$OUT/V4.4-probe-$STAMP.txt"
        n200=$(vql "SELECT count() AS N FROM source(artifact='$DISCORD', start_time=$start, end_time=now() + 60)
                    WHERE Src =~ 'Probe' AND ClientId = '$WIN01' AND T1 > $start AND HttpStatus = 200
                    GROUP BY 1" | tr -dc 0-9)
        [ "${n200:-0}" -ge 1 ] && ok "Đường probe vẫn chạy: $n200 tin HttpStatus 200" \
            || warn "Chưa thấy tin probe HttpStatus 200 sau 6 phút, xem $OUT/V4.4-probe-$STAMP.txt"
        ;;
    negative)
        [ -n "${2:-}" ] || die "Thiếu số thứ tự test"
        say "V4.3: RuleLevel=Critical, chạy lại test $2 -> mong đợi không có hàng Hayabusa"
        set_hayabusa 'Critical' 'Stable and Test' | tee "$OUT/V4.3-event-table-$STAMP.txt"
        restart_client
        winps atomic_kb2.ps1 cleanup "$2" >/dev/null
        n=$(run_atomic "$2" V4.3 480)
        [ "$n" = 0 ] && ok "Không có cảnh báo khoá Run sau 8 phút" || warn "$n hàng cảnh báo khoá Run: xem $OUT/V4.3-hayabusa-$STAMP.csv"
        say "Đặt lại tham số T4.1"
        set_hayabusa 'Critical, High, and Medium' 'Stable and Test' | tee -a "$OUT/V4.3-event-table-$STAMP.txt"
        restart_client
        winps atomic_kb2.ps1 cleanup "$2" >/dev/null
        ;;
    *) sed -n '2,14p' "$0"; exit 2 ;;
esac
