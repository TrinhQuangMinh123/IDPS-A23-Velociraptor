#!/usr/bin/env bash
# Tạo máy ảo VMware cho lab từ WSL: FW01 (Debian 13) và máy gốc Ubuntu 24.04 (velolab-ubuntu-base).
# Hai máy cài tự động từ ISO đã nhét sẵn file trả lời, không cần bấm gì trong bộ cài.
#   ./vm_build.sh keys            tạo khoá SSH của lab và mật khẩu ngẫu nhiên (infra/build/secrets.env)
#   ./vm_build.sh iso             sinh fw01-auto.iso, ubuntu-base-auto.iso vào VM_ROOT_WIN\iso
#   ./vm_build.sh create fw01|base   tạo thư mục, ổ đĩa, file .vmx và thêm vào thư viện VMware
#                                    (chỉ mở máy trong VMware, KHÔNG bật)
#   ./vm_build.sh start fw01|base|vr-srv|web01|db01
#                                    bật một máy đã có, qua budget() (hỏi người dùng trước)
#   ./vm_build.sh state             máy nào của lab đang chạy
#   ./vm_build.sh dns vr-srv|web01|db01
#                                   đặt lại nameserver của clone theo WAN_GW của T0.1 (khi VMware
#                                   đổi dải NAT VMnet8), rồi kiểm phân giải tên
#   ./vm_build.sh fw01-nics         sau khi FW01 cài xong: gắn 4 card LAN segment, rút ISO, chạy T0.1
#   ./vm_build.sh clone vr-srv|web01|db01|wazuh
#                                   linked clone từ máy gốc (máy gốc phải tắt), card vào segment
#                                   của vùng, bật máy (hỏi người dùng trước), đặt tên + IP tĩnh
#                                   qua VMware Tools, rồi SSH qua FW01 để kiểm
set -euo pipefail
. "$(dirname "$0")/lib.sh"
# WAN_GW (DNS của VMnet8) do T0.1 ghi
[ -f "$VMWARE_ENV" ] && . "$VMWARE_ENV"

MODE="${1:-}"
SECRETS="$BUILD_DIR/secrets.env"

# tên máy -> tên hiển thị, hệ điều hành, CPU, RAM (MB), ổ tối đa, ISO tự cài
vm_def() {
    case "$1" in
        fw01) NAME=FW01;                GUEST=debian12-64; CPU=1; RAM=1024; DISK=10GB; ISO=fw01-auto.iso ;;
        base) NAME=velolab-ubuntu-base; GUEST=ubuntu-64;   CPU=2; RAM=2048; DISK=60GB; ISO=ubuntu-base-auto.iso ;;
        *) die "Máy '$1' chưa định nghĩa (fw01 | base)" ;;
    esac
    VMX_WIN="$VM_ROOT_WIN\\$NAME\\$NAME.vmx"
    VMX="$VM_ROOT/$NAME/$NAME.vmx"
}

keys() {
    mkdir -p "$BUILD_DIR"
    if [ ! -f "$LAB_KEY" ]; then
        ssh-keygen -q -t ed25519 -N '' -C "velolab@wsl" -f "$LAB_KEY"
        ok "Đã tạo khoá $LAB_KEY"
    else ok "Đã có khoá $LAB_KEY"; fi
    if [ ! -f "$SECRETS" ]; then
        local pass; pass=$(openssl rand -base64 18 | tr -d '/+=' | cut -c1-16)
        ( umask 077; printf 'LAB_PASS=%q\nPASS_HASH=%q\n' "$pass" "$(openssl passwd -6 "$pass")" > "$SECRETS" )
        ok "Đã ghi mật khẩu của user $LAB_USER vào $SECRETS (quyền 600)"
    else ok "Đã có $SECRETS"; fi
}

load_secrets() {
    [ -f "$SECRETS" ] && [ -f "$LAB_KEY.pub" ] || die "Chưa có khoá hoặc mật khẩu, chạy ./vm_build.sh keys"
    # shellcheck disable=SC1090
    . "$SECRETS"
    PUBKEY=$(cat "$LAB_KEY.pub")
}

