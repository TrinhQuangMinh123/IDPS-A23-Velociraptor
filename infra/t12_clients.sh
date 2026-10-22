#!/usr/bin/env bash
# T1.2-T1.4 (KB0 bước 1-3, phần Windows): kiểm client đã enroll, gán label theo design.md §1.6,
# bật Generic.Client.Stats cho mọi client. Chạy VQL qua API client trên VR-SRV (như notebook).
set -euo pipefail
. "$(dirname "$0")/lib.sh"

mkdir -p "$EVIDENCE_DIR"
STAMP=$(date +%Y%m%d-%H%M%S)
LIST="SELECT client_id, os_info.hostname AS Host, labels, timestamp(epoch=last_seen_at) AS LastSeen FROM clients() ORDER BY Host"

# T1.2: thời điểm thấy lần cuối phải tăng giữa hai lần đọc (client đang nối 8000)
say "T1.2: clients() hai lần cách 20 giây"
a=$(vql "$LIST"); echo "$a"
sleep 20
b=$(vql "$LIST"); echo "$b"
{ echo "# lần 1"; echo "$a"; echo "# lần 2 (sau 20 giây)"; echo "$b"; } > "$EVIDENCE_DIR/T1.2-clients-$STAMP.txt"
for h in WIN-01 WIN-02 DC01; do
    t1=$(echo "$a" | grep "\"Host\":\"$h\"" | sed -n 's/.*"LastSeen":"\([^"]*\)".*/\1/p')
    t2=$(echo "$b" | grep "\"Host\":\"$h\"" | sed -n 's/.*"LastSeen":"\([^"]*\)".*/\1/p')
    [ -n "$t1" ] || die "Chưa thấy client $h"
    [[ "$t2" > "$t1" ]] && ok "$h: LastSeen $t1 -> $t2" || warn "$h: LastSeen không tăng ($t1 -> $t2)"
done

# T1.3: label theo §1.6
say "T1.3: gán label"
label() {   # $1 hostname, $2 label
    vql "SELECT label(client_id=client_id, labels=['$2'], op='set') AS Done, os_info.hostname AS Host
         FROM clients() WHERE os_info.hostname = '$1'"
}
label WIN-01 Windows-User
label WIN-02 Windows-User
label DC01 Windows-DC
vql "$LIST" | tee "$EVIDENCE_DIR/T1.3-labels-$STAMP.txt"

# T1.4: Generic.Client.Stats cho mọi client (đường nền CPU, RSS lúc nghỉ, mốc so cho KB3)
# get_client_monitoring() là function (0.77.3): viết SELECT * FROM get_client_monitoring() sẽ ra rỗng
say "T1.4: bật Generic.Client.Stats"
MON="SELECT get_client_monitoring().artifacts.artifacts AS Artifacts FROM scope()"
vql "$MON" | grep -q '"Generic.Client.Stats"' \
    || vql "SELECT add_client_monitoring(artifact='Generic.Client.Stats') FROM scope()" >/dev/null
vql "$MON" | tee "$EVIDENCE_DIR/T1.4-client-monitoring-$STAMP.txt" \
    | grep -q 'Generic.Client.Stats' && ok "get_client_monitoring() có Generic.Client.Stats" \
    || die "get_client_monitoring() chưa có Generic.Client.Stats"
