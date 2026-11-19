#!/usr/bin/env bash
# KS2 (Buổi B): Phản ứng khẩn khi có bản tin CVE/IOC mới ("Log4Shell ngày đầu").
# Đặt thư viện giả trên WEB01, gửi 3 request mang chuỗi đánh dấu từ Kali qua DNAT, rồi chạy
# 3 hunt song song (tìm file/YARA, tìm log Apache, tìm kết nối tới IP C2) và nâng cấp thành
# luật giám sát liên tục qua tham số ApacheEvents (không sửa VQL).
#   ./s2_ioc.sh plant              đặt thư viện giả trên WEB01
#   ./s2_ioc.sh advisory [IP_KALI] tạo bản tin IOC giả ở evidence/KS2/advisory.txt
#   ./s2_ioc.sh probe [IP_KALI]    từ Kali gửi 3 request mang chuỗi VELOLAB-KS2-PROBE qua DNAT
#   ./s2_ioc.sh hunt [IP_KALI]     chạy 3 hunt song song (YARA, LogHunter, Netstat) + đo thời gian
#   ./s2_ioc.sh watch [IP_KALI]    thêm regex IOC vào tham số ApacheEvents -> thử 1 request -> Discord
#   ./s2_ioc.sh check              kiểm tiêu chí đạt KS2
#   ./s2_ioc.sh clean              xoá thư viện giả trên WEB01, trả Rules ApacheEvents về mặc định
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KS2"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
APACHE=Custom.Velolab.Linux.ApacheEvents
DISCORD=Custom.Velolab.Alert.Discord
YARA_GLOB=Generic.Detection.Yara.Glob
LOGHUNTER=Linux.Sys.LogHunter
NET_LIN=Linux.Network.NetstatEnriched
NET_LIN_SRC=Linux.Network.NetstatEnriched/Netstat
NET_WIN=Windows.Network.NetstatEnriched
NET_WIN_SRC=Windows.Network.NetstatEnriched/Netstat

YARA_KS2='rule Velolab_KS2_VulnLib { strings: $a = "VELOLAB-KS2-VULNLIB" condition: $a }'
PROBE_STR='VELOLAB-KS2-PROBE'
KALI=""

srv_now() { vql "SELECT now() AS N FROM scope()" | tr -dc 0-9; }
hunt_id_of() { sed -n 's/.*"H":"\([^"]*\)".*/\1/p'; }

kali_set() {
    KALI="${1:-$(kali_ip)}"
    [[ "$KALI" =~ ^[0-9]+(\.[0-9]+){3}$ ]] || die "IP Kali không hợp lệ: '$KALI'"
    export KALI_IP="$KALI"
    say "Kali (WAN): $KALI; mục tiêu DNAT: http://$FW01_WAN_IP/dvwa/login.php"
    ssh_kali true 2>/dev/null || die "Chưa SSH được tới $KALI_USER@$KALI bằng khoá lab"
}