fill() {   # template -> stdout, thay @LAB_USER@ @PASS_HASH@ @PUBKEY@
    sed -e "s|@LAB_USER@|$LAB_USER|g" -e "s|@PASS_HASH@|$PASS_HASH|g" -e "s|@PUBKEY@|$PUBKEY|g" "$1"
}

iso() {
    load_secrets
    command -v xorriso >/dev/null || die "Không có xorriso: sudo apt install xorriso (đọc dòng Remove: trước khi gõ Y), kiểm bằng which xorriso"
    local w; w=$(mktemp -d); trap 'rm -rf "$w"' RETURN
    mkdir -p "$VM_ROOT/iso"
    local deb ubu; deb=$(wslpath -u "$ISO_DEBIAN_WIN"); ubu=$(wslpath -u "$ISO_UBUNTU_WIN")

    say "FW01: nhét preseed vào initrd của $(basename "$deb")"
    fill "$INFRA_DIR/vmware/fw01-preseed.cfg.tmpl" > "$w/preseed.cfg"
    xorriso -osirrox on -indev "$deb" -extract /install.amd/initrd.gz "$w/initrd.gz" 2>/dev/null
    chmod u+w "$w/initrd.gz"; gunzip "$w/initrd.gz"
    ( cd "$w" && echo preseed.cfg | cpio -H newc -o -A -F initrd 2>/dev/null )
    gzip -9 "$w/initrd"
    # BIOS (isolinux) và UEFI (grub) đều vào thẳng mục cài tự động
    cat > "$w/isolinux.cfg" <<'EOF'
default auto
prompt 0
timeout 1
label auto
  kernel /install.amd/vmlinuz
  append auto=true priority=critical vga=788 initrd=/install.amd/initrd.gz --- quiet
EOF
    cat > "$w/grub-deb.cfg" <<'EOF'
set timeout=1
menuentry 'Velolab auto install' {
    linux  /install.amd/vmlinuz auto=true priority=critical vga=788 --- quiet
    initrd /install.amd/initrd.gz
}
EOF
    rm -f "$VM_ROOT/iso/fw01-auto.iso"
    xorriso -indev "$deb" -outdev "$VM_ROOT/iso/fw01-auto.iso" \
        -map "$w/initrd.gz" /install.amd/initrd.gz -map "$w/isolinux.cfg" /isolinux/isolinux.cfg \
        -map "$w/grub-deb.cfg" /boot/grub/grub.cfg -boot_image any replay 2>&1 | grep -iE 'error|FAILURE' && die "xorriso lỗi (FW01)"
    ok "fw01-auto.iso: $(du -h "$VM_ROOT/iso/fw01-auto.iso" | cut -f1)"

    say "Máy gốc Ubuntu: thêm /nocloud/user-data vào $(basename "$ubu") (ISO lớn, mất vài phút)"
    fill "$INFRA_DIR/vmware/ubuntu-user-data.tmpl" > "$w/user-data"
    : > "$w/meta-data"
    cat > "$w/grub-ubu.cfg" <<'EOF'
set timeout=1
menuentry "Velolab autoinstall" {
	set gfxpayload=keep
	linux	/casper/vmlinuz autoinstall 'ds=nocloud;s=/cdrom/nocloud/' ---
	initrd	/casper/initrd
}
EOF
    rm -f "$VM_ROOT/iso/ubuntu-base-auto.iso"
    xorriso -indev "$ubu" -outdev "$VM_ROOT/iso/ubuntu-base-auto.iso" \
        -map "$w/user-data" /nocloud/user-data -map "$w/meta-data" /nocloud/meta-data \
        -map "$w/grub-ubu.cfg" /boot/grub/grub.cfg -boot_image any replay 2>&1 | grep -iE 'error|FAILURE' && die "xorriso lỗi (Ubuntu)"
    ok "ubuntu-base-auto.iso: $(du -h "$VM_ROOT/iso/ubuntu-base-auto.iso" | cut -f1)"
}

