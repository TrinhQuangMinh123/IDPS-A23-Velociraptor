#!/usr/bin/env bash
# T0.1 - Kiểm mạng VMware của lab: WAN = VMnet8 (NAT), bốn vùng trong = LAN segment, FW01 có
# đúng một card ở mỗi mạng. Chạy trên WSL, chỉ đọc file cấu hình VMware của Windows, không đổi gì:
#   ./t01_vmware_check.sh          in bảng card của FW01 và các máy lab, lưu vào evidence/KB0/
# Kết quả (dải VMnet8, MAC từng card FW01) ghi vào infra/build/t01/vmware.env cho T0.2 dùng.
# Tạo LAN segment và gắn card thì làm trên giao diện VMware (xem T0.1 trong docs/tasks.md).
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$BUILD_DIR/t01"
FAIL=0
bad() { printf '\033[1;31m[x]\033[0m %s\n' "$*"; FAIL=1; }

# ---- nơi VMware lưu cấu hình (đặt sẵn VMW_APPDATA, VMW_PROGRAMDATA để test) ----
if [ -z "${VMW_APPDATA:-}" ]; then
    appdata=$(cmd.exe /c 'echo %APPDATA%' 2>/dev/null | tr -d '\r') || true
    [ -n "$appdata" ] || die "Không đọc được %APPDATA% của Windows (cmd.exe không chạy được từ WSL?)"
    VMW_APPDATA="$(wslpath -u "$appdata")/VMware"
fi
VMW_PROGRAMDATA="${VMW_PROGRAMDATA:-/mnt/c/ProgramData/VMware}"
INVENTORY="$VMW_APPDATA/inventory.vmls"
PREFS="$VMW_APPDATA/preferences.ini"
NATCONF="$VMW_PROGRAMDATA/vmnetnat.conf"
for f in "$INVENTORY" "$PREFS" "$NATCONF"; do
    [ -r "$f" ] || die "Không đọc được $f (VMware Workstation chưa cài, hoặc chưa mở lần nào)"
done

# giá trị của khoá trong file dạng  key = "value"  (vmx, vmls, preferences.ini)
kv() { awk -v k="$2" 'BEGIN{IGNORECASE=1} { split($0,a,"="); key=a[1]; gsub(/^[ \t]+|[ \t]+$/,"",key)
       if (tolower(key)==tolower(k)) { v=substr($0,index($0,"=")+1); gsub(/^[ \t]*"?|"?[ \t\r]*$/,"",v); print v; exit } }' "$1"; }

# ---- VMnet8: dải WAN, cổng NAT, IP của Windows trên VMnet8 ----
nat_dev=$(awk -F' *= *' '/^device/ {print $2; exit}' "$NATCONF" | tr -d '\r')
nat_ip=$(awk -F' *= *' '/^ip *=/ {print $2; exit}' "$NATCONF" | tr -d '\r')       # 192.168.x.2/24
host_ip=$(awk -F' *= *' '/^hostIp/ {print $2; exit}' "$NATCONF" | tr -d '\r')
# VMware viết device= lúc "VMnet8" lúc "vmnet8" (đổi chữ sau khi dựng lại dải NAT), so không phân biệt hoa thường
[ "${nat_dev,,}" = "${WAN_VNET,,}" ] || bad "vmnetnat.conf ghi device=$nat_dev, lab.env dùng $WAN_VNET làm WAN"
WAN_GW=${nat_ip%/*}; WAN_PREFIX=${nat_ip#*/}
[ "$WAN_PREFIX" = 24 ] || bad "Dải $WAN_VNET là /$WAN_PREFIX; script chỉ tính sẵn cho /24"
WAN_NET="${WAN_GW%.*}.0/$WAN_PREFIX"
HOST_WAN_IP=$host_ip
ok "$WAN_VNET (NAT): dải $WAN_NET, cổng NAT $WAN_GW, Windows giữ $HOST_WAN_IP"

# ---- LAN segment: pvnID -> tên ----
declare -A SEG_OF_ID=()
while IFS=$'\t' read -r id name; do SEG_OF_ID[$id]=$name; done < <(
    awk 'BEGIN{IGNORECASE=1}
         match($0,/^pref\.namedPVNs([0-9]+)\.(name|pvnID) *= *"([^"]*)"/,m) { v[m[1],tolower(m[2])]=m[3]; n[m[1]]=1 }
         END { for (i in n) print v[i,"pvnid"] "\t" v[i,"name"] }' "$PREFS")
for z in $ZONES_IN; do
    s="SEG_$z"; s=${!s}; found=0
    for id in "${!SEG_OF_ID[@]}"; do [ "${SEG_OF_ID[$id]}" = "$s" ] && found=1; done
    [ $found = 1 ] && ok "Có LAN segment $s" || bad "Chưa có LAN segment tên $s trong VMware"
done

