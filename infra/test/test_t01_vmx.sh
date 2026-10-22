#!/usr/bin/env bash
# Chạy t01_vmware_check.sh trên bộ file VMware giả (inventory.vmls, preferences.ini,
# vmnetnat.conf, FW01.vmx), để kiểm logic đọc file mà không cần tạo máy ảo thật.
#   bash infra/test/test_t01_vmx.sh
# Định dạng khoá của LAN segment (pref.namedPVNs*, ethernetN.pvnID) chưa đối chiếu với file do
# VMware sinh ra; tạo segment thật xong thì chạy ./t01_vmware_check.sh để xác nhận.
set -uo pipefail
TEST_DIR="$(cd "$(dirname "$0")" && pwd)"
INFRA_DIR="$(dirname "$TEST_DIR")"

W=$(mktemp -d)
trap 'rm -rf "$W"' EXIT
mkdir -p "$W/appdata" "$W/programdata" "$W/vms/FW01" "$W/vms/WIN-01" "$W/proj/infra"
# chép infra sang chỗ tạm để build/ và evidence/ của test không lẫn vào dự án
cp -r "$INFRA_DIR/lab.env" "$INFRA_DIR/lib.sh" "$INFRA_DIR/t01_vmware_check.sh" "$W/proj/infra/"

cat > "$W/programdata/vmnetnat.conf" <<'EOF'
[host]
ip = 192.168.201.2/24
hostMAC = 00:50:56:C0:00:08
hostIp = 192.168.201.1
device = VMnet8
EOF

i=0; prefs=""
for s in velolab-user velolab-server velolab-dmz velolab-soc; do
    prefs+="pref.namedPVNs$i.name = \"$s\""$'\n'"pref.namedPVNs$i.pvnID = \"52 00 00 00 00 00 00 0$i-00 00 00 00 00 00 00 0$i\""$'\n'
    i=$((i+1))
done
printf 'pref.namedPVNs.count = "4"\n%s' "$prefs" > "$W/appdata/preferences.ini"

pvn() { echo "52 00 00 00 00 00 00 0$1-00 00 00 00 00 00 00 0$1"; }
write_fw01() {   # các dòng ethernet thêm vào sau 5 card chuẩn
    {
        echo 'displayName = "FW01"'
        echo 'ethernet0.present = "TRUE"'; echo 'ethernet0.connectionType = "nat"'
        echo 'ethernet0.addressType = "generated"'; echo 'ethernet0.generatedAddress = "00:0C:29:AA:00:01"'
        for n in 1 2 3 4; do
            echo "ethernet$n.present = \"TRUE\""; echo "ethernet$n.connectionType = \"pvn\""
            echo "ethernet$n.pvnID = \"$(pvn $((n-1)))\""
            echo "ethernet$n.addressType = \"generated\""; echo "ethernet$n.generatedAddress = \"00:0c:29:aa:00:1$n\""
        done
        printf '%s\n' "$@"
    } > "$W/vms/FW01/FW01.vmx"
}
write_fw01
printf 'displayName = "WIN-01"\nethernet0.present = "TRUE"\nethernet0.connectionType = "pvn"\nethernet0.pvnID = "%s"\nethernet0.addressType = "static"\nethernet0.address = "00:50:56:01:02:03"\n' \
    "$(pvn 0)" > "$W/vms/WIN-01/WIN-01.vmx"
{
    printf 'vmlist1.config = "%s"\nvmlist1.DisplayName = "FW01"\n' "$(wslpath -w "$W/vms/FW01/FW01.vmx")"
    printf 'vmlist2.config = "%s"\nvmlist2.DisplayName = "WIN-01"\n' "$(wslpath -w "$W/vms/WIN-01/WIN-01.vmx")"
    printf 'vmlist3.config = ""\n'
} > "$W/appdata/inventory.vmls"

export VMW_APPDATA="$W/appdata" VMW_PROGRAMDATA="$W/programdata"
RUN="$W/proj/infra/t01_vmware_check.sh"
PASS=0; FAILN=0
check() {   # mô tả  mã-thoát-muốn  chuỗi-phải-có
    local out rc; out=$(bash "$RUN" 2>&1); rc=$?
    if [ "$rc" = "$2" ] && grep -qF -- "$3" <<<"$out"; then PASS=$((PASS+1)); echo "  [ok]   $1"
    else FAILN=$((FAILN+1)); echo "  [FAIL] $1 (rc=$rc, muốn $2, thiếu '$3')"; echo "$out" | sed 's/^/         /'; fi
}

check "FW01 đủ 5 card đúng mạng" 0 "Đã ghi"
ENVF="$W/proj/infra/build/t01/vmware.env"
grep -q '^MAC_wan=00:0c:29:aa:00:01$' "$ENVF" && grep -q '^HOST_WAN_IP=192.168.201.1$' "$ENVF" \
    && grep -q '^WAN_NET=192.168.201.0/24$' "$ENVF" && grep -q '^MAC_soc=00:0c:29:aa:00:14$' "$ENVF" \
    && { PASS=$((PASS+1)); echo "  [ok]   vmware.env đúng MAC (chữ thường) và dải VMnet8"; } \
    || { FAILN=$((FAILN+1)); echo "  [FAIL] vmware.env sai:"; cat "$ENVF"; }
check "liệt kê WIN-01 ở segment velolab-user" 0 "segment:velolab-user"

write_fw01 'ethernet5.present = "TRUE"' 'ethernet5.connectionType = "nat"' 'ethernet5.generatedAddress = "00:0c:29:aa:00:99"'
check "hai card ở VMnet8 phải bị bắt" 1 "FW01 có 2 card ở VMnet8"

write_fw01 'ethernet5.present = "TRUE"' 'ethernet5.connectionType = "hostonly"' 'ethernet5.generatedAddress = "00:0c:29:aa:00:98"'
check "card thừa ngoài lab phải bị bắt" 1 "FW01 còn card ngoài lab"

write_fw01
sed -i '/ethernet3.generatedAddress/d' "$W/vms/FW01/FW01.vmx"
check "card chưa có MAC (chưa bật máy lần nào)" 1 "chưa có MAC"

write_fw01
sed -i '/velolab-soc/d' "$W/appdata/preferences.ini"
check "thiếu LAN segment velolab-soc" 1 "Chưa có LAN segment tên velolab-soc"

echo "== Kết quả: $PASS đạt, $FAILN hỏng"
[ "$FAILN" = 0 ]
