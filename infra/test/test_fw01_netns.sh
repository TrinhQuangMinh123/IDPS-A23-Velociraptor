#!/usr/bin/env bash
# Thử luật nftables của FW01 ngay trên WSL, không cần root và không cần lab:
# mỗi máy là một network namespace, FW01 là namespace ngoài cùng, nạp đúng file do
# t02_fw01_nftables.sh render (tên card giả enp1s0..enp5s0).
#   bash infra/test/test_fw01_netns.sh
# WAN mô phỏng VMnet8 của VMware: Windows giữ .1, cổng NAT .2 (sau nó là internet), Kali và
# FW01 là máy ảo cùng mạng. Dải WAN dưới đây là giá trị của test, không phải dải VMnet8 thật.
# Giới hạn: kernel không ghi log nftables của namespace con, nên kiểm bộ đếm của luật drop
# thay cho dòng log; card WAN đặt IP tĩnh thay cho DHCP của VMnet8.
set -uo pipefail

TEST_DIR="$(cd "$(dirname "$0")" && pwd)"
INFRA_DIR="$(dirname "$TEST_DIR")"

if [ -z "${VELOLAB_NS:-}" ]; then
    exec unshare -rnm --propagation private env VELOLAB_NS=1 bash "$0" "$@"
fi

mount -t tmpfs tmpfs /run && mkdir -p /run/netns
export BUILD_DIR="$INFRA_DIR/build/test"
# lib.sh nạp lab.env và các hàm dùng chung (tmp_apt_add, tmp_apt_del của luật tạm cho apt)
. "$INFRA_DIR/lib.sh"

WAN_GW=203.0.113.2 HOST_WAN_IP=203.0.113.1 FW01_WAN_IP=203.0.113.10 KALI_IP=203.0.113.130
export IF_wan=enp1s0 IF_user=enp2s0 IF_server=enp3s0 IF_dmz=enp4s0 IF_soc=enp5s0 ADMIN_IP=$HOST_WAN_IP
CONF="$BUILD_DIR/t02/nftables.conf"
render() {   # $1 = đợt luật (1 hoặc 7); giữ lại bản render để nạp lại
    bash "$INFRA_DIR/t02_fw01_nftables.sh" render "$1" >/dev/null || { echo "[x] render đợt $1 lỗi"; exit 1; }
    cp "$CONF" "$BUILD_DIR/t02/nftables-p$1.conf"
}
render 1; render 7

PIDS=()
cleanup() { kill "${PIDS[@]}" 2>/dev/null; }
trap cleanup EXIT

# ---- dựng mạng ----
ip link set lo up
for ns in vmnat winhost kali win01 dc01 db01 web01 vrsrv; do
    ip netns add $ns
    ip -n $ns link set lo up
done

# WAN: namespace vmnat giữ bridge VMnet8 và cổng NAT (.2); 198.51.100.10 đóng vai internet
ip -n vmnat link add vmnet8 type bridge
ip -n vmnat addr add "$WAN_GW/24" dev vmnet8
ip -n vmnat link set vmnet8 up
ip -n vmnat addr add 198.51.100.10/32 dev lo
ip link add "$IF_wan" type veth peer name h-fw netns vmnat
ip -n vmnat link add h-kali type veth peer name eth0 netns kali
ip -n vmnat link add h-win type veth peer name eth0 netns winhost
for p in h-fw h-kali h-win; do ip -n vmnat link set $p master vmnet8 up; done
ip -n winhost addr add "$HOST_WAN_IP/24" dev eth0; ip -n winhost link set eth0 up
ip addr add "$FW01_WAN_IP/24" dev "$IF_wan"; ip link set "$IF_wan" up
ip route add default via "$WAN_GW"
ip -n kali addr add "$KALI_IP/24" dev eth0; ip -n kali link set eth0 up
ip -n kali route add default via "$WAN_GW"
ip -n kali route add 10.10.0.0/16 via "$FW01_WAN_IP"   # Kali thử đi thẳng vào vùng trong

