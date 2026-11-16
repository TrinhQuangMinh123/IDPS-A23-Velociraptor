#!/usr/bin/env bash
# Phase 5 (KB10): phát hiện kết nối C2 ra ngoài và phản ứng. Kết quả ghi vào evidence/KB10/.
#   ./t51_kb10.sh prep [IP_KALI]        T5.1: lưu OutboundToC2 + Alert.Discord, bật cho Windows-User
#   ./t51_kb10.sh cut                   xả hàng đợi Alert.Discord (gỡ rồi bật lại trên server monitoring)
#   ./t51_kb10.sh smoke [IP_KALI]       T5.1 "Xong khi": một kết nối tới Kali:443 -> tin [Outbound]
#   ./t51_kb10.sh run 4444|443 [IP]     T5.2, T5.3: ncat trên Kali + hai bài Atomic, thu cảnh báo và log drop FW01
#   ./t51_kb10.sh hunt [IP_KALI]        T5.3: hunt NetstatEnriched mọi máy Windows + Pstree trên WIN-01
#   ./t51_kb10.sh react [PID] [IP]      T5.4: taskkill qua Generic.Client.VQL, cách ly WIN-01, gỡ cách ly
#   ./t51_kb10.sh listener start|stop|log <cổng> [IP]   chỉ bật/tắt/đọc ncat trên Kali
#   ./t51_kb10.sh cleanup [IP_KALI]     dừng C2 trên WIN-01, tắt ncat, gỡ OutboundToC2 khỏi event table
# Kali là C2 giả ở VMnet8 (cùng dải WAN): IP đọc bằng kali_ip() qua VMware Tools, ncat bật qua SSH
# bằng khoá lab (cài một lần: ssh-copy-id -i $LAB_KEY.pub $KALI_USER@<IP Kali>).
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KB10"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
DISCORD=Custom.Velolab.Alert.Discord
OUTB=Custom.Velolab.Windows.OutboundToC2
PROCC=Windows.Events.ProcessCreation
WIN01=$(client_of WIN-01); [ -n "$WIN01" ] || die "Chưa thấy client WIN-01"
KALI=""

srv_now() { vql "SELECT now() AS N FROM scope()" | tr -dc 0-9; }
winps() { "$INFRA_DIR/win_build.sh" ps win01 "$INFRA_DIR/remote/win/$1" "${@:2}"; }
hunt_id_of() { sed -n 's/.*"H":"\([^"]*\)".*/\1/p'; }

# $1 IP Kali (rỗng = đọc từ VMware Tools). Đặt KALI và KALI_IP cho ssh_kali.
kali_set() {
    KALI="${1:-$(kali_ip)}"
    [[ "$KALI" =~ ^[0-9]+(\.[0-9]+){3}$ ]] || die "IP Kali không hợp lệ: '$KALI'"
    export KALI_IP="$KALI"
    say "Kali (C2 giả): $KALI"
    ssh_kali true 2>/dev/null \
        || warn "Chưa SSH được tới $KALI_USER@$KALI bằng khoá lab (chỉ các lệnh cần ncat mới hỏng). Cài một lần: ssh-copy-id -i $LAB_KEY.pub $KALI_USER@$KALI"
}

# Cổng dưới 1024 cần quyền trên Kali: ưu tiên sudo không mật khẩu, rồi tới capability của ncat.
kali_pfx() {
    [ "$1" -ge 1024 ] && { echo ""; return; }
    if ssh_kali 'sudo -n true' >/dev/null 2>&1; then echo "sudo -n"
    elif ssh_kali 'getcap "$(command -v ncat)" 2>/dev/null | grep -q cap_net_bind_service'; then echo ""
    else die "Cổng $1 < 1024 cần quyền trên Kali. Chạy MỘT lần trên Kali rồi gọi lại:
  sudo setcap cap_net_bind_service=+ep \$(command -v ncat)"
    fi
}