write_vmx() {   # card mạng: chỉ một card NAT lúc cài, MAC tĩnh để biết trước tên card
    local mac=$1
    cat > "$VMX" <<EOF
.encoding = "UTF-8"
config.version = "8"
virtualHW.version = "21"
displayName = "$NAME"
guestOS = "$GUEST"
firmware = "bios"
numvcpus = "$CPU"
memsize = "$RAM"
pciBridge0.present = "TRUE"
pciBridge4.present = "TRUE"
pciBridge4.virtualDev = "pcieRootPort"
pciBridge4.functions = "8"
pciBridge5.present = "TRUE"
pciBridge5.virtualDev = "pcieRootPort"
pciBridge5.functions = "8"
pciBridge6.present = "TRUE"
pciBridge6.virtualDev = "pcieRootPort"
pciBridge6.functions = "8"
pciBridge7.present = "TRUE"
pciBridge7.virtualDev = "pcieRootPort"
pciBridge7.functions = "8"
vmci0.present = "TRUE"
hpet0.present = "TRUE"
scsi0.present = "TRUE"
scsi0.virtualDev = "lsilogic"
scsi0:0.present = "TRUE"
scsi0:0.fileName = "$NAME.vmdk"
sata0.present = "TRUE"
sata0:1.present = "TRUE"
sata0:1.deviceType = "cdrom-image"
sata0:1.fileName = "$VM_ROOT_WIN\\iso\\$ISO"
sata0:1.startConnected = "TRUE"
ethernet0.present = "TRUE"
ethernet0.connectionType = "nat"
ethernet0.virtualDev = "e1000"
ethernet0.addressType = "static"
ethernet0.address = "$mac"
ethernet0.pciSlotNumber = "32"
ethernet0.startConnected = "TRUE"
tools.syncTime = "FALSE"
usb.present = "FALSE"
sound.present = "FALSE"
floppy0.present = "FALSE"
EOF
}

create() {
    vm_def "$1"
    [ -f "$VM_ROOT/iso/$ISO" ] || die "Chưa có $VM_ROOT/iso/$ISO, chạy ./vm_build.sh iso"
    [ -e "$VMX" ] && die "Đã có $VMX, không ghi đè. Xoá máy trong VMware trước nếu muốn tạo lại"
    mkdir -p "$VM_ROOT/$NAME"
    # ổ mỏng một file (-t 0), chỉ chiếm chỗ theo dữ liệu thật
    "$VDISK" -c -s "$DISK" -a lsilogic -t 0 "$VM_ROOT_WIN\\$NAME\\$NAME.vmdk" | tr -d '\r' | tail -1
    [ -f "$VM_ROOT/$NAME/$NAME.vmdk" ] || die "vmware-vdiskmanager không tạo được ổ"
    case "$1" in fw01) write_vmx "00:50:56:2A:30:01" ;; base) write_vmx "00:50:56:2A:31:01" ;; esac
    ok "Đã tạo $VMX_WIN ($CPU vCPU, $RAM MB RAM, ổ tối đa $DISK, ISO $ISO)"
    # mở trong VMware để máy vào thư viện; không có -x nên máy không bật
    ( cd /mnt/c && "$VMWARE_EXE" "$VMX_WIN" >/dev/null 2>&1 & )
    say "Đã mở $NAME trong VMware (chưa bật). Kiểm: máy hiện trong thư viện bên trái"
}

start() {
    case "${1:-}" in
        fw01|base) vm_def "$1" ;;
        *) clone_def "$1" ;;
    esac
    [ -f "$VMX" ] || die "Chưa có $VMX, chạy ./vm_build.sh create $1 (hoặc clone $1)"
    "$VMRUN" -T ws list | tr -d '\r' | grep -qi "$NAME.vmx" && { ok "$NAME đang chạy"; return; }
    budget "$RAM"
    "$VMRUN" -T ws start "$VMX_WIN" gui | tr -d '\r'
    ok "Đã bật $NAME ($RAM MB). Máy chưa cài xong thì bộ cài tự chạy và tự tắt máy khi xong"
}

