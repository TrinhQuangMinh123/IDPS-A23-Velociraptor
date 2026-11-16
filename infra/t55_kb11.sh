#!/usr/bin/env bash
# Phase 5 (KB11): truy cập bộ nhớ LSASS, hai lượt Defender bật / loại trừ thư mục. Kết quả ghi vào
# evidence/KB11/ (T5.8 ghi vào evidence/KB2/ vì nó tiếp số đo của KB2).
#   ./t55_kb11.sh pre              KB11 chuẩn bị: Sysmon EID 10 tới lsass, tham số Hayabusa, tải procdump
#   ./t55_kb11.sh run1             T5.5: Defender bật, chạy T1003.001-1, chờ cảnh báo Hayabusa, Get-MpThreat
#   ./t55_kb11.sh run2             T5.6: loại trừ C:\Velolab\lab, chạy lại, hunt YARA MDMP + upload
#   ./t55_kb11.sh cleanup          T5.7: dọn bài test, xoá file dump, gỡ loại trừ
#   ./t55_kb11.sh count [b.đầu kết]  T5.8: đếm EID 13 trên WIN-01 so với hàng Hayabusa tới server
# Bài dùng: T1003.001-1 "Dump LSASS.exe Memory using ProcDump" với output_file nằm trong
# C:\Velolab\lab (đúng thư mục sẽ loại trừ ở lượt 2 và đúng PathGlob của hunt YARA).
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KB11"; mkdir -p "$OUT"
KB2="$PROJECT_DIR/evidence/KB2"
STAMP=$(date +%Y%m%d-%H%M%S)
DISCORD=Custom.Velolab.Alert.Discord
HAYA=Windows.Hayabusa.Monitoring
LABDIR='C:\Velolab\lab'
DUMP='C:\Velolab\lab\lsass_dump.dmp'
SYSMON_EVTX='C:/Windows/System32/winevt/Logs/Microsoft-Windows-Sysmon%4Operational.evtx'
# Tên luật Sigma phải khớp để kết luận "Hayabusa báo truy cập LSASS": kênh Discord còn hàng trăm
# cảnh báo khác (tasks.md điểm 34), "có hàng Hayabusa" không chứng minh gì.
LSASS_RULE='(?i)lsass|credential|password dumper|hacktool|proc access|memory dump'
YARA_RULE='rule Velolab_Minidump { strings: $magic = "MDMP" condition: $magic at 0 }'
WIN01=$(client_of WIN-01); [ -n "$WIN01" ] || die "Chưa thấy client WIN-01"

srv_now() { vql "SELECT now() AS N FROM scope()" | tr -dc 0-9; }
winps() { "$INFRA_DIR/win_build.sh" ps win01 "$INFRA_DIR/remote/win/$1" "${@:2}"; }
hunt_id_of() { sed -n 's/.*"H":"\([^"]*\)".*/\1/p'; }