# vùng trong: mỗi vùng một máy đại diện
link_zone() {   # ifname-fw  ns  ip-máy  ip-fw
    ip link add "$1" type veth peer name eth0 netns "$2"
    ip addr add "$4/24" dev "$1"; ip link set "$1" up
    ip -n "$2" addr add "$3/24" dev eth0; ip -n "$2" link set eth0 up
    ip -n "$2" route add default via "$4"
}
link_zone "$IF_user"   win01 "$IP_WIN01"  "$FW01_user"
link_zone "$IF_dmz"    web01 "$IP_WEB01"  "$FW01_dmz"
link_zone "$IF_soc"    vrsrv "$IP_VR_SRV" "$FW01_soc"

# vùng SERVER có hai máy (DC01, DB01) nên card của FW01 ở vùng này là bridge; nftables vẫn thấy
# iifname/oifname là tên bridge vì đó là card lớp 3 của FW01.
ip link add "$IF_server" type bridge forward_delay 0
ip addr add "$FW01_server/24" dev "$IF_server"; ip link set "$IF_server" up
zone_host() {   # bridge-của-FW01  ns  ip-máy  ip-fw
    ip link add "h-$2" type veth peer name eth0 netns "$2"
    ip link set "h-$2" master "$1" up
    ip -n "$2" addr add "$3/24" dev eth0; ip -n "$2" link set eth0 up
    ip -n "$2" route add default via "$4"
}
zone_host "$IF_server" dc01 "$IP_DC01" "$FW01_server"
zone_host "$IF_server" db01 "$IP_DB01" "$FW01_server"
sysctl -qw net.ipv4.ip_forward=1

load() {   # nạp lại ruleset của một đợt; flush ruleset nằm ngay trong file nên bộ đếm về 0
    nft -f "$BUILD_DIR/t02/nftables-p$1.conf" || { echo "[x] nft -f đợt $1 lỗi"; exit 1; }
    echo "[ok] Đã nạp nftables-p$1.conf vào namespace FW01"
}
load 1

# ---- dịch vụ giả trên từng máy ----
PROBE=(python3 -I "$TEST_DIR/probe.py")
listen() { local ns=$1; shift
    if [ "$ns" = fw ]; then "${PROBE[@]}" listen "$@" & else ip netns exec "$ns" "${PROBE[@]}" listen "$@" & fi
    PIDS+=($!)
}
listen vmnat   22/tcp 80/tcp 443/tcp 4444/tcp 53/tcp 53/udp@198.51.100.10
listen kali    80/tcp 443/tcp 4444/tcp
listen dc01    53/tcp 53/udp 88/tcp 88/udp 389/tcp 389/udp 464/tcp 464/udp 123/udp \
               135/tcp 445/tcp 3268/tcp 49152/tcp 49700/tcp 65535/tcp 3389/tcp
listen vrsrv   8000/tcp 8889/tcp 22/tcp
listen win01   445/tcp 3389/tcp
listen web01   80/tcp 22/tcp
listen db01    3306/tcp 22/tcp 123/udp
listen fw      22/tcp 123/udp
sleep 1

PASS=0; FAILN=0
t() {   # máy-nguồn  đích  cổng/proto  OPEN|BLOCKED  [IP nguồn đích phải thấy]  mô tả
    local src=$1 dst=$2 spec=$3 want=$4 seen=$5 desc=$6 out
    if [ "$src" = fw ]; then out=$("${PROBE[@]}" connect "$dst" "$spec")
    else out=$(ip netns exec "$src" "${PROBE[@]}" connect "$dst" "$spec"); fi
    local got=${out%% *}
    if [ "$got" = "$want" ] && { [ -z "$seen" ] || [ "$out" = "OPEN $seen" ]; }; then
        PASS=$((PASS+1)); printf '  [ok]   %-8s -> %-15s %-10s %-7s %s\n' "$src" "$dst" "$spec" "$got" "$desc"
    else
        FAILN=$((FAILN+1)); printf '  [FAIL] %-8s -> %-15s %-10s %-7s (muốn %s %s) %s\n' "$src" "$dst" "$spec" "$out" "$want" "$seen" "$desc"
    fi
}
INET=198.51.100.10

counters() {   # luật drop cuối mỗi chain phải đếm được gói (thay cho dòng log, kernel không ghi
               # log nftables của namespace con)
    local ch n
    for ch in input forward; do
        n=$(nft list chain inet velolab $ch | awk '/counter packets/ && /drop/ {for(i=1;i<=NF;i++) if($i=="packets") print $(i+1)}' | tail -1)
        if [ "${n:-0}" -gt 0 ]; then PASS=$((PASS+1)); echo "  [ok]   chain $ch: luật drop cuối đếm được $n gói"
        else FAILN=$((FAILN+1)); echo "  [FAIL] chain $ch: luật drop cuối không đếm gói nào"; fi
    done
}

