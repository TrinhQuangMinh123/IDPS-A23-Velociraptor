#!/usr/bin/env bash
# Phase 10 (buổi 3) - KB7: hunt toàn mạng đa hệ điều hành + đo thời gian hunt chờ máy offline,
# triage Sigma/Hayabusa trên log cũ. Bật đủ BẢY máy, KHÔNG bật Kali (design §1.3). Chạy SAU KB2
# (Phase 4) và KB4 (Phase 8) nên dấu vết đã có sẵn trên đĩa: file đánh dấu VELOLAB-KB2-MARKER ở
# C:\Users\Public của WIN-01, web shell avatar.php ở /var/www của WEB01. Không đặt lại IOC ở đây;
# nếu thiếu thì chạy ./t41_kb2.sh yara (Windows) hoặc ./t81_kb4.sh attack (Linux) trước.
# Kết quả ghi evidence/KB7/.
#
# Thứ tự buổi 3:
#   1) Bật FW01, VR-SRV, WIN-01, DC01, WEB01, DB01 — ĐỂ WIN-02 TẮT.
#   ./t101_kb7.sh ioc         (chỉ khi IOC đã bị dọn) đặt lại web shell WEB01 + marker WIN-01.
#   ./t101_kb7.sh hunt        T10.1 (7a): tạo 2 hunt YARA (windows + linux), đọc total_clients_scheduled,
#                             chờ 4 máy online xong, đọc kết quả + thời gian nhóm "online ngay".
#   2) Bật WIN-02, chờ nó nối VR-SRV.
#   ./t101_kb7.sh late        T10.1 (7a): chờ WIN-02 xong, đọc hunt_flows, tách hai khoảng thời gian
#                             (online ngay vs WIN-02 bật muộn).
#   ./t101_kb7.sh triage      T10.2 (7b): Windows.Hayabusa.Rules (WIN-01/02, DC01) + Linux.Sigma.Triage
#                             (WEB01/DB01), gom theo Title.
#   ./t101_kb7.sh check       V10.1/V10.2: tóm tắt Mong đợi; nếu một máy thiếu flow thì đọc expires của hunt.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KB7"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
YARA_GLOB=Generic.Detection.Yara.Glob

# IOC đã đặt ở KB2/KB4: không đoán đường dẫn Run key, chỉ cần một bản marker ở C:\Users\Public
# (kb2_marker.ps1 $copy = svc-cache.dat) và web shell ở /var/www. Hai luật YARA dưới đây giống hệt
# hai luật ở t41_kb2.sh (marker) và t81_kb4.sh (web shell PHP).
YARA_WIN='rule Velolab_KB2_Marker { strings: $a = "VELOLAB-KB2-MARKER" condition: $a }'
YARA_LIN='rule Velolab_PHP_WebShell { strings: $m = "VELOLAB-WEBSHELL" $s1 = "system($_GET" $s2 = "shell_exec(" $s3 = "passthru(" condition: $m or any of ($s*) }'
WIN_GLOB='C:/Users/Public/*'   # bản copy marker nằm ở đây, không phụ thuộc giá trị Run key
LIN_GLOB='/var/www/**'

WIN01=$(client_of WIN-01); [ -n "$WIN01" ] || die "Chưa thấy client WIN-01 (bật WIN-01, kiểm GUI clients)"
WIN02=$(client_of WIN-02) || true     # ở bước 'hunt' WIN-02 đang tắt nên có thể rỗng, đó là chủ ý
DC01C=$(client_of DC01) || true
WEB01=$(client_of web01); [ -n "$WEB01" ] || die "Chưa thấy client web01 (bật WEB01, ./t71_linux.sh check)"
DB01C=$(client_of db01) || true

srv_now()   { vql "SELECT now() AS N FROM scope()" | tr -dc 0-9; }
hunt_id_of() { sed -n 's/.*"H":"\([^"]*\)".*/\1/p'; }