# $1 cổng: bật ncat nghe nền trên Kali (gói 'ncat', kiểm bằng which ncat), log /tmp/velolab-ncat-<cổng>.log
# Dọn ncat cũ bằng 'pkill -x ncat' (khớp TÊN tiến trình): KHÔNG dùng 'pkill -f "ncat -lkvnp $p"' vì
# pattern đó khớp luôn chính dòng lệnh SSH đang chạy nó -> tự giết phiên SSH (rc 255). setsid + ba fd
# chuyển hết ra file/null để SSH nhận EOF và trả về ngay; verify ở một call riêng.
listener_start() {
    local p="$1" pfx
    ssh_kali "true" 2>/dev/null || die "SSH tới $KALI_USER@$KALI bằng khoá lab không được. Cài một lần: ssh-copy-id -i $LAB_KEY.pub $KALI_USER@$KALI"
    ssh_kali 'command -v ncat >/dev/null' \
        || die "Kali chưa có ncat (sudo apt install ncat — đọc dòng Remove: trước khi gõ Y; kiểm bằng which ncat)"
    pfx=$(kali_pfx "$p")
    ssh_kali "$pfx pkill -x ncat >/dev/null 2>&1; sleep 1
              rm -f /tmp/velolab-ncat-$p.log
              setsid $pfx ncat -lkvnp $p >/tmp/velolab-ncat-$p.log 2>&1 </dev/null &
              echo started"
    sleep 2
    echo "# ss trên Kali, cổng $p (phải có một dòng LISTEN):"
    ssh_kali "ss -ltn \"( sport = :$p )\" | tail -n +2"
}
listener_stop() {
    local p="$1"
    echo "# ss trên Kali sau khi tắt, cổng $p (không còn dòng LISTEN là đúng):"
    ssh_kali "pkill -x ncat >/dev/null 2>&1; sleep 1; ss -ltn \"( sport = :$p )\" | tail -n +2" || true
}
listener_log() { ssh_kali "cat /tmp/velolab-ncat-$1.log 2>/dev/null || echo '(không có log)'"; }

# $1 từ giây epoch, $2 IP đích, $3 cổng: dòng drop của FW01 (journal của FW01 theo giờ UTC)
fw_drops() {
    local since; since=$(date -u -d "@$1" '+%Y-%m-%d %H:%M:%S')
    ssh_fw01 "sudo journalctl -k --since '$since' --no-pager | grep -F '$LOG_PREFIX_FWD' | grep -F 'DST=$2' | grep -F 'DPT=$3' | tail -20" \
        || echo "(không có dòng drop nào tới $2:$3 từ $since UTC)"
}

need_alert_on() {
    local m; m=$(vql "SELECT get_server_monitoring().artifacts AS A FROM scope()")
    grep -q "\"$DISCORD\"" <<<"$m" || die "$DISCORD chưa bật trên server monitoring (chạy ./t16_discord.sh)"
    grep -q '"Custom.Velolab.LatencyLog"' <<<"$m" && die "LatencyLog còn bật: chạy ./t31_kb3.sh restore trước"
    true
}
# Gỡ rồi bật lại Alert.Discord: bỏ hàng đợi tồn đọng và nạp lại định nghĩa mới (tasks.md điểm 37, 40b)
cut_queue() {
    say "Xả hàng đợi Alert.Discord (rm_server_monitoring rồi add_server_monitoring)"
    vql "SELECT rm_server_monitoring(artifact='$DISCORD') FROM scope()" >/dev/null
    sleep 5
    vql "SELECT add_server_monitoring(artifact='$DISCORD') FROM scope()" >/dev/null
    vql "SELECT get_server_monitoring().artifacts AS A FROM scope()"
}

