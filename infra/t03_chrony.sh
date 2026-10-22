#!/usr/bin/env bash
# T0.3: FW01 làm NTP server (chrony) cho các vùng trong; máy Linux trong lab lấy giờ từ FW01.
#   ./t03_chrony.sh [vr-srv web01 db01 wazuh]   mặc định chỉ vr-srv
# Máy Windows lấy giờ bằng w32tm (T0.4), không qua script này.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

HOSTS=("${@:-vr-srv}")
NETS="$NET_user $NET_server $NET_dmz $NET_soc"

say "FW01: cho các vùng trong hỏi giờ ($NETS)"
ssh_fw01 "sudo tee /etc/chrony/conf.d/velolab.conf >/dev/null" <<EOF
# T0.3 - FW01 là nguồn giờ của lab (design.md §2.1)
$(for n in $NETS; do echo "allow $n"; done)
EOF
ssh_fw01 'sudo systemctl restart chrony && sleep 3 && chronyc -n sources | tail -n +1 | head -8'

for h in "${HOSTS[@]}"; do
    case "$h" in
        vr-srv|wazuh) z=soc ;; web01) z=dmz ;; db01) z=server ;;
        *) die "Máy '$h' không phải máy Linux của lab" ;;
    esac
    gw="FW01_$z"
    say "$h: chỉ lấy giờ từ FW01 (${!gw})"
    # pool của Ubuntu không ra được internet qua FW01 (UDP 123 ra WAN bị chặn), nên tắt hẳn
    ssh_lab "$h" "sudo sed -i -E 's/^(pool|server) /#&/' /etc/chrony/chrony.conf
        echo 'server ${!gw} iburst' | sudo tee /etc/chrony/sources.d/velolab.sources >/dev/null
        sudo systemctl restart chrony"
done

# chrony cần vài lần hỏi mới chốt nguồn
sleep 20
for h in "${HOSTS[@]}"; do
    say "$h: chronyc tracking"
    out=$(ssh_lab "$h" chronyc -n tracking)
    mkdir -p "$EVIDENCE_DIR"
    { echo "# $h $(date -Is)"; echo "$out"; } | tee "$EVIDENCE_DIR/T0.3-chrony-$h.txt"
    gw=$(echo "$out" | awk -F'[()]' '/^Reference ID/ {print $2}')
    leap=$(echo "$out" | awk -F': ' '/^Leap status/ {print $2}')
    case "$gw" in "$FW01_soc"|"$FW01_dmz"|"$FW01_server") ;; *) die "$h: Reference ID là '$gw', không phải FW01" ;; esac
    [ "$leap" = Normal ] || die "$h: Leap status '$leap'"
    ok "$h lấy giờ từ FW01 ($gw), Leap status Normal"
done
