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
. "$INFRA_DIR/lab.env"

WAN_GW=203.0.113.2 HOST_WAN_IP=203.0.113.1 FW01_WAN_IP=203.0.113.10 KALI_IP=203.0.113.130
export BUILD_DIR="$INFRA_DIR/build/test"
export IF_wan=enp1s0 IF_user=enp2s0 IF_server=enp3s0 IF_dmz=enp4s0 IF_soc=enp5s0 ADMIN_IP=$HOST_WAN_IP
bash "$INFRA_DIR/t02_fw01_nftables.sh" render >/dev/null || { echo "[x] render lỗi"; exit 1; }
CONF="$BUILD_DIR/t02/nftables.conf"

PIDS=()
cleanup() { kill "${PIDS[@]}" 2>/dev/null; }
trap cleanup EXIT

# ---- dựng mạng ----
ip link set lo up
for ns in vmnat winhost kali win01 dc01 web01 vrsrv; do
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
link_zone "$IF_server" dc01  "$IP_DC01"   "$FW01_server"
link_zone "$IF_dmz"    web01 "$IP_WEB01"  "$FW01_dmz"
link_zone "$IF_soc"    vrsrv "$IP_VR_SRV" "$FW01_soc"
sysctl -qw net.ipv4.ip_forward=1

nft -f "$CONF" || { echo "[x] nft -f lỗi"; exit 1; }
echo "[ok] Đã nạp $CONF vào namespace FW01"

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

echo "== Bộ đếm luật drop (thay cho dòng log trong namespace)"
for ch in input forward; do
    n=$(nft list chain inet velolab $ch | awk '/counter packets/ && /drop/ {for(i=1;i<=NF;i++) if($i=="packets") print $(i+1)}' | tail -1)
    if [ "${n:-0}" -gt 0 ]; then PASS=$((PASS+1)); echo "  [ok]   chain $ch: luật drop cuối đếm được $n gói"
    else FAILN=$((FAILN+1)); echo "  [FAIL] chain $ch: luật drop cuối không đếm gói nào"; fi
done
nft list chain inet velolab forward | grep -n 'log prefix' | sed 's/^/  /'

echo "== Kết quả: $PASS đạt, $FAILN hỏng"
[ "$FAILN" = 0 ]
