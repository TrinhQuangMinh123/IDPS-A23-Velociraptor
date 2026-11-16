#!/usr/bin/env bash
# Phase 5 (KB8, T5.9, tuỳ chọn): offline collector cho máy KHÔNG cài client. FW01 (Debian) là máy
# duy nhất của lab không có client Velociraptor. Tạo collector Linux trên server, chạy trên FW01
# bằng sudo, mang ZIP về, import lại thành client ảo. Kết quả ghi vào evidence/KB8/.
#   ./t59_kb8.sh build     tạo collector (Server.Utils.CreateCollector, server flow), stage ra /tmp vr-srv
#   ./t59_kb8.sh run       chép collector vr-srv->WSL->FW01, chạy sudo, mang ZIP về vr-srv
#   ./t59_kb8.sh import    Server.Utils.ImportCollection, in client ảo + đọc thử hai artifact
#   ./t59_kb8.sh all       chạy cả ba bước
# Hai artifact chọn (đọc danh sách, không đoán): Linux.Sys.Pslist, Linux.Sys.Users.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KB8"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
ARTS='Linux.Sys.Pslist, Linux.Sys.Users'
ARTS_JSON='["Linux.Sys.Pslist","Linux.Sys.Users"]'
STATE="$BUILD_DIR/kb8.state"   # lưu flow/đường dẫn giữa các bước

flow_of2() { sed -n 's/.*"F":"\([^"]*\)".*/\1/p'; }

