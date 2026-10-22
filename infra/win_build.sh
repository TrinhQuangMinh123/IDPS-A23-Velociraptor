#!/usr/bin/env bash
# Tạo máy Windows của lab từ WSL: DC01 (Windows Server 2022 Core) và WIN-01 (Win 10 Pro).
# Cài tự động bằng autounattend.xml trên ISO thứ hai; VMware Tools cài ở lần đăng nhập đầu, sau
# đó mọi lệnh chạy trong máy qua vmrun bằng tài khoản Administrator (mật khẩu WIN_PASS).
#   ./win_build.sh keys              sinh WIN_PASS (đủ độ phức tạp của AD) vào infra/build/secrets.env
#   ./win_build.sh iso dc01|win01    sinh <máy>-unattend.iso vào VM_ROOT_WIN\iso
#   ./win_build.sh create dc01|win01 tạo ổ, file .vmx (card ở segment của vùng), thêm vào thư viện
#   ./win_build.sh start dc01|win01  bật máy (hỏi người dùng trước), cài xong tự đăng nhập một lần
#   ./win_build.sh stop <máy>        tắt máy (shutdown trong Windows)
#   ./win_build.sh clone-win02       T0.6: tắt sẵn WIN-01, linked clone thành WIN-02, đổi tên + IP
#   ./win_build.sh wait <máy> [phút] chờ vmrun đăng nhập được bằng Administrator
#   ./win_build.sh ps <máy> <file.ps1> [tham số...]   chạy script PowerShell trong máy, in output
#   ./win_build.sh put <máy> <file trên WSL> <đường dẫn trong máy>
set -euo pipefail
. "$(dirname "$0")/lib.sh"

MODE="${1:-}"
SECRETS="$BUILD_DIR/secrets.env"
TOOLS_ISO_WIN="$VMWARE_BIN_WIN\\windows.iso"

# tên máy -> tên máy ảo, guestOS, CPU, RAM (MB), ISO cài, image, vùng, IP, DNS, MAC
win_def() {
    KEY=""
    case "$1" in
        dc01)  NAME=DC01;   GUEST=windows2019srvnext-64; CPU=2; RAM=1536; SRC=$ISO_WINSRV_WIN
               INDEX=1; ZONE=server; WIP=$IP_DC01;  WDNS=127.0.0.1; MAC=00:50:56:2A:32:01 ;;
        win01) NAME=WIN-01; GUEST=windows9-64;           CPU=2; RAM=2048; SRC=$ISO_WIN10_WIN
               INDEX=6; ZONE=user;   WIP=$IP_WIN01; WDNS=$IP_DC01; MAC=00:50:56:2A:32:02
               # khoá cài đặt chung của Microsoft cho Win 10 Pro: chỉ để chọn edition, không kích hoạt
               KEY=VK7JG-NPHTM-C97JM-9MPGT-3V66T ;;
        win02) NAME=WIN-02; GUEST=windows9-64; CPU=2; RAM=2048; ZONE=user; WIP=$IP_WIN02 ;;
        *) die "Máy '$1' chưa định nghĩa (dc01 | win01 | win02)" ;;
    esac
    local gw="FW01_$ZONE"; WGW=${!gw}
    VMX_WIN="$VM_ROOT_WIN\\$NAME\\$NAME.vmx"
    VMX="$VM_ROOT/$NAME/$NAME.vmx"
    UISO="$1-unattend.iso"
}

load_secrets() {
    # shellcheck disable=SC1090
    . "$SECRETS"
    [ -n "${WIN_PASS:-}" ] || die "Chưa có WIN_PASS, chạy ./win_build.sh keys"
    export GUEST_USER=Administrator GUEST_PASS="$WIN_PASS" GUEST_OS=windows
}

keys() {
    # shellcheck disable=SC1090
    . "$SECRETS"
    [ -n "${WIN_PASS:-}" ] && { ok "Đã có WIN_PASS trong $SECRETS"; return; }
    local p; p="$(openssl rand -base64 12 | tr -d '/+=' | cut -c1-12)#7Kq"
    ( umask 077; printf 'WIN_PASS=%q\n' "$p" >> "$SECRETS" )
    ok "Đã ghi WIN_PASS (hoa, thường, số, ký tự đặc biệt) vào $SECRETS"
}