win_specs() {
    vql "SELECT _value.label AS Label, _value.artifacts.specs AS Specs
         FROM foreach(row=get_client_monitoring().label_events) WHERE Label = 'Windows-User'"
}
windows_online() {
    vql "SELECT client_id, os_info.hostname AS Host, now() - last_seen_at / 1000000 < 300 AS Online
         FROM clients() WHERE os_info.system = 'windows'"
}
need_windows_online() {
    local w h; w=$(windows_online); echo "$w"
    grep "\"Host\":\"WIN-01\"" <<<"$w" | grep -q '"Online":true' || die "WIN-01 không online trong 5 phút qua"
    for h in WIN-02 DC01; do
        grep "\"Host\":\"$h\"" <<<"$w" | grep -q '"Online":true' \
            || warn "$h không online — hunt bỏ qua máy này (mất điểm đối chứng sạch nếu là WIN-02)"
    done
}
# số máy Windows đang online (cho wait_hunt, thay số cứng khi WIN-02 tắt)
windows_online_count() { windows_online | grep -c '"Online":true' || true; }

# $1 giây bắt đầu: các hàng cảnh báo Outbound của WIN-01 kể từ đó (CSV)
outbound_rows() {
    VQL_FORMAT=csv vql "SELECT Src, Level, What, T1, Tc, T2, T3, HttpStatus
        FROM source(artifact='$DISCORD', start_time=$1, end_time=now() + 60)
        WHERE Src = 'Outbound' AND ClientId = '$WIN01'"
}
# $1 giây bắt đầu, $2 tối đa giây: chờ hàng Outbound, in số hàng
wait_outbound() {
    local n=0 i
    for i in $(seq $(( $2 / 10 ))); do
        n=$(vql "SELECT _ts FROM source(artifact='$DISCORD', start_time=$1, end_time=now() + 60)
                 WHERE Src = 'Outbound' AND ClientId = '$WIN01'" | grep -c . || true)
        [ "$n" -gt 0 ] && { sleep 20; break; }
        sleep 10
    done
    vql "SELECT _ts FROM source(artifact='$DISCORD', start_time=$1, end_time=now() + 60)
         WHERE Src = 'Outbound' AND ClientId = '$WIN01'" | grep -c . || true
}

# $1 hunt id, $2 số máy cần xong, $3 tối đa giây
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
# $1 artifact, $2 env dict(...): thu trên WIN-01, in state rồi các hàng
collect_win01() {
    local f st
    f=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='$1', env=$2).flow_id AS F FROM scope()" | flow_of)
    st=$(wait_flow "$WIN01" "$f" 300)
    echo "# $1, flow $f, $st"
    vql "SELECT * FROM source(client_id='$WIN01', flow_id='$f', artifact='$1')"
}
# $1 spec dict, $2 artifact: thu trên WIN-01 với tham số
collect_win01_spec() {
    local f st
    f=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='$2', spec=$1).flow_id AS F FROM scope()" | flow_of)
    st=$(wait_flow "$WIN01" "$f" 300)
    echo "# $2, flow $f, $st"
    vql "SELECT * FROM source(client_id='$WIN01', flow_id='$f', artifact='$2')"
}

