#!/usr/bin/env bash
# Phase 7 (buổi 2) - hạ tầng Linux: WEB01 ở DMZ có DVWA đọc database của DB01 ở SERVER, web vào
# được từ WAN qua DNAT giữ IP nguồn thật, hai client Velociraptor Linux enroll. Chạy trên WSL.
#   ./t71_linux.sh clone      T7.1 linked clone WEB01, DB01 (BẬT MÁY ẢO) rồi lấy giờ từ FW01
#   ./t71_linux.sh db         T7.2 MariaDB trên DB01: general log, user dvwa chỉ từ WEB01
#   ./t71_linux.sh fw         T7.3 nftables đợt 2 trên FW01 (DNAT WAN:80 -> WEB01, DMZ -> DB01:3306)
#   ./t71_linux.sh web        T7.4 Apache + PHP + DVWA trên WEB01, mức bảo mật low
#   ./t71_linux.sh dnat       T7.4 kiểm đường từ WAN vào qua DNAT, access.log phải giữ IP nguồn
#   ./t71_linux.sh client     T7.5 client Velociraptor trên WEB01, DB01 + label + đường nền
#   ./t71_linux.sh check      V7.1, V7.2: năm client đúng label; DMZ không đi tới chỗ khác
#   ./t71_linux.sh apt-open web01|db01    mở tạm 80, 443, 53 ra WAN cho đúng IP đó (tasks.md điểm 7)
#   ./t71_linux.sh apt-close              xoá mọi luật tạm vừa mở (chạy cả khi script lỗi giữa đường)
# Thứ tự: clone -> db -> fw -> web -> client -> check (DB01 trước WEB01 vì DVWA cần database).
set -euo pipefail
. "$(dirname "$0")/lib.sh"

MODE="${1:-}"
STAMP=$(date +%Y%m%d-%H%M%S)
SECRETS="$BUILD_DIR/secrets.env"
IFACES="$BUILD_DIR/t02/ifaces.env"
TMPTAG="$TMP_APT_TAG"   # lib.sh giữ tên comment của luật tạm

log_to() { mkdir -p "$EVIDENCE_DIR"; tee "$EVIDENCE_DIR/$1-$STAMP.txt"; }

# Mật khẩu user dvwa của database: sinh một lần, giữ trong secrets.env (không in ra, không vào docs)
db_pass() {
    # shellcheck disable=SC1090
    . "$SECRETS"
    if [ -z "${DVWA_DB_PASS:-}" ]; then
        DVWA_DB_PASS=$(openssl rand -base64 18 | tr -dc 'A-Za-z0-9' | cut -c1-16)
        ( umask 077; printf 'DVWA_DB_PASS=%q\n' "$DVWA_DB_PASS" >> "$SECRETS" )
        ok "Đã ghi mật khẩu user dvwa vào $SECRETS"
    fi
}

# ---- luật tạm cho apt (điểm chốt 7: chỉ mở theo đúng IP máy đang cài, đóng ngay sau khi xong) ----
host_ip_zone() {   # $1 = web01|db01 -> HIP, HZONE
    case "$1" in
        web01) HIP=$IP_WEB01; HZONE=dmz ;;
        db01)  HIP=$IP_DB01;  HZONE=server ;;
        *) die "Máy '$1' không phải WEB01 hay DB01" ;;
    esac
}

apt_open() {
    [ -f "$IFACES" ] || die "Chưa có $IFACES, chạy ./t02_fw01_nftables.sh detect trước"
    # shellcheck disable=SC1090
    . "$IFACES"
    local h ifz
    for h in "$@"; do
        host_ip_zone "$h"
        ifz="IF_$HZONE"
        say "FW01: mở tạm 80, 443, 53 ra WAN cho $h ($HIP)"
        ssh_fw01 "sudo bash -s" <<<"set -e
$(tmp_apt_add "${!ifz}" "$IF_wan" "$HIP")"
    done
    ssh_fw01 "sudo nft -a list chain inet velolab forward | grep '$TMPTAG'" | sed 's/^/    /'
    for h in "$@"; do
        ssh_lab "$h" "getent hosts archive.ubuntu.com >/dev/null && echo 'phan giai ten: OK' || echo 'phan giai ten: HONG'"
    done
}

