#!/usr/bin/env bash
# Chạy trên FW01 (do t02_fw01_nftables.sh đẩy lên). Không sửa tay ở đây, sửa infra/lab.env.
#   bash t02_on_fw01.sh detect        in tên card theo MAC và IP nguồn của phiên SSH (không cần sudo)
#   sudo bash t02_on_fw01.sh apply    cấu hình IP vùng trong, bật forward, áp nftables
#                                     kèm hẹn giờ tự trả luật cũ sau 90 giây nếu chưa xác nhận
set -uo pipefail
cd "$(dirname "$0")"
. ./remote.env

MODE="${1:-detect}"
STATE=/root/velolab-t02
OKFILE=/var/tmp/velolab-nft-ok
ROLLBACK_SEC=90

iface_of_mac() {
    ip -o link | awk -v m="$1" 'tolower($0) ~ "link/ether " tolower(m) {sub(":$","",$2); sub("@.*","",$2); print $2}'
}

detect() {
    local z mac ifn rc=0
    for z in $ZONES; do
        mac="MAC_$z"; mac="${!mac}"
        ifn=$(iface_of_mac "$mac")
        if [ -n "$ifn" ]; then echo "IF_$z=$ifn"
        else echo "MISSING_$z=$mac"; rc=1; fi
    done
    # IP nguồn mà FW01 thấy ở phiên SSH này; luật input chỉ mở SSH cho đúng IP đó
    echo "ADMIN_IP=${SSH_CLIENT:+${SSH_CLIENT%% *}}"
    return $rc
}

die() { echo "[x] $*"; exit 1; }

apply() {
    [ "$(id -u)" = 0 ] || die "Cần chạy bằng sudo"
    command -v nft >/dev/null || die "Không có nft. Cài gói nftables (sudo apt install nftables, đọc dòng Remove: trước khi gõ Y), kiểm bằng: which nft"
    command -v ifup >/dev/null || die "Không có ifup (gói ifupdown). FW01 đang dùng trình quản lý mạng khác, cấu hình IP vùng trong bằng tay rồi chạy lại"
    command -v systemd-run >/dev/null || die "Không có systemd-run"

    local found
    found=$(detect) || die "Thiếu card theo MAC: $(echo "$found" | grep MISSING_ | tr '\n' ' ')"
    eval "$found"
    # Card WAN phải đang mang IP ghi trong lab.env, vì phiên SSH này đi qua nó
    ip -4 -o addr show dev "$IF_wan" | grep -qw "$FW01_WAN_IP" \
        || die "Card WAN $IF_wan không mang $FW01_WAN_IP. Kiểm: ip -4 a, rồi sửa FW01_WAN_IP trong lab.env"

    # File render trên WSL phải khớp tên card thật của máy này
    local z ifn
    for z in $ZONES; do
        ifn="IF_$z"; ifn="${!ifn}"
        grep -q "= \"$ifn\"" nftables.conf || die "nftables.conf không có card $ifn ($z); chạy lại t02 từ bước detect"
    done

    mkdir -p "$STATE"

    # 1. IP tĩnh cho bốn card vùng trong (ifupdown); card WAN giữ nguyên cấu hình DHCP của bộ cài
    grep -Eq '^\s*source(-directory)?\s+/etc/network/interfaces\.d' /etc/network/interfaces \
        || echo 'source /etc/network/interfaces.d/*' >> /etc/network/interfaces
    install -m 0644 interfaces-velolab /etc/network/interfaces.d/velolab
    for z in $ZONES; do
        [ "$z" = wan ] && continue
        ifn="IF_$z"; ifn="${!ifn}"
        ifdown "$ifn" >/dev/null 2>&1; ifup "$ifn" || die "ifup $ifn lỗi"
    done
    echo "[ok] IP vùng trong:"; ip -4 -br addr

    # 2. Bật chuyển tiếp gói
    printf 'net.ipv4.ip_forward = 1\n' > /etc/sysctl.d/90-velolab.conf
    sysctl -q -p /etc/sysctl.d/90-velolab.conf
    echo "[ok] $(sysctl net.ipv4.ip_forward)"

    # 3. nftables: kiểm cú pháp, lưu trạng thái cũ, hẹn giờ rollback, áp luật mới
    nft -c -f nftables.conf || die "nft -c báo lỗi cú pháp, chưa áp gì"
    nft list ruleset > "$STATE/ruleset-before.nft"
    rm -f "$STATE/nftables.conf.before"
    [ -f /etc/nftables.conf ] && cp /etc/nftables.conf "$STATE/nftables.conf.before"
    local was_enabled=no
    systemctl is-enabled --quiet nftables 2>/dev/null && was_enabled=yes
    cat > "$STATE/rollback.sh" <<EOF
#!/bin/sh
if [ -e $OKFILE ]; then rm -f $OKFILE; logger -t velolab "nft: đã xác nhận, giữ luật mới"; exit 0; fi
nft flush ruleset
nft -f $STATE/ruleset-before.nft
# trả cả file và trạng thái enable, để khởi động lại không nạp luật chưa xác nhận
if [ -f $STATE/nftables.conf.before ]; then cp $STATE/nftables.conf.before /etc/nftables.conf
else rm -f /etc/nftables.conf; fi
[ "$was_enabled" = yes ] || systemctl disable --quiet nftables
logger -t velolab "nft: không có xác nhận sau ${ROLLBACK_SEC}s, đã trả luật cũ"
EOF
    rm -f "$OKFILE"
    systemctl stop velolab-nft-rollback.timer velolab-nft-rollback.service >/dev/null 2>&1
    systemctl reset-failed velolab-nft-rollback.service >/dev/null 2>&1
    systemd-run --quiet --unit=velolab-nft-rollback --on-active="$ROLLBACK_SEC" /bin/sh "$STATE/rollback.sh" \
        || die "Không hẹn được giờ rollback, chưa áp luật"
    install -m 0755 nftables.conf /etc/nftables.conf
    nft -f /etc/nftables.conf || die "nft -f lỗi (timer vẫn sẽ trả luật cũ)"
    systemctl enable --quiet nftables
    echo "[ok] Đã áp luật mới. Tự trả luật cũ sau ${ROLLBACK_SEC}s nếu không có kết nối SSH mới xác nhận."
    echo "[*] nftables: enabled=$(systemctl is-enabled nftables)"
    echo "[*] sudo nft list ruleset"
    nft list ruleset
}

case "$MODE" in
    detect) detect ;;
    apply)  apply ;;
    *) echo "Dùng: $0 detect|apply"; exit 2 ;;
esac
