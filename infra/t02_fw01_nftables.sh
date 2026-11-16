#!/usr/bin/env bash
# T0.2 - FW01: IP bốn vùng trong, bật forward, nftables theo luồng đợt 1, log gói bị drop.
# Chạy trên WSL sau ./t01_vmware_check.sh, SSH thẳng tới card WAN của FW01 (FW01_USER@FW01_WAN_IP):
#   ./t02_fw01_nftables.sh detect   đọc tên card của FW01 theo MAC và IP nguồn SSH mà FW01 thấy,
#                                   lưu infra/build/t02/ifaces.env
#   ./t02_fw01_nftables.sh render [đợt]  sinh nftables.conf, interfaces-velolab từ lab.env + ifaces.env
#                                   (có thể đặt sẵn IF_wan=... ADMIN_IP=... để render không cần SSH)
#   ./t02_fw01_nftables.sh apply [đợt]   detect + render + đẩy lên + áp (sudo trên FW01) + xác nhận
#                                   bằng một kết nối SSH mới; lưu output vào evidence/KB0/
# đợt = 1 (mặc định, phần Windows) hoặc 7 (T7.3: thêm DNAT WAN:80 -> WEB01, DMZ -> DB01:3306,
# DMZ -> VR-SRV:8000). Đợt cũng đặt được bằng biến môi trường PHASE.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

MODE="${1:-}"
PHASE="${2:-${PHASE:-1}}"
case "$PHASE" in 1|7) ;; *) die "Đợt '$PHASE' không có (1 hoặc 7)" ;; esac
OUT="$BUILD_DIR/t02"
IFACES="$OUT/ifaces.env"
RDIR="velolab-t02"

load_vmware_env() {
    [ -f "$VMWARE_ENV" ] || die "Chưa có $VMWARE_ENV, chạy ./t01_vmware_check.sh trước"
    # shellcheck disable=SC1090
    . "$VMWARE_ENV"
}

detect() {
    need_var FW01_USER FW01_WAN_IP
    load_vmware_env
    mkdir -p "$OUT"
    write_remote_env "$OUT/remote.env"
    say "Đọc tên card trên FW01 ($(FW01_TARGET))"
    ssh_fw01 "rm -rf ~/$RDIR && mkdir -p ~/$RDIR"
    scp_fw01 "$OUT/remote.env" "$INFRA_DIR/remote/t02_on_fw01.sh" "$(FW01_TARGET):$RDIR/"
    local res admin
    if ! res=$(ssh_fw01 "bash ~/$RDIR/t02_on_fw01.sh detect"); then
        echo "$res"
        die "FW01 thiếu card theo MAC ở trên. Chạy lại ./t01_vmware_check.sh, rồi khởi động lại FW01 nếu vừa thêm card"
    fi
    admin=$(sed -n 's/^ADMIN_IP=//p' <<<"$res")
    # IP nguồn phải là Windows trên VMnet8; khác thì luật SSH sẽ khoá chính phiên quản trị
    [ "$admin" = "$HOST_WAN_IP" ] \
        || die "FW01 thấy SSH đến từ '$admin', không phải $HOST_WAN_IP (Windows trên $WAN_VNET). WSL có đang ở chế độ mirrored không? Chưa áp gì"
    grep -E '^(IF_|ADMIN_IP=)' <<<"$res" > "$IFACES"
    ok "Tên card và IP quản trị:"; sed 's/^/    /' "$IFACES"
}

render() {
    mkdir -p "$OUT"
    local z v
    # tên card lấy từ biến môi trường nếu có, không thì từ ifaces.env của lần detect gần nhất
    if [ -z "${IF_wan:-}" ]; then
        [ -f "$IFACES" ] || die "Chưa có $IFACES, chạy detect trước (hoặc đặt IF_wan=... ADMIN_IP=...)"
        # shellcheck disable=SC1090
        . "$IFACES"
    fi
    need_var IF_wan IF_user IF_server IF_dmz IF_soc ADMIN_IP

    local args=()
    for v in IF_wan IF_user IF_server IF_dmz IF_soc ADMIN_IP NET_user NET_server NET_dmz NET_soc \
             IP_DC01 IP_DB01 IP_WEB01 IP_VR_SRV IP_WAZUH LOG_PREFIX_FWD LOG_PREFIX_IN; do
        args+=(-e "s|@$v@|${!v}|g")
    done
    # Dòng của đợt 2 mang @P7@: đợt 1 render thành chú thích, đợt 7 render thành luật thật.
    case "$PHASE" in 7) args+=(-e 's|@P7@||g') ;; *) args+=(-e 's|@P7@|# |g') ;; esac
    sed "${args[@]}" "$INFRA_DIR/fw01/nftables.conf.tmpl" > "$OUT/nftables.conf"
    if grep -n '@[A-Za-z_0-9]*@' "$OUT/nftables.conf"; then die "Còn placeholder chưa thay ở trên"; fi

    {
        echo "# FW01 - IP bốn card vùng trong (T0.2). Sinh từ infra/lab.env, tên card tìm theo MAC."
        echo "# Card WAN ($IF_wan) giữ cấu hình DHCP của bộ cài trên $WAN_VNET."
        for z in $ZONES_IN; do
            local ifn="IF_$z" ip="FW01_$z"
            printf '\nauto %s\niface %s inet static\n    address %s/%s\n' \
                "${!ifn}" "${!ifn}" "${!ip}" "$PREFIXLEN"
        done
    } > "$OUT/interfaces-velolab"

    cp "$INFRA_DIR/remote/t02_on_fw01.sh" "$OUT/"
    ok "Đã sinh $OUT/nftables.conf (đợt $PHASE) và $OUT/interfaces-velolab"
}

apply() {
    detect
    render
    mkdir -p "$EVIDENCE_DIR"
    local stamp log task
    stamp=$(date +%Y%m%d-%H%M%S)
    case "$PHASE" in 7) task=T7.3 ;; *) task=T0.2 ;; esac
    log="$EVIDENCE_DIR/$task-apply-$stamp.txt"

    scp_fw01 "$OUT/remote.env" "$OUT/t02_on_fw01.sh" "$OUT/nftables.conf" "$OUT/interfaces-velolab" \
        "$(FW01_TARGET):$RDIR/"
    say "Áp trên FW01 (sudo sẽ hỏi mật khẩu của $FW01_USER)"
    ssh_fw01 -t "sudo bash ~/$RDIR/t02_on_fw01.sh apply" | tee "$log" || die "Áp lỗi, xem $log"

    say "Thử một kết nối SSH mới tới FW01 qua luật vừa áp"
    if ssh_fw01_fresh "touch /var/tmp/velolab-nft-ok && echo xac-nhan-ok"; then
        ok "Đã xác nhận, FW01 giữ luật mới (timer sẽ thấy file xác nhận và không rollback)"
    else
        die "Không SSH lại được. FW01 sẽ tự trả luật cũ sau 90 giây; xem lại luật input cho $ADMIN_IP"
    fi
    cp "$OUT/nftables.conf" "$EVIDENCE_DIR/$task-nftables.conf"
    ok "Đã lưu $log và $EVIDENCE_DIR/$task-nftables.conf"
    say "Đợi quá 90 giây rồi kiểm luật còn: ssh $(FW01_TARGET) 'sudo nft list chain inet velolab forward'"
}

case "$MODE" in
    detect) detect ;;
    render) render ;;
    apply)  apply ;;
    *) sed -n '2,12p' "$0"; exit 2 ;;
esac