# $1 hunt id, $2 số máy cần xong, $3 tối đa giây: chờ total_finished_clients, in số đã xong
wait_hunt() {
    local i n=0
    for i in $(seq $(( $3 / 10 ))); do
        n=$(vql "SELECT stats.total_finished_clients AS N FROM hunts(hunt_id='$1')" | tr -dc 0-9)
        [ "${n:-0}" -ge "$2" ] && break
        sleep 10
    done
    echo "${n:-0}"
}
# $1 hunt id: số máy được giao và số máy đã xong
hunt_counts() {
    vql "SELECT stats.total_clients_scheduled AS Scheduled, stats.total_finished_clients AS Finished,
                expires AS Expires FROM hunts(hunt_id='$1')"
}
# $1 hunt id: giây từ lúc tạo hunt tới flow cuối cùng xong (tính chung, micro giây -> giây)
hunt_duration() {
    vql "LET h <= SELECT create_time FROM hunts(hunt_id='$1')
         SELECT count() AS Flows, (max(item=Flow.active_time) - h[0].create_time) / 1000000 AS Seconds
         FROM hunt_flows(hunt_id='$1') GROUP BY 1"
}
# $1 hunt id: số hàng YARA khớp mỗi máy (chỉ máy có IOC mới ra hàng)
yara_rows_by_host() {
    vql "SELECT Fqdn, count() AS Hits, enumerate(items=OSPath) AS Files
         FROM hunt_results(hunt_id='$1', artifact='$YARA_GLOB') GROUP BY Fqdn"
}
# $1 hostname: in '1' nếu client thấy trong 120s qua (online THẬT), '0' nếu không. client_of chỉ
# cho biết client từng tồn tại, không cho biết đang online — nên dùng hàm này để kiểm WIN-02 đã tắt.
is_online() { vql "SELECT 1 AS Y FROM clients() WHERE os_info.hostname = '$1' AND (now() - last_seen_at/1000000) < 120" | grep -c . ; }
# $1 hunt id, $2 mẫu khớp trên OSPath: số hàng YARA khớp (vd marker của WIN-01, avatar.php của WEB01)
yara_hits_path() { vql "SELECT count() AS N FROM hunt_results(hunt_id='$1', artifact='$YARA_GLOB') WHERE OSPath =~ '$2'" | tr -dc 0-9 ; }
winps() { "$INFRA_DIR/win_build.sh" ps win01 "$1"; }

