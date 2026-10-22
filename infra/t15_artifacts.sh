#!/usr/bin/env bash
# T1.5: lưu custom artifact của nhóm (infra/artifacts/*.yaml, tách từ design.md §4) lên server và
# nạp bộ Sigma của Velociraptor (sigma.velocidex.com) bằng Server.Import.Extras.
#   ./t15_artifacts.sh            sáu artifact của T1.5 (trừ Custom.Velolab.Alert.Discord) + Sigma
#   ./t15_artifacts.sh <tên>...   chỉ lưu các artifact đã nêu (vd Custom.Velolab.Alert.Discord ở T1.6)
set -euo pipefail
. "$(dirname "$0")/lib.sh"

ART_DIR="$INFRA_DIR/artifacts"
SIGMA_URL="https://sigma.velocidex.com/Velociraptor.Sigma.Artifacts.zip"

if [ $# -gt 0 ]; then NAMES=("$@"); IMPORT_SIGMA=0
else
    NAMES=()
    for f in "$ART_DIR"/*.yaml; do
        n=$(basename "$f" .yaml)
        [ "$n" = Custom.Velolab.Alert.Discord ] || NAMES+=("$n")
    done
    IMPORT_SIGMA=1
fi

for n in "${NAMES[@]}"; do
    [ -f "$ART_DIR/$n.yaml" ] || die "Không có $ART_DIR/$n.yaml"
    scp_lab "$ART_DIR/$n.yaml" "vr-srv:/tmp/$n.yaml"
    # artifact_set biên dịch YAML trước khi lưu: lỗi cú pháp VQL thì trả lỗi, không lưu
    out=$(vql "SELECT artifact_set(definition=read_file(filename='/tmp/$n.yaml')).name AS Saved FROM scope()" 2>&1) || true
    echo "$out" | grep -q "\"Saved\":\"$n\"" && ok "Đã lưu $n" || { echo "$out" | tail -5; die "Lưu $n lỗi"; }
done

if [ "$IMPORT_SIGMA" = 1 ]; then
    say "Server.Import.Extras chỉ với bộ Sigma ($SIGMA_URL); VR-SRV ra 443 qua FW01"
    flow=$(vql "SELECT collect_client(client_id='server', artifacts='Server.Import.Extras',
                  env=dict(Details='Name,Tag,URL\nThe Velociraptor Sigma Project,Extras,$SIGMA_URL\n')).flow_id AS F FROM scope()" \
           | sed -n 's/.*"F":"\([^"]*\)".*/\1/p')
    [ -n "$flow" ] || die "Không tạo được flow Server.Import.Extras"
    say "Flow $flow, chờ xong (tối đa 5 phút)"
    for _ in $(seq 60); do
        st=$(vql "SELECT state FROM flows(client_id='server', flow_id='$flow')" | sed -n 's/.*"state":"\([^"]*\)".*/\1/p')
        [ "$st" = FINISHED ] && break
        [ "$st" = ERROR ] && die "Flow $flow lỗi; xem log flow trên GUI"
        sleep 5
    done
    [ "$st" = FINISHED ] || die "Flow $flow chưa xong sau 5 phút (trạng thái '$st')"
    ok "Flow $flow FINISHED"
fi

# Xong khi (tasks.md T1.5)
mkdir -p "$EVIDENCE_DIR"
vql "SELECT name FROM artifact_definitions() WHERE name =~ 'Velolab|Hayabusa'" \
    | tee "$EVIDENCE_DIR/T1.5-artifacts-$(date +%Y%m%d-%H%M%S).txt"