echo "== Luồng phải đi được (design.md §1.4, đợt 1)"
t win01   "$IP_VR_SRV" 8000/tcp OPEN "$IP_WIN01" "USER -> VR-SRV:8000, không NAT"
t dc01    "$IP_VR_SRV" 8000/tcp OPEN "$IP_DC01"  "SERVER -> VR-SRV:8000"
for s in 53/tcp 53/udp 88/tcp 88/udp 389/tcp 389/udp 464/tcp 464/udp 123/udp 135/tcp 445/tcp 3268/tcp 49152/tcp 49700/tcp 65535/tcp; do
    t win01 "$IP_DC01" $s OPEN "" "USER -> DC01 dịch vụ AD"
done
t win01   "$KALI_IP"  443/tcp OPEN "$FW01_WAN_IP" "USER -> WAN 443 (KB10 lượt 443), có masquerade"
t win01   "$INET"     443/tcp OPEN "$FW01_WAN_IP" "USER -> internet 443 (tải Atomic)"
t win01   "$INET"      80/tcp OPEN "" "USER -> internet 80"
t dc01    "$INET"      53/udp OPEN "$FW01_WAN_IP" "DC01 chuyển tiếp DNS"
t vrsrv   "$INET"     443/tcp OPEN "$FW01_WAN_IP" "VR-SRV -> webhook 443"
t vrsrv   "$INET"      53/udp OPEN "" "VR-SRV phân giải tên"
t vrsrv   "$INET"      80/tcp OPEN "" "VR-SRV apt"
for s in win01 dc01 web01 vrsrv; do
    gw="FW01_user"; case $s in dc01) gw=FW01_server;; web01) gw=FW01_dmz;; vrsrv) gw=FW01_soc;; esac
    t $s "${!gw}" 123/udp OPEN "" "-> FW01 NTP"
done
t winhost "$FW01_WAN_IP" 22/tcp OPEN "" "Windows -> FW01 SSH (đường của script)"
t vrsrv   "$FW01_soc"    22/tcp OPEN "" "SOC -> FW01 SSH"

echo "== Luồng phải bị chặn"
t win01   "$KALI_IP"   4444/tcp BLOCKED "" "V0.2: USER -> Kali:4444"
t win01   "$IP_VR_SRV" 8889/tcp BLOCKED "" "V0.3: USER -> GUI 8889"
t win01   "$IP_VR_SRV"   22/tcp BLOCKED "" "USER -> VR-SRV:22"
t win01   "$IP_DC01"   3389/tcp BLOCKED "" "USER -> DC01 RDP (ngoài danh sách AD)"
t win01   "$INET"        53/udp BLOCKED "" "USER -> DNS ngoài (phải qua DC01)"
t win01   "$FW01_user"   22/tcp BLOCKED "" "USER -> FW01 SSH"
t dc01    "$INET"       443/tcp BLOCKED "" "DC01 -> internet 443"
t web01   "$IP_VR_SRV" 8000/tcp BLOCKED "" "DMZ -> VR-SRV:8000 (để Phase 7)"
t web01   "$INET"        80/tcp BLOCKED "" "DMZ -> internet"
t vrsrv   "$IP_WIN01"   445/tcp BLOCKED "" "SOC -> USER"
t vrsrv   "$INET"        22/tcp BLOCKED "" "VR-SRV -> internet 22"
t kali    "$FW01_WAN_IP" 22/tcp BLOCKED "" "Kali -> FW01 SSH"
t vmnat   "$FW01_WAN_IP" 22/tcp BLOCKED "" "cổng NAT VMnet8 -> FW01 SSH"
t kali    "$IP_WIN01"   445/tcp BLOCKED "" "Kali -> WIN-01 qua FW01"
t kali    "$IP_WEB01"    80/tcp BLOCKED "" "Kali -> WEB01 (chưa DNAT)"
t winhost "$FW01_WAN_IP" 123/udp BLOCKED "" "WAN -> FW01 NTP"
t web01   "$IP_DB01"    3306/tcp BLOCKED "" "DMZ -> DB01:3306 (để đợt 2)"
t kali    "$FW01_WAN_IP" 80/tcp  BLOCKED "" "WAN -> FW01:80 (chưa DNAT)"