need_alert_on() {
    local m; m=$(vql "SELECT get_server_monitoring().artifacts AS A FROM scope()")
    grep -q "\"$DISCORD\"" <<<"$m" || die "$DISCORD chưa bật trên server monitoring"
}
need_hayabusa_on() {
    local s; s=$(vql "SELECT _value.label AS Label, _value.artifacts.specs AS Specs
                      FROM foreach(row=get_client_monitoring().label_events) WHERE Label = 'Windows-User'")
    echo "$s"
    grep -q "\"artifact\":\"$HAYA\"" <<<"$s" || die "Windows-User chưa bật $HAYA (chạy ./t41_kb2.sh hayabusa)"
    grep -q '"key":"RuleLevel","value":"Critical, High, and Medium"' <<<"$s" \
        || warn "RuleLevel không phải 'Critical, High, and Medium': luật LSASS mức high/medium có thể bị lọc mất"
}
# $1 giây bắt đầu: hàng Hayabusa có tên luật khớp LSASS_RULE (CSV)
lsass_rows() {
    VQL_FORMAT=csv vql "SELECT Src, Level, What, T1, T2, T3, HttpStatus
        FROM source(artifact='$DISCORD', start_time=$1, end_time=now() + 60)
        WHERE Src = 'Hayabusa' AND ClientId = '$WIN01' AND What =~ '$LSASS_RULE'"
}
# $1 giây bắt đầu, $2 tối đa giây: chờ hàng Hayabusa về LSASS, in số hàng
wait_lsass() {
    local n=0 i
    for i in $(seq $(( $2 / 10 ))); do
        n=$(vql "SELECT _ts FROM source(artifact='$DISCORD', start_time=$1, end_time=now() + 60)
                 WHERE Src = 'Hayabusa' AND ClientId = '$WIN01' AND What =~ '$LSASS_RULE'" | grep -c . || true)
        [ "$n" -gt 0 ] && { sleep 30; break; }
        sleep 10
    done
    vql "SELECT _ts FROM source(artifact='$DISCORD', start_time=$1, end_time=now() + 60)
         WHERE Src = 'Hayabusa' AND ClientId = '$WIN01' AND What =~ '$LSASS_RULE'" | grep -c . || true
}
windows_online() {
    vql "SELECT client_id, os_info.hostname AS Host, now() - last_seen_at / 1000000 < 300 AS Online
         FROM clients() WHERE os_info.system = 'windows'"
}
need_windows_online() {
    local w h; w=$(windows_online); echo "$w"
    for h in WIN-01 WIN-02 DC01; do
        grep "\"Host\":\"$h\"" <<<"$w" | grep -q '"Online":true' || die "$h không online trong 5 phút qua"
    done
}
wait_hunt() {
    local i n=0
    for i in $(seq $(( $3 / 10 ))); do
        n=$(vql "SELECT stats.total_finished_clients AS N FROM hunts(hunt_id='$1')" | tr -dc 0-9)
        [ "${n:-0}" -ge "$2" ] && break
        sleep 10
    done
    echo "${n:-0}"
}
hunt_duration() {
    vql "LET h <= SELECT create_time FROM hunts(hunt_id='$1')
         SELECT count() AS Flows, (max(item=Flow.active_time) - h[0].create_time) / 1000000 AS Seconds
         FROM hunt_flows(hunt_id='$1') GROUP BY 1"
}
# chạy VQL trên WIN-01 bằng Generic.Client.VQL
win_vql() {
    local f st
    f=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='Generic.Client.VQL',
               env=dict(Command='''$1''')).flow_id AS F FROM scope()" | flow_of)
    st=$(wait_flow "$WIN01" "$f" 300)
    [ "$st" = FINISHED ] || warn "Flow $f trên WIN-01: $st"
    vql "SELECT * FROM source(client_id='$WIN01', flow_id='$f', artifact='Generic.Client.VQL')"
}

case "${1:-}" in
    pre)
        say "KB11 chuẩn bị 1: mở handle 0x1010 lành tính tới lsass, xem Sysmon có ghi EID 10 mới không"
        winps lsass_probe.ps1 | tee "$OUT/T5.5-eid10-probe-$STAMP.txt"
        grep -qE 'SO EID 10 lsass moi: [1-9]' "$OUT/T5.5-eid10-probe-$STAMP.txt" \
            && ok "Sysmon ghi EID 10 cho lsass (đo bằng phép mở handle, không suy từ buffer cũ)" \
            || die "Phép mở handle không sinh EID 10 lsass: sửa cấu hình Sysmon trước khi chạy bài tấn công"
        say "KB11 chuẩn bị 2: tham số Hayabusa của Windows-User"
        need_hayabusa_on | tee "$OUT/T5.5-hayabusa-params-$STAMP.txt"
        say "Tải procdump.exe cho bài T1003.001-1 (WIN-01 ra 443 qua FW01)"
        winps atomic_kb11.ps1 prereq | tee "$OUT/T5.5-prereq-$STAMP.txt"
        grep -q 'procdump.exe: [0-9]' "$OUT/T5.5-prereq-$STAMP.txt" \
            && ok "procdump.exe đã có trên WIN-01" || die "Chưa tải được procdump.exe, xem $OUT/T5.5-prereq-$STAMP.txt"
        ;;
    run1)
        need_alert_on
        say "T5.5 Lượt 1: Defender BẬT đầy đủ (behavior monitor + real-time), không loại trừ gì"
        winps atomic_kb11.ps1 unexclude "$LABDIR" > "$OUT/T5.5-exclusion-truoc-$STAMP.txt" 2>&1 || true
        start=$(srv_now)
        say "Chạy bài T1003.001-1 (procdump dump lsass) — mong đợi Defender chặn (HackTool:Win32/DumpLsass)"
        winps atomic_kb11.ps1 run "$DUMP" 2>&1 | tee "$OUT/T5.5-atomic-$STAMP.txt" || true
        say "Defender gán tên gì cho hành vi này (Get-MpThreat)"
        winps atomic_kb11.ps1 threat | tee "$OUT/T5.5-mpthreat-$STAMP.txt"
        winps atomic_kb11.ps1 dump "$DUMP" | tee "$OUT/T5.5-dump-$STAMP.txt"
        say "Phép đo độc lập: mở handle 0x1010 lành tính tới lsass => Sysmon EID 10 mà Defender không chặn"
        winps lsass_probe.ps1 | tee "$OUT/T5.5-eid10-probe-$STAMP.txt"
        say "Chờ cảnh báo Hayabusa về LSASS/credential tới server (tối đa 8 phút)"
        n=$(wait_lsass "$start" 480)
        {
            echo "# start=$start, Lượt 1 (Defender bật đầy đủ). Dump dự kiến: $DUMP"
            echo "# hàng Hayabusa khớp '$LSASS_RULE' (gồm cả cảnh báo AV của chính Defender)"
            lsass_rows "$start"
            echo "# mọi tên luật Hayabusa khác của WIN-01 trong cùng khung giờ (mức nhiễu của kênh)"
            VQL_FORMAT=csv vql "SELECT What, Level, count() AS N FROM source(artifact='$DISCORD',
                start_time=$start, end_time=now() + 60) WHERE Src = 'Hayabusa' AND ClientId = '$WIN01'
                GROUP BY What, Level"
        } | tee "$OUT/T5.5-hayabusa-$STAMP.csv"
        echo "start=$start" > "$OUT/T5.5-window-$STAMP.txt"
        grep -q 'ton tai=False' "$OUT/T5.5-dump-$STAMP.txt" \
            && ok "Lượt 1: Defender chặn, KHÔNG có file dump (đúng mong đợi)" \
            || warn "Lượt 1 lại có file dump? đọc $OUT/T5.5-dump-$STAMP.txt"
        grep -qi 'DumpLsass\|HackTool\|Credential' "$OUT/T5.5-mpthreat-$STAMP.txt" \
            && ok "Defender gán tên mối đe doạ (xem $OUT/T5.5-mpthreat-$STAMP.txt)" \
            || warn "Chưa đọc được tên Defender gán, xem $OUT/T5.5-mpthreat-$STAMP.txt"
        [ "$n" -gt 0 ] && ok "$n hàng cảnh báo LSASS/credential tới server -> $OUT/T5.5-hayabusa-$STAMP.csv" \
            || warn "Không có cảnh báo khớp tên luật sau 8 phút: xem các tên luật khác trong $OUT/T5.5-hayabusa-$STAMP.csv"
        ;;
    run2)
        need_alert_on
        say "T5.6 Lượt 2: giả lập AV bị qua mặt — TẮT TẠM behavior monitor (không tắt cả Defender)"
        winps atomic_kb11.ps1 bmoff | tee "$OUT/T5.6-bmoff-$STAMP.txt"
        grep -q 'BehaviorMonitorEnabled = False' "$OUT/T5.6-bmoff-$STAMP.txt" \
            || { winps atomic_kb11.ps1 bmon >/dev/null 2>&1 || true; die "Không tắt được behavior monitor, đã thử bật lại; xem $OUT/T5.6-bmoff-$STAMP.txt"; }
        # Từ đây tới khi bật lại behavior monitor, bọc để luôn bật lại dù lỗi giữa chừng
        start=$(srv_now)
        say "Chạy lại bài T1003.001-1 — giờ procdump mở được handle và ghi được file dump"
        winps atomic_kb11.ps1 run "$DUMP" 2>&1 | tee "$OUT/T5.6-atomic-$STAMP.txt" || true
        winps atomic_kb11.ps1 dump "$DUMP" | tee "$OUT/T5.6-dump-$STAMP.txt"
        say "EID 10 thật do procdump sinh ra (SourceImage procdump, GrantedAccess 0x1fffff)"
        winps atomic_kb11.ps1 eid10 | tee "$OUT/T5.6-eid10-$STAMP.txt"
        say "Bật lại behavior monitor NGAY sau khi đã có dump"
        winps atomic_kb11.ps1 bmon | tee "$OUT/T5.6-bmon-$STAMP.txt"
        grep -q 'BehaviorMonitorEnabled = True' "$OUT/T5.6-bmon-$STAMP.txt" \
            && ok "Đã bật lại behavior monitor" || warn "CHƯA bật lại được behavior monitor! chạy tay: ./infra/win_build.sh ps win01 infra/remote/win/atomic_kb11.ps1 bmon"
        grep -q 'ton tai=True' "$OUT/T5.6-dump-$STAMP.txt" \
            && ok "File dump có trên đĩa (header MDMP)" || warn "File dump không có: đọc $OUT/T5.6-atomic-$STAMP.txt"
        n=$(wait_lsass "$start" 300)
        { echo "# start=$start, Lượt 2 (behavior monitor tắt tạm)"; lsass_rows "$start"; } | tee "$OUT/T5.6-hayabusa-$STAMP.csv"
        need_windows_online | tee "$OUT/T5.6-clients-$STAMP.txt"
        say "Hunt YARA tìm file có header MDMP trong C:/Velolab/** trên mọi máy Windows, thu file về server"
        h=$(vql "SELECT hunt(description='KB11 - YARA MDMP', artifacts=['Generic.Detection.Yara.Glob'],
                   spec=dict(\`Generic.Detection.Yara.Glob\`=dict(PathGlob='C:/Velolab/**',
                     YaraRule='$YARA_RULE', UploadHits='Y')),
                   os='windows', expires=now() + 3600).HuntId AS H FROM scope()" | hunt_id_of)
        [ -n "$h" ] || die "Không tạo được hunt"
        n2=$(wait_hunt "$h" 3 900); say "Hunt $h: $n2/3 máy xong"
        fid=$(vql "SELECT Flow.session_id AS F FROM hunt_flows(hunt_id='$h') WHERE Flow.client_id = '$WIN01'" | flow_of)
        {
            echo "# hunt $h, PathGlob C:/Velolab/**, luật YARA: $YARA_RULE"; hunt_duration "$h"
            echo "# hàng khớp theo máy (WIN-02 là máy sạch, phải không có dòng nào)"
            vql "SELECT Fqdn, count() AS Hits, enumerate(items=OSPath) AS Files
                 FROM hunt_results(hunt_id='$h', artifact='Generic.Detection.Yara.Glob') GROUP BY Fqdn"
            echo "# file đã thu về server từ flow $fid của WIN-01"
            vql "SELECT * FROM uploads(client_id='$WIN01', flow_id='$fid')"
        } | tee "$OUT/T5.6-yara-$STAMP.txt"
        [ "$n" -gt 0 ] && ok "Lượt 2 cũng có $n hàng cảnh báo LSASS" || warn "Lượt 2 không có cảnh báo LSASS"
        ;;
    cleanup)
        say "T5.7: dọn bài test, xoá file dump, bảo đảm behavior monitor đã bật lại"
        { winps atomic_kb11.ps1 cleanup "$DUMP"
          winps atomic_kb11.ps1 bmon
          winps atomic_kb11.ps1 dump "$DUMP"; } | tee "$OUT/T5.7-cleanup-$STAMP.txt"
        grep -q 'ton tai=False' "$OUT/T5.7-cleanup-$STAMP.txt" \
            && ok "File dump không còn trên WIN-01" || warn "File dump vẫn còn, xem $OUT/T5.7-cleanup-$STAMP.txt"
        grep -q 'BehaviorMonitorEnabled = True' "$OUT/T5.7-cleanup-$STAMP.txt" \
            && ok "Behavior monitor đang bật" || warn "Behavior monitor CHƯA bật, xem $OUT/T5.7-cleanup-$STAMP.txt"
        ;;
    count)
        start="${2:-}"; end="${3:-}"
        if [ -z "$start" ]; then
            w=$(ls -t "$KB2"/T4.3-window-*.txt 2>/dev/null | head -1)
            [ -n "$w" ] || die "Không có file khung giờ T4.3 trong $KB2, truyền tay: ./t55_kb11.sh count <bắt đầu> <kết thúc>"
            start=$(sed -n 's/^start=//p' "$w"); end=$((start + 900))
            say "Dùng khung giờ của $(basename "$w"): start=$start, end=$end (start + 900 giây)"
        fi
        F="$KB2/T5.8-h2-count-$STAMP.txt"
        {
            echo "# T5.8 (YC5, trục H2 của KB9): sự kiện trên client so với hàng tới server"
            echo "# khung giờ: start=$start end=$end (giây, đồng hồ server)"
            echo "# 1) Sysmon EID 13 trong file EVTX của WIN-01 trong khung giờ"
            win_vql "SELECT count() AS EID13 FROM parse_evtx(filename='$SYSMON_EVTX')
                     WHERE System.EventID.Value = 13
                       AND System.TimeCreated.SystemTime > $start AND System.TimeCreated.SystemTime < $end GROUP BY 1"
            echo "# 2) tổng sự kiện Sysmon mọi EID trong khung giờ, tách theo EID"
            win_vql "SELECT System.EventID.Value AS EID, count() AS N FROM parse_evtx(filename='$SYSMON_EVTX')
                     WHERE System.TimeCreated.SystemTime > $start AND System.TimeCreated.SystemTime < $end
                     GROUP BY EID ORDER BY N DESC"
            echo "# 3) hàng Windows.Hayabusa.Monitoring tới server, lọc theo Timestamp của SỰ KIỆN"
            echo "#    (không lọc bằng _ts: đổi event table là có đợt phát lại, tasks.md điểm 40a)"
            vql "SELECT count() AS Rows, min(item=Timestamp.Unix) AS FirstEvent, max(item=Timestamp.Unix) AS LastEvent
                 FROM monitoring(client_id='$WIN01', artifact='$HAYA')
                 WHERE Timestamp.Unix >= $start AND Timestamp.Unix <= $end GROUP BY 1"
            echo "# 4) tên luật của các hàng đó"
            vql "SELECT Title, Level, count() AS N FROM monitoring(client_id='$WIN01', artifact='$HAYA')
                 WHERE Timestamp.Unix >= $start AND Timestamp.Unix <= $end GROUP BY Title, Level ORDER BY N DESC"
        } | tee "$F"
        ok "T5.8 -> $F"
        ;;
    *) sed -n '2,15p' "$0"; exit 2 ;;
esac