state() {
    "$VMRUN" -T ws list | tr -d '\r'
}

# tên clone -> tên máy ảo, vùng, IP, MAC, CPU, RAM (MB)
clone_def() {
    case "$1" in
        vr-srv) NAME=VR-SRV; ZONE=soc;    CIP=$IP_VR_SRV; MAC=00:50:56:2A:31:10; CPU=2; RAM=2048 ;;
        web01)  NAME=WEB01;  ZONE=dmz;    CIP=$IP_WEB01;  MAC=00:50:56:2A:31:11; CPU=1; RAM=1536 ;;
        db01)   NAME=DB01;   ZONE=server; CIP=$IP_DB01;   MAC=00:50:56:2A:31:12; CPU=1; RAM=1536 ;;
        wazuh)  NAME=WAZUH;  ZONE=soc;    CIP=$IP_WAZUH;  MAC=00:50:56:2A:31:13; CPU=4; RAM=8192 ;;
        *) die "Clone '$1' chưa định nghĩa (vr-srv | web01 | db01 | wazuh)" ;;
    esac
    HOST=$1
    VMX_WIN="$VM_ROOT_WIN\\$NAME\\$NAME.vmx"
    VMX="$VM_ROOT/$NAME/$NAME.vmx"
}

clone() {
    load_secrets
    clone_def "$1"
    local base_win="$VM_ROOT_WIN\\velolab-ubuntu-base\\velolab-ubuntu-base.vmx" snap=installed
    local seg="SEG_$ZONE" gw="FW01_$ZONE" pvn
    pvn=$(seg_pvn "${!seg}")
    if [ ! -e "$VMX" ]; then
        "$VMRUN" -T ws list | tr -d '\r' | grep -qi 'velolab-ubuntu-base.vmx' && die "Máy gốc đang chạy, tắt trước khi clone"
        "$VMRUN" -T ws listSnapshots "$base_win" | tr -d '\r' | grep -qx "$snap" \
            || { "$VMRUN" -T ws snapshot "$base_win" "$snap" | tr -d '\r'; ok "Đã chụp snapshot '$snap' của máy gốc"; }
        "$VMRUN" -T ws clone "$base_win" "$VMX_WIN" linked -snapshot="$snap" -cloneName="$NAME" | tr -d '\r'
        [ -f "$VMX" ] || die "vmrun clone không tạo được $VMX"
        # file .vmx mới, chưa mở trong VMware nên sửa trực tiếp được
        sed -i -E '/^(ethernet0\.(connectionType|address|pvnID)|sata0:1\.startConnected|numvcpus|memsize) /d' "$VMX"
        cat >> "$VMX" <<EOF
ethernet0.connectionType = "pvn"
ethernet0.pvnID = "$pvn"
ethernet0.address = "$MAC"
sata0:1.startConnected = "FALSE"
numvcpus = "$CPU"
memsize = "$RAM"
EOF
        ok "Đã tạo $VMX_WIN (linked clone, card ở ${!seg}, $CPU vCPU, $RAM MB)"
    else ok "Đã có $VMX_WIN, bỏ qua bước clone"; fi

    if ! "$VMRUN" -T ws list | tr -d '\r' | grep -qi "$NAME.vmx"; then
        budget "$RAM"
        "$VMRUN" -T ws start "$VMX_WIN" gui | tr -d '\r'
    fi
    GUEST_OS=linux wait_guest "$VMX_WIN"
    cp "$INFRA_DIR/remote/clone_net.sh" "$VM_ROOT/$NAME/clone_net.sh"
    vmrun_guest copyFileFromHostToGuest "$VMX_WIN" "$VM_ROOT_WIN\\$NAME\\clone_net.sh" /tmp/clone_net.sh
    vmrun_guest runProgramInGuest "$VMX_WIN" /usr/bin/sudo /bin/bash /tmp/clone_net.sh \
        "$HOST" "$CIP/$PREFIXLEN" "${!gw}" "$WAN_GW"
    ssh-keygen -q -f "$BUILD_DIR/known_hosts" -R "$CIP" >/dev/null 2>&1 || true
    ssh_lab "$HOST" 'hostname; ip -4 -br a show ens32; ip route show default' \
        || die "Không SSH được $HOST qua FW01; xem console máy trong VMware"
    ok "$NAME sẵn sàng: ssh -F infra/build/ssh_config $HOST"
}