echo "== Bộ đếm luật drop đợt 1 (thay cho dòng log trong namespace)"
counters
nft list chain inet velolab forward | grep -n 'log prefix' | sed 's/^/  /'

# ---- đợt 2: luật của T7.3 (DNAT web, DMZ -> DB01, DMZ -> VR-SRV) ----
load 7

echo "== Đợt 2 phải đi được (T7.3)"
t web01   "$IP_VR_SRV" 8000/tcp OPEN "$IP_WEB01" "DMZ -> VR-SRV:8000 (client WEB01 enroll)"
t web01   "$IP_DB01"   3306/tcp OPEN "$IP_WEB01" "WEB01 -> DB01:3306 (KB5)"
t db01    "$IP_VR_SRV" 8000/tcp OPEN "$IP_DB01"  "SERVER -> VR-SRV:8000 (client DB01)"
t kali    "$FW01_WAN_IP" 80/tcp OPEN "$KALI_IP"  "DNAT WAN:80 -> WEB01, access.log giữ IP Kali"
t winhost "$FW01_WAN_IP" 80/tcp OPEN "$HOST_WAN_IP" "DNAT cho cả trình duyệt trên Windows"

echo "== Đợt 2 vẫn phải chặn"
t web01   "$IP_DB01"     22/tcp BLOCKED "" "DMZ -> DB01:22 (chỉ mở 3306)"
t web01   "$IP_DC01"    445/tcp BLOCKED "" "DMZ -> DC01 SMB"
t web01   "$IP_WIN01"   445/tcp BLOCKED "" "DMZ -> USER"
t web01   "$INET"        80/tcp BLOCKED "" "DMZ -> internet (apt phải mở tạm, T7.1)"
t web01   "$IP_VR_SRV" 8889/tcp BLOCKED "" "V7.2: DMZ -> GUI 8889"
t db01    "$IP_WEB01"    80/tcp BLOCKED "" "SERVER -> DMZ (chiều ngược không mở)"
t kali    "$IP_WEB01"    80/tcp BLOCKED "" "Kali -> WEB01 trực tiếp (chỉ qua DNAT)"
t kali    "$FW01_WAN_IP" 22/tcp BLOCKED "" "Kali -> FW01 SSH"
t kali    "$IP_DB01"   3306/tcp BLOCKED "" "Kali -> DB01:3306"

echo "== Luật tạm cho apt (t71_linux.sh apt-open / apt-close, tasks.md điểm 7)"
bash -c "$(tmp_apt_add "$IF_dmz" "$IF_wan" "$IP_WEB01")" || { echo "[FAIL] nft insert lỗi"; FAILN=$((FAILN+1)); }
t web01   "$INET"        80/tcp OPEN "$FW01_WAN_IP" "WEB01 -> internet 80 trong lúc mở tạm"
t web01   "$INET"        53/udp OPEN "" "WEB01 phân giải tên trong lúc mở tạm"
t web01   "$INET"       443/tcp OPEN "" "WEB01 -> internet 443 (git clone DVWA)"
t db01    "$INET"        80/tcp BLOCKED "" "luật tạm chỉ cho đúng IP WEB01"
bash -c "$(tmp_apt_del)" || { echo "[FAIL] xoá luật tạm lỗi"; FAILN=$((FAILN+1)); }
if nft -a list chain inet velolab forward | grep -q "$TMP_APT_TAG"; then
    FAILN=$((FAILN+1)); echo "  [FAIL] còn luật tạm sau khi xoá"
else
    PASS=$((PASS+1)); echo "  [ok]   đã xoá hết luật mang comment $TMP_APT_TAG"
fi
t web01   "$INET"        80/tcp BLOCKED "" "WEB01 -> internet 80 bị chặn lại sau khi đóng"

echo "== Bộ đếm luật drop đợt 2"
counters
echo "== Chain nat đợt 2"
nft list chain inet velolab prerouting | sed 's/^/  /'

echo "== Kết quả: $PASS đạt, $FAILN hỏng"
[ "$FAILN" = 0 ]