apt_close() {
    say "FW01: xoá luật tạm $TMPTAG"
    ssh_fw01 "sudo bash -s" <<<"set -e
$(tmp_apt_del)
n=\$(nft -a list chain inet velolab forward | grep -c '$TMPTAG' || true)
echo \"con lai \$n luat tam\"
[ \"\$n\" = 0 ]"
    ok "Không còn luật tạm trên FW01"
}

# Đóng luật tạm cả khi bước cài lỗi giữa đường (không dùng trap RETURN: set -e thoát trước khi trap chạy)
with_apt() {   # $1 = máy mở đường, phần còn lại = lệnh chạy
    local h=$1 rc=0; shift
    apt_open "$h"
    "$@" || rc=$?
    apt_close || warn "Không xoá được luật tạm, chạy ./t71_linux.sh apt-close"
    return $rc
}

# ---- T7.1 ----
t71_clone() {
    say "T7.1: linked clone WEB01 (DMZ) và DB01 (SERVER) rồi lấy giờ từ FW01"
    warn "Hai lệnh dưới đây BẬT máy ảo. Buổi 2 không cần DC01, WIN-01, WIN-02 (design.md §1.3)."
    "$INFRA_DIR/vm_build.sh" clone db01
    "$INFRA_DIR/vm_build.sh" clone web01
    "$INFRA_DIR/t03_chrony.sh" web01 db01
    ssh_lab web01 'hostname; ip -4 -br a show ens32; ip -4 route show default' | log_to T7.1-web01-net
    ssh_lab db01  'hostname; ip -4 -br a show ens32; ip -4 route show default' | log_to T7.1-db01-net
}

# ---- T7.2 ----
t71_db() {
    db_pass
    say "T7.2: MariaDB trên DB01, general log, user dvwa chỉ từ WEB01 ($IP_WEB01)"
    scp_lab "$INFRA_DIR/remote/db01_mariadb.sh" db01:/tmp/
    with_apt db01 ssh_lab db01 "sudo bash /tmp/db01_mariadb.sh '$IP_DB01' '$IP_WEB01' '$DVWA_DB_PASS'" \
        | log_to T7.2-db01-mariadb
    local out
    out=$(ssh_lab db01 "sudo mariadb -B -e \"SHOW VARIABLES LIKE 'general_log%';\"; sudo mariadb -B -e \"SELECT host FROM mysql.user WHERE user='dvwa';\"")
    echo "$out" | grep -q $'general_log\tON' || die "general_log chưa ON: $out"
    echo "$out" | grep -q '/var/log/mysql/mysql.log' || die "general_log_file không phải /var/log/mysql/mysql.log"
    echo "$out" | grep -qx "$IP_WEB01" || die "user dvwa không giới hạn ở $IP_WEB01: $out"
    ssh_lab db01 "sudo cat /etc/mysql/mariadb.conf.d/60-velolab.cnf" > "$EVIDENCE_DIR/T7.2-60-velolab.cnf"
    ok "general_log ON, file /var/log/mysql/mysql.log, user dvwa chỉ từ $IP_WEB01"
}

# ---- T7.3 ----
t71_fw() {
    say "T7.3: áp nftables đợt 2 trên FW01 (thêm DNAT WAN:80 -> WEB01, DMZ -> DB01:3306, DMZ -> VR-SRV:8000)"
    "$INFRA_DIR/t02_fw01_nftables.sh" apply 7
    [ -f "$IFACES" ] || die "Chưa có $IFACES"
    # shellcheck disable=SC1090
    . "$IFACES"
    local rs
    rs=$(ssh_fw01 "sudo nft list ruleset")
    echo "$rs" | log_to T7.3-ruleset >/dev/null
    say "Ba luật forward và chain nat của đợt 2 trong ruleset đang chạy:"
    grep -nE "dnat ip to|dport 3306|$IF_dmz\" oifname|chain prerouting" <<<"$rs" | sed 's/^/    /'
    grep -q "dnat ip to $IP_WEB01:80" <<<"$rs" || die "Chưa có luật DNAT WAN:80 -> $IP_WEB01"
    grep -q "ip daddr $IP_DB01 tcp dport 3306 accept" <<<"$rs" || die "Chưa có luật WEB01 -> DB01:3306"
    grep -q "ip daddr $IP_VR_SRV tcp dport 8000 accept" <<<"$rs" || die "Mất luật -> VR-SRV:8000"
    # masquerade chỉ được áp cho chiều ra WAN; một luật snat nào khác sẽ làm access.log mang IP FW01
    local post n
    post=$(sed -n '/chain postrouting/,/}/p' <<<"$rs")
    n=$(grep -c 'masquerade\|snat' <<<"$post" || true)
    [ "$n" = 1 ] || die "chain postrouting có $n luật nat, xem $EVIDENCE_DIR/T7.3-ruleset-$STAMP.txt"
    grep -q "oifname \"$IF_wan\"" <<<"$post" || die "Luật masquerade không giới hạn ở card WAN ($IF_wan)"
    ok "Ruleset đợt 2 đã áp; nat chỉ có DNAT:80 và một masquerade ra $IF_wan"
}

# ---- T7.4 ----
t71_web() {
    db_pass
    say "T7.4: Apache + PHP + DVWA trên WEB01, database trỏ DB01 ($IP_DB01)"
    scp_lab "$INFRA_DIR/remote/web01_dvwa.sh" web01:/tmp/
    with_apt web01 ssh_lab web01 "sudo bash /tmp/web01_dvwa.sh '$IP_DB01' '$DVWA_DB_PASS'" \
        | log_to T7.4-web01-dvwa
    local code
    code=$(ssh_lab web01 "curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1/")
    [ "$code" = 200 ] || die "curl http://127.0.0.1/ trên WEB01 trả $code"
    ssh_lab db01 "sudo mariadb -e 'SHOW TABLES FROM dvwa;' -B" | log_to T7.4-dvwa-tables | sed 's/^/    /'
    ssh_lab db01 "sudo mariadb -e 'SHOW TABLES FROM dvwa;' -B" | grep -q users \
        || die "Database dvwa chưa có bảng users (setup.php chưa tạo được bảng)"
    ok "Apache trả 200, database dvwa có bảng của DVWA"
    say "Từ máy Windows / Kali vào: http://$FW01_WAN_IP/dvwa/ (DNAT của T7.3), tài khoản admin/password"
}

# ---- T7.5 ----
t71_client() {
    local ver=0.77.3 deb
    say "T7.5: sinh gói .deb client trên VR-SRV rồi cài cho WEB01, DB01"
    # Cấu hình client ghi trong /tmp/debclient (thư mục của root): Ubuntu bật fs.protected_regular
    # nên root không ghi được lên file của user khác nằm thẳng trong /tmp.
    ssh_lab vr-srv "sudo bash -s" <<EOF
set -euo pipefail
rm -rf /tmp/debclient && mkdir -p /tmp/debclient
cd /tmp/debclient
velociraptor --config /etc/velociraptor/server.config.yaml config client > client.config.yaml
velociraptor debian client --config client.config.yaml --binary /usr/local/bin/velociraptor --output /tmp/debclient
shred -u client.config.yaml
chown $LAB_USER /tmp/debclient/*.deb
ls -l /tmp/debclient
EOF
    deb=$(ssh_lab vr-srv "ls /tmp/debclient/*.deb | head -1")
    [ -n "$deb" ] || die "Không sinh được gói .deb client trên VR-SRV"
    mkdir -p "$BUILD_DIR/velociraptor"
    scp_lab "vr-srv:$deb" "$BUILD_DIR/velociraptor/"
    local local_deb="$BUILD_DIR/velociraptor/$(basename "$deb")"
    ok "Gói client: $local_deb ($(du -h "$local_deb" | cut -f1))"

    local h
    for h in web01 db01; do
        scp_lab "$local_deb" "$h:/tmp/"
        ssh_lab "$h" "sudo dpkg -i /tmp/$(basename "$deb") >/dev/null; systemctl list-units 'velociraptor*' --no-legend"
    done

    say "Chờ hai client enroll (tối đa 3 phút)"
    local i n=0
    for i in $(seq 36); do
        n=$(vql "SELECT os_info.hostname AS H FROM clients() WHERE H =~ 'web01|db01'" | grep -c '"H"' || true)
        [ "$n" -ge 2 ] && break
        sleep 5
    done
    [ "$n" -ge 2 ] || die "Sau 3 phút chỉ thấy $n client Linux trong clients()"

    say "Gán label theo design.md §1.6"
    vql "SELECT label(client_id=client_id, labels=['Linux-Web'], op='set') AS Done FROM clients() WHERE os_info.hostname = 'web01'" >/dev/null
    vql "SELECT label(client_id=client_id, labels=['Linux-DB'], op='set') AS Done FROM clients() WHERE os_info.hostname = 'db01'" >/dev/null
    vql "SELECT client_id, os_info.hostname AS Host, labels, timestamp(epoch=last_seen_at) AS LastSeen
         FROM clients() WHERE client_id != 'server' ORDER BY Host" | log_to T7.5-clients

    # đường nền lúc nghỉ của WEB01 (mốc so cho KB4, cùng kiểu T1.4)
    say "Đường nền Generic.Client.Stats của WEB01: chờ client gửi vài hàng (tối đa 5 phút)"
    local cid rows; cid=$(client_of web01)
    [ -n "$cid" ] || die "Không lấy được client id của web01"
    for i in $(seq 30); do
        # count() đếm dồn theo từng hàng (một dòng jsonl mỗi hàng), nên lấy dòng cuối
        rows=$(vql "SELECT count() AS N FROM source(artifact='Generic.Client.Stats', client_id='$cid')" \
               | tail -1 | sed -n 's/.*"N":\([0-9]*\).*/\1/p')
        [ "${rows:-0}" -ge 3 ] && break
        sleep 10
    done
    say "WEB01 có ${rows:-0} hàng Generic.Client.Stats"
    # Timestamp là giờ sự kiện trên client; _ts là lúc server nhận cả lô nên mọi hàng giống nhau
    # (tasks.md điểm 40a). Đường nền lấy theo giờ sự kiện.
    VQL_FORMAT=csv vql "SELECT timestamp(epoch=Timestamp) AS T, CPUPercent, RSS/1000000 AS RSS_MB
        FROM source(artifact='Generic.Client.Stats', client_id='$cid') LIMIT 50" \
        > "$EVIDENCE_DIR/T7.5-web01-stats-$STAMP.csv"
    wc -l "$EVIDENCE_DIR/T7.5-web01-stats-$STAMP.csv"
    [ "${rows:-0}" -ge 3 ] || warn "Dưới 3 hàng: đọc lại sau ít phút, biểu đồ CPU trên GUI sẽ rõ hơn"
}

# ---- T7.4 phần đi từ ngoài vào: DNAT phải giữ IP nguồn (nền cho SrcIP của cảnh báo KB4) ----
t71_dnat() {
    need_var FW01_WAN_IP
    local code last src
    say "Gọi http://$FW01_WAN_IP/dvwa/login.php từ WSL (đi qua card VMnet8 của Windows -> FW01 -> WEB01)"
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "http://$FW01_WAN_IP/dvwa/login.php" || echo 000)
    [ "$code" = 200 ] || die "curl qua DNAT trả $code (000 là không tới được: xem luật ct status dnat của T7.3)"
    sleep 1
    last=$(ssh_lab web01 "grep 'dvwa/login.php' /var/log/apache2/access.log | tail -1")
    { echo "# T7.4 DNAT $(date -Is): curl từ WSL -> http://$FW01_WAN_IP/dvwa/login.php -> $code"; echo "$last"; } \
        | log_to T7.4-dnat-access-log
    src=${last%% *}
    [ "$src" != "$FW01_dmz" ] || die "access.log mang IP của FW01 ($FW01_dmz): có snat trên luồng DNAT"
    ok "access.log ghi IP nguồn $src (không phải $FW01_dmz của FW01), HTTP $code"
    say "Kali ở VMnet8 vào cùng đường này; IP nguồn của Kali sẽ hiện ở SrcIP của cảnh báo KB4 (Phase 8)"
}