# Đặt lại DNS của một clone Linux theo WAN_GW hiện tại (T0.1 ghi vào vmware.env). Dùng khi VMware
# đổi dải NAT của VMnet8: netplan trên máy còn trỏ cổng NAT cũ nên mọi thứ cần phân giải tên
# (webhook Discord, apt) đều chết mà IP tĩnh vẫn ping được.
dns() {
    clone_def "$1"
    need_var WAN_GW
    local f=/etc/netplan/60-velolab.yaml
    say "$NAME: đặt nameserver = $WAN_GW trong $f"
    ssh_lab "$HOST" "sudo bash -s" <<EOF
set -e
grep -q 'nameservers' $f || { echo "KHONG thay dong nameservers trong $f"; exit 1; }
sed -i 's|nameservers: {addresses: \[[^]]*\]}|nameservers: {addresses: [$WAN_GW]}|' $f
grep nameservers $f
netplan apply
sleep 2
resolvectl status | grep -i 'Current DNS Server' || true
EOF
    ssh_lab "$HOST" "getent hosts discord.com >/dev/null && echo 'phan giai discord.com: OK' || echo 'phan giai discord.com: HONG'"
}
vmcli_set() { ( cd /mnt/c && "$VMBIN/vmcli.exe" "$VMX_WIN" ConfigParams SetEntry "$1" "$2" ) | tr -d '\r'; }

# Sau khi FW01 cài xong và tự tắt: gắn bốn card LAN segment (MAC tĩnh, khe PCI cố định để tên
# card trong Debian không đổi), rút ISO cài đặt. LAN segment phải tạo trước trên giao diện VMware.
fw01_nics() {
    vm_def fw01
    "$VMRUN" -T ws list | tr -d '\r' | grep -qi "$NAME.vmx" && die "$NAME đang chạy; đợi bộ cài tự tắt máy"
    local id z i=1
    for z in $ZONES_IN; do
        local s="SEG_$z"; s=${!s}
        id=$(seg_pvn "$s")
        vmcli_set "ethernet$i.present" TRUE
        vmcli_set "ethernet$i.connectionType" pvn
        vmcli_set "ethernet$i.pvnID" "$id"
        vmcli_set "ethernet$i.virtualDev" e1000
        vmcli_set "ethernet$i.addressType" static
        vmcli_set "ethernet$i.address" "00:50:56:2A:30:0$((i+1))"
        vmcli_set "ethernet$i.pciSlotNumber" "$((32+i))"
        vmcli_set "ethernet$i.startConnected" TRUE
        ok "ethernet$i -> $s ($id)"
        i=$((i+1))
    done
    vmcli_set "sata0:1.startConnected" FALSE
    ok "Đã rút ISO cài đặt khỏi $NAME"
    "$INFRA_DIR/t01_vmware_check.sh"
}

case "$MODE" in
    keys)   keys ;;
    iso)    iso ;;
    create) create "${2:-}" ;;
    start)  start "${2:-}" ;;
    state)  state ;;
    fw01-nics) fw01_nics ;;
    clone)  clone "${2:-}" ;;
    dns)    dns "${2:-}" ;;
    *) sed -n '2,16p' "$0"; exit 2 ;;
esac