do_build() {
    say "T5.9 build: CreateCollector (OS=Linux, $ARTS, ZIP) như server flow"
    local f st i
    f=$(vql "SELECT collect_client(client_id='server', artifacts='Server.Utils.CreateCollector',
               env=dict(OS='Linux', artifacts='$ARTS_JSON', target='ZIP')).flow_id AS F FROM scope()" | flow_of2)
    [ -n "$f" ] || die "Không tạo được flow CreateCollector"
    for i in $(seq 48); do
        st=$(vql "SELECT state FROM flows(client_id='server', flow_id='$f')" | sed -n 's/.*"state":"\([^"]*\)".*/\1/p')
        [ "$st" = FINISHED ] && break
        [ "$st" = ERROR ] && die "Flow $f lỗi (xem log trên GUI; hay gặp: VR-SRV chưa tải được binary musl từ github)"
        sleep 5
    done
    [ "$st" = FINISHED ] || die "Flow $f chưa xong (state $st)"
    # đường dẫn collector trong filestore (uploads/scope/Collector_...)
    local vfs; vfs=$(vql "SELECT _value.vfs_path AS P FROM foreach(row=uploads(client_id='server', flow_id='$f'))
                          WHERE P =~ 'uploads/scope/Collector_'" | sed -n 's/.*"P":"fs:\(.*\)".*/\1/p' | head -1)
    [ -n "$vfs" ] || die "Không thấy collector trong uploads của flow $f"
    # fs:/clients/... -> <filestore_directory>/clients/...; filestore_directory đọc từ config
    local fsdir; fsdir=$(ssh_lab vr-srv "sudo sed -n 's/^  filestore_directory: //p' /etc/velociraptor/server.config.yaml" | tr -d '\r')
    local disk="$fsdir$vfs"
    ssh_lab vr-srv "sudo cp '$disk' /tmp/velolab-kb8-collector && sudo chown $LAB_USER:$LAB_USER /tmp/velolab-kb8-collector && chmod 600 /tmp/velolab-kb8-collector"
    { echo "flow=$f"; echo "collector_vfs=$vfs"; echo "collector_disk=$disk"; } > "$STATE"
    { echo "# T5.9 build: flow $f FINISHED"
      echo "# collector: $disk"
      ssh_lab vr-srv "ls -l /tmp/velolab-kb8-collector; sha256sum /tmp/velolab-kb8-collector"
    } | tee "$OUT/T5.9-build-$STAMP.txt"
    ok "Collector dựng xong -> /tmp/velolab-kb8-collector trên VR-SRV"
}

do_run() {
    say "T5.9 run: chép collector vr-srv -> WSL -> FW01, chạy bằng sudo"
    local wslf=/tmp/velolab-kb8-collector
    scp_lab vr-srv:/tmp/velolab-kb8-collector "$wslf"
    scp_fw01 "$wslf" "$(FW01_TARGET):/tmp/velolab-kb8-collector"
    # sha256 ba nơi phải trùng
    local h1 h2 h3
    h1=$(ssh_lab vr-srv "sha256sum /tmp/velolab-kb8-collector" | awk '{print $1}')
    h2=$(sha256sum "$wslf" | awk '{print $1}')
    h3=$(ssh_fw01 "sha256sum /tmp/velolab-kb8-collector" | awk '{print $1}')
    [ "$h1" = "$h2" ] && [ "$h2" = "$h3" ] || die "sha256 collector lệch giữa các máy ($h1/$h2/$h3)"
    local zip
    { echo "# sha256 collector (vr-srv/WSL/FW01, phải trùng): $h1"
      echo "# chạy collector trên FW01"
      ssh_fw01 "cd /tmp && chmod +x velolab-kb8-collector && rm -f Collection-*.zip && sudo ./velolab-kb8-collector 2>&1 | grep -E 'Collected|Container hash|completed|Container.:'"
    } | tee "$OUT/T5.9-run-$STAMP.txt"
    zip=$(ssh_fw01 "ls /tmp/Collection-*.zip | tail -1")
    [ -n "$zip" ] || die "FW01 không sinh ZIP collection"
    local base; base=$(basename "$zip")
    ssh_fw01 "sudo chown $LAB_USER:$LAB_USER '$zip'"
    scp_fw01 "$(FW01_TARGET):$zip" "/tmp/$base"
    scp_lab "/tmp/$base" "vr-srv:/tmp/$base"
    ssh_lab vr-srv "chmod 644 /tmp/$base"   # import đọc được (file 0600 -> permission denied)
    echo "zip=/tmp/$base" >> "$STATE"
    { echo "# ZIP mang về: /tmp/$base"
      ssh_lab vr-srv "ls -l /tmp/$base; sha256sum /tmp/$base"
      ssh_fw01 "cd /tmp && unzip -l '$base' | head -20"
    } | tee -a "$OUT/T5.9-run-$STAMP.txt"
    ok "ZIP đã về VR-SRV: /tmp/$base"
}

do_import() {
    say "T5.9 import: Server.Utils.ImportCollection (Hostname=FW01-offline)"
    local zip; zip=$(sed -n 's/^zip=//p' "$STATE")
    [ -n "$zip" ] || die "Chưa có đường dẫn ZIP (chạy ./t59_kb8.sh run trước)"
    local r cid fid
    r=$(vql "SELECT * FROM Artifact.Server.Utils.ImportCollection(Hostname='FW01-offline', Path='$zip')")
    echo "$r"
    cid=$(sed -n 's/.*"ClientId":"\([^"]*\)".*/\1/p' <<<"$r")
    fid=$(sed -n 's/.*"FlowId":"\([^"]*\)".*/\1/p' <<<"$r")
    [ -n "$cid" ] && [ -n "$fid" ] || die "Import không trả ClientId/FlowId (xem lỗi giải mã ở nhánh hỏng KB8)"
    { echo "# import: $r"
      echo "# client ảo"
      vql "SELECT client_id, os_info.hostname AS Host, last_seen_at FROM clients(client_id='$cid')"
      echo "# Linux.Sys.Users (3 đầu)"
      vql "SELECT User, Uid, Shell FROM source(client_id='$cid', flow_id='$fid', artifact='Linux.Sys.Users') LIMIT 3"
      echo "# Linux.Sys.Pslist: đếm + vài tiến trình hạ tầng FW01"
      vql "SELECT count() AS N FROM source(client_id='$cid', flow_id='$fid', artifact='Linux.Sys.Pslist') GROUP BY 1"
      vql "SELECT Pid, Name, Username FROM source(client_id='$cid', flow_id='$fid', artifact='Linux.Sys.Pslist') WHERE Name =~ 'nft|sshd|chrony|systemd' LIMIT 5"
    } | tee "$OUT/T5.9-import-$STAMP.txt"
    ok "Collection đọc được dưới client ảo $cid (flow $fid)"
}

case "${1:-all}" in
    build)  do_build ;;
    run)    do_run ;;
    import) do_import ;;
    all)    do_build; do_run; do_import ;;
    *) sed -n '2,14p' "$0"; exit 2 ;;
esac