case "${1:-}" in
    prep)
        kali_set "${2:-}"
        need_alert_on
        say "T5.1: lưu $OUTB và $DISCORD (đã thêm nhánh outbound)"
        "$INFRA_DIR/t15_artifacts.sh" "$OUTB" "$DISCORD" | tee "$OUT/T5.1-artifacts-$STAMP.txt"
        say "Bật $OUTB (SuspectIPs = $KALI) và $PROCC cho Windows-User"
        for a in "$OUTB" "$PROCC"; do
            vql "SELECT rm_client_monitoring(artifact='$a', label='Windows-User') FROM scope()" >/dev/null 2>&1 || true
        done
        vql "SELECT add_client_monitoring(artifact='$OUTB', label='Windows-User',
               parameters=dict(SuspectIPs='IP,Note\n$KALI,C2 lab KB10\n')) FROM scope()" >/dev/null
        vql "SELECT add_client_monitoring(artifact='$PROCC', label='Windows-User') FROM scope()" >/dev/null
        s=$(win_specs); echo "$s" | tee "$OUT/T5.1-event-table-$STAMP.txt"
        grep -q "\"artifact\":\"$OUTB\"" <<<"$s" || die "Windows-User chưa có $OUTB"
        grep -q "\"artifact\":\"$PROCC\"" <<<"$s" || die "Windows-User chưa có $PROCC"
        grep -F "IP,Note\\n$KALI,C2 lab KB10" <<<"$s" >/dev/null \
            && ok "Tham số SuspectIPs mang IP $KALI" || die "SuspectIPs chưa vào event table"
        warn "Đổi event table => client đọc lại TOÀN BỘ file EVTX (tasks.md điểm 40), kênh Discord sẽ có một đợt phát lại"
        say "Chờ 150 giây cho đợt phát lại tới server rồi xả hàng đợi"
        sleep 150
        cut_queue | tee -a "$OUT/T5.1-event-table-$STAMP.txt"
        ok "T5.1 xong, chạy tiếp: ./t51_kb10.sh smoke $KALI"
        ;;
    cut)
        cut_queue | tee "$OUT/cut-queue-$STAMP.txt"
        ;;
    listener)
        case "${2:-}" in
            start) kali_set "${4:-}"; listener_start "${3:?thiếu cổng}" ;;
            stop)  kali_set "${4:-}"; listener_stop  "${3:?thiếu cổng}" ;;
            log)   kali_set "${4:-}"; listener_log   "${3:?thiếu cổng}" ;;
            *) die "listener start|stop|log <cổng> [IP]" ;;
        esac
        ;;
    smoke)
        kali_set "${2:-}"
        need_alert_on
        say "T5.1 Xong khi: ncat 443 trên Kali, một Test-NetConnection từ WIN-01, chờ tin [Outbound]"
        listener_start 443 | tee "$OUT/T5.1-smoke-$STAMP.txt"
        start=$(srv_now)
        winps net_test.ps1 "$KALI" 443 | tee -a "$OUT/T5.1-smoke-$STAMP.txt"
        n=$(wait_outbound "$start" 300)
        {
            echo "# start=$start, Kali=$KALI"
            echo "# hàng Outbound ở $DISCORD"; outbound_rows "$start"
            echo "# log ncat trên Kali"; listener_log 443
        } | tee -a "$OUT/T5.1-smoke-$STAMP.txt"
        listener_stop 443
        [ "$n" -gt 0 ] && ok "$n hàng [Outbound] -> $OUT/T5.1-smoke-$STAMP.txt" \
            || warn "Chưa có hàng Outbound sau 5 phút: xem $OUT/T5.1-smoke-$STAMP.txt"
        ;;
    run)
        port="${2:-}"; case "$port" in 4444) tag=T5.2 ;; 443) tag=T5.3 ;; *) die "Cổng phải là 4444 hoặc 443" ;; esac
        kali_set "${3:-}"
        need_alert_on
        listener_start "$port" | tee "$OUT/$tag-ncat-start-$STAMP.txt"
        start=$(srv_now)
        if [ "$port" = 4444 ]; then
            say "$tag lượt 4444: powershell mở TCP tới $KALI:4444 (FW01 egress chỉ cho 80/443) — mong đợi bị chặn"
            winps atomic_kb10.ps1 knock "$KALI" 4444 | tee "$OUT/$tag-knock-$STAMP.txt"
        else
            say "$tag lượt 443: powershell mở & GIỮ kết nối tới $KALI:443 — mong đợi FW01 cho qua"
            winps atomic_kb10.ps1 hold "$KALI" 443 | tee "$OUT/$tag-hold-$STAMP.txt"
        fi
        say "Chờ cảnh báo Outbound (tối đa 5 phút)"
        n=$(wait_outbound "$start" 300)
        {
            echo "# start=$start (giờ server), Kali=$KALI, cổng=$port"
            echo "# hàng Outbound (Sysmon EID 3) ở $DISCORD"; outbound_rows "$start"
            echo "# log ncat trên Kali (cổng $port)"; listener_log "$port"
            echo "# log drop của FW01 tới $KALI:$port (theo giờ UTC)"; fw_drops "$start" "$KALI" "$port"
            echo "# kết nối TCP còn mở trên WIN-01 tới $KALI"; winps atomic_kb10.ps1 conn "$KALI"
        } | tee "$OUT/$tag-ketqua-$STAMP.txt"
        if [ "$port" = 4444 ]; then
            listener_stop 4444 | tee -a "$OUT/$tag-ketqua-$STAMP.txt"
            grep -q 'connected=False' "$OUT/$tag-knock-$STAMP.txt" \
                && ok "Lượt 4444: WIN-01 KHÔNG bắt tay được (FW01 chặn)" \
                || warn "Lượt 4444: knock lại báo connected=True? xem $OUT/$tag-knock-$STAMP.txt"
            grep -q "DPT=4444" "$OUT/$tag-ketqua-$STAMP.txt" \
                && ok "FW01 có dòng drop tới $KALI:4444" || warn "Chưa thấy dòng drop 4444 trong journal FW01"
            [ "$n" = 0 ] && ok "Lượt 4444: không có cảnh báo Outbound" \
                || warn "Lượt 4444 có $n hàng Outbound: Sysmon ghi cả lần kết nối bị chặn — đọc cột What"
        else
            [ "$n" -gt 0 ] && ok "Lượt 443: $n hàng Outbound (EID 3) -> $OUT/$tag-ketqua-$STAMP.txt" \
                || warn "Lượt 443 chưa có cảnh báo sau 5 phút: xem $OUT/$tag-ketqua-$STAMP.txt"
            say "Giữ ncat 443 và tiến trình hold cho bước hunt: ./t51_kb10.sh hunt $KALI"
        fi
        ;;
    hunt)
        kali_set "${2:-}"
        need_windows_online | tee "$OUT/T5.3-clients-$STAMP.txt"
        say "T5.3: hunt Windows.Network.NetstatEnriched trên mọi máy Windows"
        h=$(vql "SELECT hunt(description='KB10 - netstat', artifacts=['Windows.Network.NetstatEnriched'],
                   os='windows', expires=now() + 3600).HuntId AS H FROM scope()" | hunt_id_of)
        [ -n "$h" ] || die "Không tạo được hunt"
        cnt=$(windows_online_count); [ "${cnt:-0}" -ge 1 ] || cnt=1
        n=$(wait_hunt "$h" "$cnt" 900); say "Hunt $h: $n/$cnt máy xong"
        {
            echo "# hunt $h"; hunt_duration "$h"
            echo "# hàng có địa chỉ xa là Kali ($KALI)"
            vql "SELECT Fqdn, Pid, Name, Username, Laddr, Lport, Raddr, Rport, Status, CommandLine
                 FROM hunt_results(hunt_id='$h', artifact='Windows.Network.NetstatEnriched/Netstat')
                 WHERE Raddr = '$KALI'"
            echo "# tổng số hàng mỗi máy"
            vql "SELECT Fqdn, count() AS Rows
                 FROM hunt_results(hunt_id='$h', artifact='Windows.Network.NetstatEnriched/Netstat') GROUP BY Fqdn"
            echo "# số hàng tới Kali mỗi máy (WIN-02 là máy sạch, phải không có dòng nào)"
            vql "SELECT Fqdn, count() AS ToKali
                 FROM hunt_results(hunt_id='$h', artifact='Windows.Network.NetstatEnriched/Netstat')
                 WHERE Raddr = '$KALI' GROUP BY Fqdn"
        } | tee "$OUT/T5.3-hunt-netstat-$STAMP.txt"
        pid=$(vql "SELECT Pid FROM hunt_results(hunt_id='$h', artifact='Windows.Network.NetstatEnriched/Netstat')
                   WHERE Raddr = '$KALI' AND Fqdn =~ 'WIN-01' LIMIT 1" | tr -dc 0-9)
        if [ -n "$pid" ]; then
            ok "Tiến trình trên WIN-01 đang nối tới Kali: PID $pid"
            echo "$pid" > "$OUT/T5.3-pid.txt"
            say "Cây tiến trình của PID $pid (Generic.System.Pstree)"
            collect_win01_spec "dict(\`Generic.System.Pstree\`=dict(PidFilter='$pid'))" Generic.System.Pstree \
                | tee "$OUT/T5.3-pstree-$STAMP.txt"
        else
            warn "Hunt không thấy hàng nào tới $KALI trên WIN-01 (kết nối đã đóng? xem $OUT/T5.3-hunt-netstat-$STAMP.txt)"
        fi
        ;;
    react)
        pid="${2:-$(cat "$OUT/T5.3-pid.txt" 2>/dev/null || true)}"
        [ -n "$pid" ] || die "Thiếu PID (chạy ./t51_kb10.sh hunt trước, hoặc truyền tay)"
        kali_set "${3:-}"
        F="$OUT/T5.4-phanung-$STAMP.txt"
        say "T5.4: bảo đảm ncat 443 còn nghe để phép thử trước/sau cách ly so được với nhau"
        listener_start 443 | tee "$F"
        { echo "# trước: kết nối tới $KALI:443 và PID $pid"; winps net_test.ps1 "$KALI" 443
          winps atomic_kb10.ps1 conn "$KALI"; } | tee -a "$F"
        say "Dừng tiến trình $pid bằng Generic.Client.VQL (taskkill /T /F)"
        { collect_win01 Generic.Client.VQL \
            "dict(Command='''SELECT * FROM execve(argv=[\"taskkill\", \"/PID\", \"$pid\", \"/T\", \"/F\"])''')"; } | tee -a "$F"
        { echo "# sau taskkill: Get-Process -Id $pid và kết nối tới Kali"
          winps proc_check.ps1 "$pid" "$KALI"; } | tee -a "$F"
        say "Cách ly WIN-01 (Windows.Remediation.Quarantine)"
        collect_win01 Windows.Remediation.Quarantine 'dict()' | tee -a "$F"
        sleep 20
        { echo "# trong cách ly: $KALI:443"; winps net_test.ps1 "$KALI" 443
          echo "# WIN-01 vẫn nối VR-SRV (Ago: giây từ lần thấy cuối)"; sleep 60
          vql "SELECT os_info.hostname AS Host, now() - last_seen_at / 1000000 AS Ago FROM clients() WHERE client_id = '$WIN01'"
        } | tee -a "$F"
        say "Gỡ cách ly (RemovePolicy)"
        collect_win01 Windows.Remediation.Quarantine "dict(RemovePolicy='Y')" | tee -a "$F"
        vql "SELECT label(client_id='$WIN01', labels=['Quarantine'], op='remove') AS R FROM scope()" >/dev/null
        sleep 10
        { echo "# sau khi gỡ: $KALI:443"; winps net_test.ps1 "$KALI" 443; } | tee -a "$F"
        listener_stop 443
        grep -c 'TcpTestSucceeded : True' "$F" | grep -q '^2$' && grep -q 'TcpTestSucceeded : False' "$F" \
            && ok "443 tới Kali: True -> False -> True" || warn "Chuỗi True/False/True không đúng, xem $F"
        ;;
    cleanup)
        kali_set "${2:-}"
        say "Dọn KB10: dừng tiến trình C2 trên WIN-01, tắt ncat, gỡ $OUTB khỏi event table"
        { winps atomic_kb10.ps1 kill "$KALI"
          listener_stop 4444; listener_stop 443
          vql "SELECT rm_client_monitoring(artifact='$OUTB', label='Windows-User') FROM scope()"
          win_specs; } | tee "$OUT/T5.4-cleanup-$STAMP.txt"
        ;;
    *) sed -n '2,15p' "$0"; exit 2 ;;
esac