iso() {
    load_secrets; win_def "$1"
    command -v xorriso >/dev/null || die "Không có xorriso: sudo apt install xorriso (đọc dòng Remove: trước khi gõ Y), kiểm bằng which xorriso"
    local w; w=$(mktemp -d); trap 'rm -rf "$w"' RETURN
    local keyxml=""
    [ -n "$KEY" ] && keyxml="<ProductKey><Key>$KEY</Key><WillShowUI>OnError</WillShowUI></ProductKey>"
    sed -e "s|@IMAGE_INDEX@|$INDEX|" -e "s|@PRODUCT_KEY@|$keyxml|" -e "s|@COMPUTER_NAME@|$NAME|" \
        -e "s|@LAB_USER@|$LAB_USER|g" -e "s|@WIN_PASS@|$WIN_PASS|g" \
        "$INFRA_DIR/vmware/win-autounattend.xml.tmpl" > "$w/autounattend.xml"
    cp "$INFRA_DIR/vmware/win-firstlogon.ps1" "$w/velolab-firstlogon.ps1"
    printf '$IP = "%s"\n$Prefix = %s\n$Gw = "%s"\n$Dns = "%s"\n' "$WIP" "$PREFIXLEN" "$WGW" "$WDNS" > "$w/velolab-params.ps1"
    mkdir -p "$VM_ROOT/iso"
    xorriso -as mkisofs -quiet -J -r -V VELOLAB_UNATTEND -o "$VM_ROOT/iso/$UISO" "$w"
    ok "$UISO: $(du -h "$VM_ROOT/iso/$UISO" | cut -f1) (chứa mật khẩu Windows, không chép ra ngoài lab)"
}

create() {
    win_def "$1"
    [ -f "$VM_ROOT/iso/$UISO" ] || die "Chưa có $UISO, chạy ./win_build.sh iso $1"
    [ -e "$VMX" ] && die "Đã có $VMX, không ghi đè. Xoá máy trong VMware trước nếu muốn tạo lại"
    local seg="SEG_$ZONE" pvn; pvn=$(seg_pvn "${!seg}")
    mkdir -p "$VM_ROOT/$NAME"
    "$VDISK" -c -s 60GB -a ide -t 0 "$VM_ROOT_WIN\\$NAME\\$NAME.vmdk" | tr -d '\r' | tail -1
    [ -f "$VM_ROOT/$NAME/$NAME.vmdk" ] || die "vmware-vdiskmanager không tạo được ổ"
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
sata0.present = "TRUE"
sata0:0.present = "TRUE"
sata0:0.fileName = "$NAME.vmdk"
sata0:1.present = "TRUE"
sata0:1.deviceType = "cdrom-image"
sata0:1.fileName = "$SRC"
sata0:1.startConnected = "TRUE"
sata0:2.present = "TRUE"
sata0:2.deviceType = "cdrom-image"
sata0:2.fileName = "$VM_ROOT_WIN\\iso\\$UISO"
sata0:2.startConnected = "TRUE"
sata0:3.present = "TRUE"
sata0:3.deviceType = "cdrom-image"
sata0:3.fileName = "$TOOLS_ISO_WIN"
sata0:3.startConnected = "TRUE"
bios.bootOrder = "hdd,cdrom"
ethernet0.present = "TRUE"
ethernet0.connectionType = "pvn"
ethernet0.pvnID = "$pvn"
ethernet0.virtualDev = "e1000e"
ethernet0.addressType = "static"
ethernet0.address = "$MAC"
ethernet0.startConnected = "TRUE"
tools.syncTime = "FALSE"
usb.present = "FALSE"
sound.present = "FALSE"
floppy0.present = "FALSE"
EOF
    ok "Đã tạo $VMX_WIN ($CPU vCPU, $RAM MB, card ở ${!seg}, IP sẽ đặt $WIP)"
    ( cd /mnt/c && "$VMWARE_EXE" "$VMX_WIN" >/dev/null 2>&1 & )
    say "Đã mở $NAME trong VMware (chưa bật)"
}

start() {
    win_def "$1"
    [ -f "$VMX" ] || die "Chưa có $VMX"
    "$VMRUN" -T ws list | tr -d '\r' | grep -qi "$NAME.vmx" && { ok "$NAME đang chạy"; return; }
    budget "$RAM"
    "$VMRUN" -T ws start "$VMX_WIN" gui | tr -d '\r'
    ok "Đã bật $NAME"
}

stop() {
    win_def "$1"
    "$VMRUN" -T ws list | tr -d '\r' | grep -qi "$NAME.vmx" || { ok "$NAME đã tắt"; return; }
    "$VMRUN" -T ws stop "$VMX_WIN" soft | tr -d '\r'
    ok "Đã tắt $NAME"
}

# T0.6: WIN-02 là linked clone của WIN-01 lúc đã có Sysmon, CHƯA join domain và chưa có client
# Velociraptor (không trùng tài khoản máy trong AD, không trùng writeback). WIN-01 phải tắt.
clone_win02() {
    load_secrets
    win_def win01; local src_win="$VMX_WIN" src_name=$NAME snap=sysmon-truoc-join
    win_def win02
    if [ ! -e "$VMX" ]; then
        "$VMRUN" -T ws list | tr -d '\r' | grep -qi "$src_name.vmx" && die "$src_name đang chạy, chạy ./win_build.sh stop win01"
        "$VMRUN" -T ws listSnapshots "$src_win" | tr -d '\r' | grep -qx "$snap" \
            || { "$VMRUN" -T ws snapshot "$src_win" "$snap" | tr -d '\r'; ok "Đã chụp snapshot '$snap' của $src_name"; }
        "$VMRUN" -T ws clone "$src_win" "$VMX_WIN" linked -snapshot="$snap" -cloneName="$NAME" | tr -d '\r'
        [ -f "$VMX" ] || die "vmrun clone không tạo được $VMX"
        # file .vmx mới, chưa mở trong VMware: đổi MAC, rút ba ổ CD cài đặt
        sed -i -E '/^(ethernet0\.address|sata0:[123]\.startConnected) /d' "$VMX"
        printf 'ethernet0.address = "00:50:56:2A:32:03"\nsata0:1.startConnected = "FALSE"\nsata0:2.startConnected = "FALSE"\nsata0:3.startConnected = "FALSE"\n' >> "$VMX"
        ok "Đã tạo $VMX_WIN (linked clone của $src_name)"
    else ok "Đã có $VMX_WIN"; fi
    start win02
    wait_guest "$VMX_WIN" 20
    # bản nhân bản còn tên và IP của WIN-01: đổi trước khi bật lại WIN-01
    ps win02 "$INFRA_DIR/remote/win/win_setip.ps1" "$WIP" "$PREFIXLEN" "$WGW" "$IP_DC01" "$NAME"
}