# ---- V7.1, V7.2 ----
t71_check() {
    say "V7.1: năm máy của lab có client, label đúng (bỏ hàng client_id = server của điểm chốt 15)"
    local out h n
    out=$(vql "SELECT os_info.hostname AS Host, labels, os_info.system AS OS,
               timestamp(epoch=last_seen_at) AS LastSeen
               FROM clients() WHERE client_id != 'server' ORDER BY Host")
    echo "$out" | log_to V7.1-clients >/dev/null
    echo "$out" | sed 's/^/    /'
    for h in WIN-01 WIN-02 DC01 web01 db01; do
        grep -q "\"Host\":\"$h\"" <<<"$out" || die "clients() thiếu $h"
    done
    grep -q '"web01".*Linux-Web' <<<"$out" || die "web01 chưa có label Linux-Web"
    grep -q '"db01".*Linux-DB' <<<"$out" || die "db01 chưa có label Linux-DB"
    n=$(grep -c '"Host"' <<<"$out" || true)
    ok "Đủ năm máy (web01 -> Linux-Web, db01 -> Linux-DB); $((n - 5)) hàng còn lại là bản nhập offline collector của KB8 (T5.9), không phải client đang chạy"

    say "V7.2: DMZ không đi tới nơi khác trong mạng nội bộ"
    ssh_lab web01 "which nc; for t in '$IP_VR_SRV 8889' '$IP_DB01 22' '$IP_DC01 445' '$IP_WIN01 445'; do
            set -- \$t; printf '%s:%s -> ' \$1 \$2
            nc -zv -w 3 \$1 \$2 >/dev/null 2>&1 && echo 'MO (sai)' || echo 'chan/het thoi gian (dung)'
        done
        printf '%s:%s -> ' $IP_DB01 3306
        nc -zv -w 3 $IP_DB01 3306 >/dev/null 2>&1 && echo 'MO (dung, luat T7.3)' || echo 'CHAN (sai)'" \
        | log_to V7.2-dmz-egress | sed 's/^/    /'
    say "Dòng drop của FW01 mang IP WEB01 (10 dòng cuối)"
    ssh_fw01 "sudo journalctl -k --since '-5min' | grep 'SRC=$IP_WEB01' | tail -10" \
        | log_to V7.2-fw01-drop | sed 's/^/    /' || warn "Không thấy dòng drop nào mang SRC=$IP_WEB01"
}

case "$MODE" in
    clone)  t71_clone ;;
    db)     t71_db ;;
    fw)     t71_fw ;;
    web)    t71_web ;;
    dnat)   t71_dnat ;;
    client) t71_client ;;
    check)  t71_check ;;
    apt-open)  shift; apt_open "$@" ;;
    apt-close) apt_close ;;
    *) sed -n '2,15p' "$0"; exit 2 ;;
esac