create_yara_hunt() {   # $1 mô tả, $2 os, $3 glob, $4 luật yara
    vql "SELECT hunt(description='$1', artifacts=['$YARA_GLOB'],
           spec=dict(\`$YARA_GLOB\`=dict(PathGlob='$3', YaraRule='''$4''')),
           os='$2', expires=now() + 7200).HuntId AS H FROM scope()" | hunt_id_of
}
create_triage_hunt() { # $1 mô tả, $2 os, $3 artifact
    vql "SELECT hunt(description='$1', artifacts=['$3'], os='$2', expires=now() + 7200).HuntId AS H FROM scope()" | hunt_id_of
}

case "${1:-}" in
    ioc)
        # Dấu vết KB2/KB4 bị dọn giữa các buổi -> đặt lại trực tiếp (không cần Kali, không phụ thuộc
        # giá trị Run key). WEB01: web shell avatar.php; WIN-01: marker svc-cache.dat.
        say "KB7a: đặt lại IOC trên WEB01 (web shell) và WIN-01 (marker)"
        WEBSHELL='<?php /* VELOLAB-WEBSHELL */ system($_GET["c"]); ?>'
        AVPATH='/var/www/html/dvwa/hackable/uploads/avatar.php'
        b64=$(printf '%s\n' "$WEBSHELL" | base64 -w0)   # base64 để tránh lỗi nháy qua ssh
        ssh_lab web01 "echo $b64 | base64 -d | sudo tee $AVPATH >/dev/null && sudo chown www-data:www-data $AVPATH && sudo ls -l $AVPATH" \
            | tee "$OUT/ioc-web01-$STAMP.txt"
        winps "$INFRA_DIR/remote/win/kb7_ioc.ps1" | tee "$OUT/ioc-win01-$STAMP.txt"
        ok "Đặt IOC xong. Chạy: ./t101_kb7.sh hunt"
        ;;

    hunt)
        [ "$(is_online WIN-02)" != 0 ] && warn "WIN-02 đang ONLINE — KB7a cần WIN-02 TẮT lúc tạo hunt để đo 'chờ máy offline'. Tắt WIN-02 rồi chạy lại." || true
        say "T10.1 (KB7 7a): tạo 2 hunt YARA. Windows (os=windows): marker KB2 ở $WIN_GLOB."
        wh=$(create_yara_hunt 'KB7a - YARA marker Windows' windows "$WIN_GLOB" "$YARA_WIN")
        [ -n "$wh" ] || die "Không tạo được hunt Windows"
        say "T10.1 (KB7 7a): hunt Linux (os=linux): web shell KB4 ở $LIN_GLOB."
        lh=$(create_yara_hunt 'KB7a - YARA web shell Linux' linux "$LIN_GLOB" "$YARA_LIN")
        [ -n "$lh" ] || die "Không tạo được hunt Linux"
        echo "$wh" > "$OUT/.winhunt"; echo "$lh" > "$OUT/.linhunt"
        say "Hunt Windows=$wh, Linux=$lh. Chờ 2 máy Windows online (WIN-01, DC01) + 2 máy Linux (WEB01, DB01)."
        nwin=$(wait_hunt "$wh" 2 600)
        nlin=$(wait_hunt "$lh" 2 600)
        {
            echo "# === KB7a lúc WIN-02 còn TẮT ==="
            echo "# hunt Windows $wh ($nwin/2 máy online xong) — đọc Scheduled sẽ là 2 nếu WIN-02 chưa nối, 3 nếu đã nối"
            hunt_counts "$wh"
            echo "# hunt Linux $lh ($nlin/2 máy xong)"
            hunt_counts "$lh"
            echo "# thời gian 'online ngay' (trước khi bật WIN-02):"
            echo "## Windows:"; hunt_duration "$wh"
            echo "## Linux:";   hunt_duration "$lh"
            echo "# hàng YARA mỗi máy — Mong đợi: WIN-01 có marker, DC01 không; WEB01 có web shell, DB01 không:"
            echo "## Windows:"; yara_rows_by_host "$wh"
            echo "## Linux:";   yara_rows_by_host "$lh"
        } | tee "$OUT/T10.1-7a-online-$STAMP.txt"
        wn=$(yara_hits_path "$wh" 'svc-cache.dat')     # marker KB2 trên WIN-01
        av=$(yara_hits_path "$lh" 'avatar.php')         # web shell KB4 trên WEB01
        echo "# kiểm IOC: WIN-01 marker hits=$wn, WEB01 avatar.php hits=$av" | tee -a "$OUT/T10.1-7a-online-$STAMP.txt"
        if [ "${wn:-0}" -gt 0 ] && [ "${av:-0}" -gt 0 ]; then
            ok "KB7a: WIN-01 có marker, WEB01 có web shell. BÂY GIỜ bật WIN-02 rồi chạy: ./t101_kb7.sh late"
        else
            warn "Thiếu IOC (WIN-01 marker=$wn, WEB01 avatar.php=$av). Chạy: ./t101_kb7.sh ioc  rồi chạy lại hunt."
        fi
        ;;

    late)
        wh=$(cat "$OUT/.winhunt" 2>/dev/null || true); [ -n "$wh" ] || die "Chưa có .winhunt — chạy ./t101_kb7.sh hunt trước"
        WIN02=$(client_of WIN-02); [ -n "$WIN02" ] || die "Chưa thấy client WIN-02 — đã bật WIN-02 và nó nối VR-SRV chưa?"
        say "T10.1 (KB7 7a): WIN-02 online ($WIN02). Chờ hunt Windows $wh xong cả 3 máy."
        n=$(wait_hunt "$wh" 3 900); say "Hunt Windows $wh: $n/3 máy xong"
        {
            echo "# === KB7a sau khi bật WIN-02 ==="
            echo "# đếm lại (Scheduled nay là 3):"; hunt_counts "$wh"
            echo "# hai khoảng thời gian: online ngay (WIN-01, DC01) vs WIN-02 bật muộn —"
            echo "# giây = (Flow.active_time - create_time hunt) / 1e6:"
            vql "LET h <= SELECT create_time FROM hunts(hunt_id='$wh')
                 SELECT if(condition=Flow.client_id='$WIN02', then='WIN-02 (bat muon)', else='online ngay') AS Nhom,
                        count() AS Flows,
                        min(item=(Flow.active_time - h[0].create_time) / 1000000) AS Giay_min,
                        max(item=(Flow.active_time - h[0].create_time) / 1000000) AS Giay_max
                 FROM hunt_flows(hunt_id='$wh') GROUP BY Nhom"
            echo "# flow của WIN-02 (Mong đợi: có flow nhưng 0 hàng YARA — máy sạch):"
            vql "SELECT Fqdn, count() AS Hits FROM hunt_results(hunt_id='$wh', artifact='$YARA_GLOB')
                 WHERE Fqdn =~ 'WIN-02' GROUP BY Fqdn"
        } | tee "$OUT/T10.1-7a-late-$STAMP.txt"
        ok "KB7a xong — xem $OUT/T10.1-7a-late-$STAMP.txt. Tiếp: ./t101_kb7.sh triage"
        ;;

    triage)
        say "T10.2 (KB7 7b): Windows.Hayabusa.Rules (os=windows) + Linux.Sigma.Triage (os=linux), gom theo Title."
        wh=$(create_triage_hunt 'KB7b - Hayabusa Windows' windows Windows.Hayabusa.Rules)
        lh=$(create_triage_hunt 'KB7b - Sigma Linux'      linux   Linux.Sigma.Triage)
        [ -n "$wh" ] && [ -n "$lh" ] || die "Không tạo được hunt triage (bộ Sigma đã nạp ở T1.5 chưa?)"
        echo "$wh" > "$OUT/.wintriage"; echo "$lh" > "$OUT/.lintriage"
        say "Hunt Hayabusa=$wh, Sigma=$lh — triage log cũ, có thể lâu (đọc EVTX/journal). Chờ tối đa 20 phút."
        nwin=$(wait_hunt "$wh" 3 1200)
        nlin=$(wait_hunt "$lh" 2 1200)
        {
            echo "# === KB7b triage Sigma ==="
            echo "# Hayabusa $wh ($nwin/3 máy), Sigma Linux $lh ($nlin/2 máy)"
            echo "# Windows — GROUP BY Title (Mong đợi: WIN-01 có luật khoá Run của KB2, WIN-02 không):"
            VQL_FORMAT=csv vql "SELECT Computer, Title, Level, count() AS N
                FROM hunt_results(hunt_id='$wh', artifact='Windows.Hayabusa.Rules')
                GROUP BY Computer, Title, Level ORDER BY Computer"
            echo "# luật khoá Run chỉ trên WIN-01:"
            vql "SELECT Computer, Title, count() AS N
                 FROM hunt_results(hunt_id='$wh', artifact='Windows.Hayabusa.Rules')
                 WHERE Title =~ 'Run' GROUP BY Computer, Title"
            echo "# Linux — GROUP BY Title:"
            VQL_FORMAT=csv vql "SELECT Computer, Title, Level, count() AS N
                FROM hunt_results(hunt_id='$lh', artifact='Linux.Sigma.Triage')
                GROUP BY Computer, Title, Level ORDER BY Computer"
        } | tee "$OUT/T10.2-7b-triage-$STAMP.txt"
        ok "KB7b xong — xem $OUT/T10.2-7b-triage-$STAMP.txt"
        ;;

    check)
        say "V10.1/V10.2: tóm tắt + nếu một máy thiếu flow thì đọc expires của hunt"
        wh=$(cat "$OUT/.winhunt" 2>/dev/null || true)
        lh=$(cat "$OUT/.linhunt" 2>/dev/null || true)
        {
            echo "# V10.1 KB7a — hàng YARA mỗi máy (Mong đợi 7a: WIN-01 + WEB01 có, WIN-02/DC01/DB01 không):"
            [ -n "$wh" ] && { echo "## hunt Windows $wh:"; hunt_counts "$wh"; yara_rows_by_host "$wh"; }
            [ -n "$lh" ] && { echo "## hunt Linux $lh:";   hunt_counts "$lh"; yara_rows_by_host "$lh"; }
            echo "# V10.2 — flow mỗi máy trong hunt Windows (nếu máy nào thiếu flow, đọc Expires ở trên để biết hunt còn hạn không):"
            [ -n "$wh" ] && vql "SELECT Flow.client_id AS Client, Fqdn, Flow.state AS State FROM hunt_flows(hunt_id='$wh')"
        } | tee "$OUT/V10-check-$STAMP.txt"
        ok "Xem $OUT/V10-check-$STAMP.txt"
        ;;

    *)
        die "Dùng: $0 {ioc|hunt|late|triage|check}  (xem phần đầu file cho thứ tự buổi 3)"
        ;;
esac