wait_win() {
    load_secrets; win_def "$1"
    wait_guest "$VMX_WIN" "${2:-60}"
    ok "vmrun đăng nhập được $NAME bằng Administrator"
}

put() {   # $1 máy, $2 file trên WSL, $3 đường dẫn trong máy
    load_secrets; win_def "$1"
    local stage="$VM_ROOT/$NAME/stage"; mkdir -p "$stage"
    [ "$(realpath "$(dirname "$2")")" = "$(realpath "$stage")" ] || cp "$2" "$stage/"
    vmrun_guest copyFileFromHostToGuest "$VMX_WIN" "$VM_ROOT_WIN\\$NAME\\stage\\$(basename "$2")" "$3"
}

# Chạy script PowerShell trong máy, ghi output (UTF-8) ra C:\Velolab\run\<tên>.out rồi chép về in ra.
# Mã thoát khác 0 thì vmrun báo lỗi và script này dừng sau khi in output.
ps() {
    load_secrets; win_def "$1"
    local vm="$1" src="$2"; shift 2
    local base; base=$(basename "$src" .ps1)
    local stage="$VM_ROOT/$NAME/stage"; mkdir -p "$stage"
    vmrun_guest createDirectoryInGuest "$VMX_WIN" 'C:\Velolab\run' >/dev/null 2>&1 || true
    # PowerShell 5 đọc file không BOM theo ANSI: chữ tiếng Việt trong chú thích thành “ ” và
    # PowerShell coi đó là dấu nháy, hỏng cú pháp. Thêm BOM UTF-8.
    { printf '\xEF\xBB\xBF'; sed 's/^\xEF\xBB\xBF//' "$src"; } > "$stage/$base.ps1"
    put "$vm" "$stage/$base.ps1" "C:\\Velolab\\run\\$base.ps1"
    local args="" a
    for a in "$@"; do args+=" '${a//\'/\'\'}'"; done
    # lệnh bọc nằm trong file riêng: vmrun ghép tham số thành một dòng lệnh, dễ hỏng dấu nháy
    cat > "$stage/_run_$base.ps1" <<EOF
\$ErrorActionPreference = 'Continue'
\$global:velofail = 0
& { try { & 'C:\\Velolab\\run\\$base.ps1'$args } catch { 'LOI: ' + (\$_ | Out-String); \$global:velofail = 1 } } *>&1 |
    Out-File -Encoding utf8 -Width 200 'C:\\Velolab\\run\\$base.out'
if (\$global:velofail) { exit 1 }
exit \$LASTEXITCODE
EOF
    put "$vm" "$stage/_run_$base.ps1" "C:\\Velolab\\run\\_run_$base.ps1"
    # bỏ output của lần chạy trước để không in nhầm khi lần này không chép về được
    rm -f "${stage:?}/$base.out"
    local rc=0
    vmrun_guest runProgramInGuest "$VMX_WIN" 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' \
        -NoProfile -ExecutionPolicy Bypass -File "C:\\Velolab\\run\\_run_$base.ps1" || rc=$?
    vmrun_guest copyFileFromGuestToHost "$VMX_WIN" "C:\\Velolab\\run\\$base.out" "$VM_ROOT_WIN\\$NAME\\stage\\$base.out" >/dev/null || true
    [ -f "$stage/$base.out" ] && sed 's/^\xEF\xBB\xBF//; s/\r$//' "$stage/$base.out"
    return $rc
}

NAME_ARG="${2:-}"
case "$MODE" in
    keys)   keys ;;
    iso)    iso "$NAME_ARG" ;;
    create) create "$NAME_ARG" ;;
    start)  start "$NAME_ARG" ;;
    stop)   stop "$NAME_ARG" ;;
    clone-win02) clone_win02 ;;
    wait)   wait_win "$NAME_ARG" "${3:-60}" ;;
    put)    put "$NAME_ARG" "$3" "$4" ;;
    ps)     shift; ps "$@" ;;
    *) sed -n '2,14p' "$0"; exit 2 ;;
esac