# ---- card mạng của một máy ảo: in "ethernetN<TAB>mạng<TAB>MAC" ----
vm_nics() {
    local vmx=$1 i ct net mac
    for i in $(grep -oiE '^ethernet[0-9]+\.present' "$vmx" | grep -oE '[0-9]+' | sort -un); do
        [ "$(kv "$vmx" "ethernet$i.present" | tr a-z A-Z)" = TRUE ] || continue
        ct=$(kv "$vmx" "ethernet$i.connectionType" | tr A-Z a-z)
        case "$ct" in
            nat)            net=VMnet8 ;;
            hostonly)       net=VMnet1 ;;
            bridged|"")     net=VMnet0 ;;
            custom)         net=$(kv "$vmx" "ethernet$i.vnet") ;;
            pvn)            local id; id=$(kv "$vmx" "ethernet$i.pvnID"); net="segment:${SEG_OF_ID[$id]:-?$id}" ;;
            *)              net="?$ct" ;;
        esac
        if [ "$(kv "$vmx" "ethernet$i.addressType" | tr A-Z a-z)" = static ]; then
            mac=$(kv "$vmx" "ethernet$i.address")
        else
            mac=$(kv "$vmx" "ethernet$i.generatedAddress")
        fi
        printf 'ethernet%s\t%s\t%s\n' "$i" "$net" "$(echo "${mac:--}" | tr A-Z a-z)"
    done
}

# ---- tìm FW01 trong thư viện VMware ----
vmx_of() {   # tên hiển thị -> đường dẫn vmx (dạng WSL)
    local key; key=$(grep -iE '^vmlist[0-9]+\.DisplayName *= *"'"$1"'"' "$INVENTORY" | head -1 | cut -d. -f1)
    [ -n "$key" ] || return 1
    wslpath -u "$(kv "$INVENTORY" "$key.config")"
}
FW01_VMX=$(vmx_of "$FW01_VM") || die "Thư viện VMware chưa có máy tên '$FW01_VM'. Tạo FW01 (Debian) rồi chạy lại"
[ -r "$FW01_VMX" ] || die "Không đọc được $FW01_VMX"
ok "FW01: $FW01_VMX"

mkdir -p "$OUT" "$EVIDENCE_DIR"
REPORT="$EVIDENCE_DIR/T0.1-vmware-$(date +%Y%m%d-%H%M%S).txt"
{
    echo "== Card mạng của $FW01_VM"
    vm_nics "$FW01_VMX" | column -t -s $'\t'
} | tee "$REPORT"

# ---- mỗi mạng lab đúng một card của FW01, có MAC ----
declare -A MAC=()
nics=$(vm_nics "$FW01_VMX")
want() { case $1 in wan) echo "$WAN_VNET" ;; *) local s="SEG_$1"; echo "segment:${!s}" ;; esac; }
for z in wan $ZONES_IN; do
    w=$(want $z)
    n=$(awk -F'\t' -v w="$w" '$2==w' <<<"$nics" | wc -l)
    m=$(awk -F'\t' -v w="$w" '$2==w {print $3; exit}' <<<"$nics")
    if [ "$n" -ne 1 ]; then bad "FW01 có $n card ở $w, cần đúng 1"; continue; fi
    if [ "$m" = - ]; then bad "Card ở $w chưa có MAC: bật FW01 một lần cho VMware sinh MAC rồi chạy lại"; continue; fi
    MAC[$z]=$m; ok "FW01 vùng $z: $w, MAC $m"
done
extra=$(awk -F'\t' -v a="$WAN_VNET" '$2!=a && $2 !~ /^segment:velolab-/' <<<"$nics")
[ -z "$extra" ] || bad "FW01 còn card ngoài lab (đường ra không qua WAN), gỡ đi: $(echo $extra)"

# ---- các máy khác trong thư viện có card ở mạng lab (để đối chiếu với design.md §1.2) ----
{
    echo "== Máy ảo khác có card ở LAN segment của lab"
    grep -iE '^vmlist[0-9]+\.config *= *".+"' "$INVENTORY" | cut -d. -f1 | while read -r key; do
        name=$(kv "$INVENTORY" "$key.DisplayName"); [ "$name" = "$FW01_VM" ] && continue
        vmx=$(wslpath -u "$(kv "$INVENTORY" "$key.config")" 2>/dev/null) || continue
        [ -r "$vmx" ] || continue
        vm_nics "$vmx" | awk -F'\t' -v n="$name" '$2 ~ /^segment:velolab-/ {print n "\t" $1 "\t" $2 "\t" $3}'
    done | column -t -s $'\t'
} | tee -a "$REPORT"

if [ "$FAIL" = 0 ]; then
    {
        echo "# sinh tự động bởi t01_vmware_check.sh từ cấu hình VMware của Windows"
        printf 'WAN_NET=%q\nWAN_GW=%q\nHOST_WAN_IP=%q\n' "$WAN_NET" "$WAN_GW" "$HOST_WAN_IP"
        for z in wan $ZONES_IN; do printf 'MAC_%s=%q\n' "$z" "${MAC[$z]}"; done
    } > "$VMWARE_ENV"
    ok "Đã ghi $VMWARE_ENV và $REPORT"
else
    echo "[x] T0.1 chưa xong, sửa các dòng [x] ở trên rồi chạy lại" | tee -a "$REPORT"
    exit 1
fi