online_os_count() {
    vql "SELECT 1 AS Y FROM clients() WHERE os_info.system = '$1' AND (now() - last_seen_at/1000000) < 300" | grep -c . || true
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

cut_queue() {
    say "cut_queue: rm+add $DISCORD để re-subscribe watch_monitoring"
    vql "SELECT rm_server_monitoring(artifact='$DISCORD') FROM scope()" >/dev/null
    sleep 5
    vql "SELECT add_server_monitoring(artifact='$DISCORD') FROM scope()" >/dev/null
    sleep 8
}

do_plant() {
    say "KS2 plant: đặt thư viện giả velolab-logging-2.14.0 trên WEB01"
    scp_lab "$INFRA_DIR/remote/web01_ks2_plant.sh" web01:/tmp/web01_ks2_plant.sh
    ssh_lab web01 "sudo bash /tmp/web01_ks2_plant.sh plant" | tee "$OUT/KS2-plant-$STAMP.txt"
    ok "Đã đặt thư viện giả trên WEB01"
}

do_advisory() {
    kali_set "${1:-}"
    local sha
    sha=$(ssh_lab web01 "sha256sum /var/www/html/dvwa/vendor/velolab-logging-2.14.0/velolab-logging.jar" | awk '{print $1}')
    [ -n "$sha" ] || die "Chưa có file trên WEB01 (chạy ./s2_ioc.sh plant trước)"
    cat > "$OUT/advisory.txt" <<EOF
# Bản tin cảnh báo CVE/IOC giả lập (KS2 - $(date -Is))
Advisory_ID: VELOLAB-ADV-2026-001
Mo_ta: Thu vien gia lap velolab-logging 2.14.0 co lo hong cho phep thu khai thac qua User-Agent
IOC_File_Path: /var/www/html/dvwa/vendor/velolab-logging-2.14.0/velolab-logging.jar
IOC_File_SHA256: $sha
IOC_File_Signature: VELOLAB-KS2-VULNLIB
IOC_Log_Regex: $PROBE_STR
IOC_C2_IP: $KALI
EOF
    cat "$OUT/advisory.txt"
    ok "Đã ghi $OUT/advisory.txt"
}

do_probe() {
    kali_set "${1:-}"
    say "KS2 probe: gửi 3 HTTP GET từ Kali mang User-Agent chứa $PROBE_STR"
    {
        echo "# T0=$(date +%s) ($(date -Is))"
        ssh_kali "for i in 1 2 3; do code=\$(curl -s -o /dev/null -w '%{http_code}' -A 'Mozilla/5.0 $PROBE_STR/1.0' 'http://$FW01_WAN_IP/dvwa/login.php'); echo \"req_\$i http=\$code\"; sleep 1; done"
    } | tee "$OUT/KS2-probe-$STAMP.txt"
    ok "Đã gửi 3 request probe từ Kali ($KALI)"
}

do_hunt() {
    kali_set "${1:-}"
    local nlin nwin
    nlin=$(online_os_count linux)
    nwin=$(online_os_count windows)
    say "Máy đang online: Linux=$nlin, Windows=$nwin"
    [ "$nlin" -ge 2 ] || die "Cần ít nhất WEB01 và DB01 online (Linux=$nlin)"

    say "KS2 hunt: tạo 3 hunt song song (1: YARA tìm thư viện, 2: LogHunter tìm probe, 3: Netstat tìm kết nối C2)"
    local t_start h_yara h_log h_net_lin h_net_win="" h_yara_win=""
    t_start=$(vql "SELECT now(ns=TRUE) AS N FROM scope()" | tr -dc 0-9)

    h_yara=$(vql "SELECT hunt(description='KS2-1 YARA vuln lib (Linux)',
        artifacts=['$YARA_GLOB'],
        spec=dict(\`$YARA_GLOB\`=dict(PathGlob='/var/www/**', YaraRule='''$YARA_KS2''')),
        os='linux', expires=now() + 3600).HuntId AS H FROM scope()" | hunt_id_of)

    h_log=$(vql "SELECT hunt(description='KS2-2 LogHunter probe Apache',
        artifacts=['$LOGHUNTER'],
        spec=dict(\`$LOGHUNTER\`=dict(TargetFiles='/var/log/apache2/*', SearchRegex='$PROBE_STR')),
        os='linux', expires=now() + 3600).HuntId AS H FROM scope()" | hunt_id_of)

    h_net_lin=$(vql "SELECT hunt(description='KS2-3 Netstat C2 check (Linux)',
        artifacts=['$NET_LIN'], os='linux', expires=now() + 3600).HuntId AS H FROM scope()" | hunt_id_of)

    if [ "$nwin" -gt 0 ]; then
        h_yara_win=$(vql "SELECT hunt(description='KS2-1b YARA vuln lib (Windows)',
            artifacts=['$YARA_GLOB'],
            spec=dict(\`$YARA_GLOB\`=dict(PathGlob='C:/{Users/Public,Velolab}/**', YaraRule='''$YARA_KS2''')),
            os='windows', expires=now() + 3600).HuntId AS H FROM scope()" | hunt_id_of)
        h_net_win=$(vql "SELECT hunt(description='KS2-3b Netstat C2 check (Windows)',
            artifacts=['$NET_WIN'], os='windows', expires=now() + 3600).HuntId AS H FROM scope()" | hunt_id_of)
    fi

    [ -n "$h_yara" ] && [ -n "$h_log" ] && [ -n "$h_net_lin" ] || die "Tạo hunt KS2 lỗi"
    { echo "h_yara=$h_yara"; echo "h_log=$h_log"; echo "h_net_lin=$h_net_lin"
      echo "h_yara_win=$h_yara_win"; echo "h_net_win=$h_net_win"; echo "kali=$KALI"; echo "t_start=$t_start"
    } > "$OUT/.last_hunts"

    wait_hunt "$h_yara" "$nlin" 300 >/dev/null
    wait_hunt "$h_log" "$nlin" 300 >/dev/null
    wait_hunt "$h_net_lin" "$nlin" 300 >/dev/null
    if [ "$nwin" -gt 0 ]; then
        wait_hunt "$h_yara_win" "$nwin" 300 >/dev/null
        wait_hunt "$h_net_win" "$nwin" 300 >/dev/null
    fi

    {
        echo "# === KS2 3-Hunt Response (Linux=$nlin, Windows=$nwin, C2=$KALI) ==="
        echo "# 1. YARA tìm thư viện giả (h_yara=$h_yara):"
        vql "SELECT Fqdn, OSPath, Size FROM hunt_results(hunt_id='$h_yara', artifact='$YARA_GLOB')"
        if [ -n "$h_yara_win" ]; then
            echo "# 1b. YARA Windows (h_yara_win=$h_yara_win):"
            vql "SELECT Fqdn, OSPath FROM hunt_results(hunt_id='$h_yara_win', artifact='$YARA_GLOB')"
        fi
        echo "# 2. LogHunter tìm dấu khai thác $PROBE_STR (h_log=$h_log):"
        vql "SELECT Fqdn, OSPath, LineNumber, Line FROM hunt_results(hunt_id='$h_log', artifact='$LOGHUNTER')"
        echo "# 3. Netstat kết nối tới C2 $KALI (h_net_lin=$h_net_lin):"
        vql "SELECT Fqdn, Name, Pid, RemoteAddr, RemotePort, Status FROM hunt_results(hunt_id='$h_net_lin', artifact='$NET_LIN_SRC') WHERE RemoteAddr = '$KALI'"
        if [ -n "$h_net_win" ]; then
            vql "SELECT Fqdn, Name, Pid, RemoteAddr, RemotePort, Status FROM hunt_results(hunt_id='$h_net_win', artifact='$NET_WIN_SRC') WHERE RemoteAddr = '$KALI'"
        fi
        echo "# Thời gian từng hunt (create_time -> Flow.active_time cuối cùng):"
        for h in $h_yara $h_log $h_net_lin $h_yara_win $h_net_win; do
            vql "LET h <= SELECT create_time FROM hunts(hunt_id='$h')
                 SELECT '$h' AS HuntId, count() AS Flows,
                        (max(item=Flow.active_time) - h[0].create_time) / 1000000 AS Seconds
                 FROM hunt_flows(hunt_id='$h') GROUP BY 1" | tail -1
        done
    } | tee "$OUT/KS2-hunt-$STAMP.txt"
    ok "Đã lưu kết quả 3 hunt vào $OUT/KS2-hunt-$STAMP.txt"
}

do_watch() {
    kali_set "${1:-}"
    say "KS2 watch: thêm luật KS2_IOC ($PROBE_STR) vào tham số Rules của $APACHE (không sửa VQL)"
    local rules_new
    rules_new='Tag,Regex
SQLi,(?i)(union(\s|%20|\+)+select|%27(\s|%20|\+)*or|sleep\()
PathTraversal,(\.\./|%2e%2e%2f)
Upload,(?i)POST .*/vulnerabilities/upload
WebShellCall,(?i)/hackable/uploads/[^ ]+\.php
KS2_IOC,'"$PROBE_STR"

    vql "SELECT rm_client_monitoring(artifact='$APACHE', label='Linux-Web') FROM scope()" >/dev/null 2>&1 || true
    vql "SELECT add_client_monitoring(artifact='$APACHE', label='Linux-Web',
           parameters=dict(Rules='''$rules_new''')) FROM scope()" >/dev/null
    ssh_lab web01 "sudo systemctl restart velociraptor_client"
    sleep 10
    cut_queue

    local start n=0 i
    start=$(srv_now)
    say "Gửi 1 request probe từ Kali lúc $start, chờ cảnh báo [KS2_IOC][Apache] tới Discord..."
    ssh_kali "curl -s -o /dev/null -w 'http=%{http_code}\n' -A 'Mozilla/5.0 $PROBE_STR/1.0' 'http://$FW01_WAN_IP/dvwa/login.php'"
    for i in $(seq 15); do
        n=$(vql "SELECT _ts FROM source(artifact='$DISCORD', start_time=$start, end_time=now()+120)
                 WHERE Src = 'Apache' AND Level = 'KS2_IOC'" | grep -c . || true)
        [ "$n" -gt 0 ] && { sleep 10; break; }
        sleep 10
    done
    VQL_FORMAT=csv vql "SELECT Src, Level, What, Tc, T2, T3, HttpStatus, ClientId
        FROM source(artifact='$DISCORD', start_time=$start, end_time=now()+120)
        WHERE Src = 'Apache' AND Level = 'KS2_IOC'" | tee "$OUT/KS2-watch-$STAMP.csv"
    n=$(grep -c 'KS2_IOC' "$OUT/KS2-watch-$STAMP.csv" || true)
    [ "$n" -gt 0 ] && ok "KS2 watch: đã nhận $n cảnh báo [KS2_IOC][Apache]!" || die "Chưa thấy cảnh báo KS2_IOC ở Discord"
}

do_check() {
    local hf cf wf
    hf=$(ls -t "$OUT"/KS2-hunt-*.txt 2>/dev/null | head -1 || true)
    wf=$(ls -t "$OUT"/KS2-watch-*.csv 2>/dev/null | head -1 || true)
    [ -n "$hf" ] && [ -n "$wf" ] || die "Thiếu kết quả hunt hoặc watch trong $OUT"
    {
        echo "# === KS2 Check ==="
        grep -q 'velolab-logging.jar' "$hf" && echo "[OK] 1. YARA tìm thấy thư viện giả trên WEB01" || { echo "[MISS] 1. YARA"; false; }
        ! grep -q '"Fqdn":"db01' "$hf" && echo "[OK] 2. DB01 sạch (không có thư viện giả hay log Apache)" || { echo "[FAIL] 2. DB01 có hàng"; false; }
        local log_hits; log_hits=$(grep -c "$PROBE_STR" "$hf" || true)
        echo "[INFO] Số dòng LogHunter khớp $PROBE_STR: $log_hits"
        [ "$log_hits" -ge 3 ] && echo "[OK] 3. LogHunter trả >= 3 request từ IP Kali" || { echo "[MISS] 3. LogHunter"; false; }
        grep -q 'KS2_IOC' "$wf" && grep -q ',200,' "$wf" && echo "[OK] 4. Watch liên tục nhận cảnh báo KS2_IOC (HttpStatus 200)" || { echo "[MISS] 4. Watch"; false; }
    } | tee "$OUT/KS2-check-$STAMP.txt"
    ok "KS2 ĐẠT!"
}

do_clean() {
    say "KS2 clean: xoá thư viện giả trên WEB01 và trả Rules $APACHE về mặc định"
    scp_lab "$INFRA_DIR/remote/web01_ks2_plant.sh" web01:/tmp/web01_ks2_plant.sh
    ssh_lab web01 "sudo bash /tmp/web01_ks2_plant.sh clean" | tee "$OUT/KS2-clean-$STAMP.txt"
    vql "SELECT rm_client_monitoring(artifact='$APACHE', label='Linux-Web') FROM scope()" >/dev/null 2>&1 || true
    vql "SELECT add_client_monitoring(artifact='$APACHE', label='Linux-Web') FROM scope()" >/dev/null
    ssh_lab web01 "sudo systemctl restart velociraptor_client"
    sleep 10
    ok "Đã dọn sạch KS2"
}

case "${1:-}" in
    plant)    do_plant ;;
    advisory) do_advisory "${2:-}" ;;
    probe)    do_probe "${2:-}" ;;
    hunt)     do_hunt "${2:-}" ;;
    watch)    do_watch "${2:-}" ;;
    check)    do_check ;;
    clean)    do_clean ;;
    *) sed -n '2,12p' "$0"; exit 2 ;;
esac
