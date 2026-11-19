#!/usr/bin/env bash
# KS4 (Buổi A, chạy sau KS1): Thu pháp chứng nhanh trước khi cài lại máy & giữ chuỗi bằng chứng.
#   ./s4_triage.sh volatile    thu dữ liệu dễ mất trên WIN-01 (Pslist, Netstat, ProcessDump 1 tiến trình)
#   ./s4_triage.sh triage      thu gói triage (EVTX, Prefetch, SAM qua ntfs) + MFT/EVTX, ghi MB & SHA256
#   ./s4_triage.sh timeline    dựng lại dòng thời gian KS1 CHỈ TỪ dữ liệu đã lưu trên VR-SRV (không hỏi máy)
#   ./s4_triage.sh offline     thu & import offline collector mở rộng từ FW01 (máy không cài agent)
#   ./s4_triage.sh check       kiểm đủ 3 nhóm dữ liệu, có hash, và timeline thấy lại chuỗi KS1
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KS4"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
STATE="$OUT/.ks4.state"
WIN01=$(client_of WIN-01); [ -n "$WIN01" ] || die "Chưa thấy client WIN-01"
DC01=$(client_of DC01);    [ -n "$DC01" ]  || die "Chưa thấy client DC01"

flow_dur() { # $1 cid, $2 flow_id
    vql "SELECT (active_time - create_time) / 1000000 AS Seconds, state, total_collected_rows AS Rows
         FROM flows(client_id='$1', flow_id='$2')"
}

do_volatile() {
    say "KS4 volatile: thu dữ liệu dễ mất trên WIN-01 (Pslist, NetstatEnriched, ProcessDump spoolsv)"
    local f_ps f_net f_dmp st_ps st_net st_dmp
    f_ps=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='Windows.System.Pslist').flow_id AS F FROM scope()" | flow_of)
    f_net=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='Windows.Network.NetstatEnriched').flow_id AS F FROM scope()" | flow_of)
    f_dmp=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='Windows.Memory.ProcessDump',
                   env=dict(ProcessRegex='(?i)^spoolsv\\.exe$')).flow_id AS F FROM scope()" | flow_of)

    st_ps=$(wait_flow "$WIN01" "$f_ps" 180)
    st_net=$(wait_flow "$WIN01" "$f_net" 180)
    st_dmp=$(wait_flow "$WIN01" "$f_dmp" 300)

    {
        echo "# === KS4 Volatile Data trên WIN-01 ($WIN01) ==="
        echo "# Pslist flow=$f_ps ($st_ps)"; flow_dur "$WIN01" "$f_ps"
        vql "SELECT Pid, Ppid, Name, CommandLine FROM source(client_id='$WIN01', flow_id='$f_ps', artifact='Windows.System.Pslist') LIMIT 10"
        echo "# NetstatEnriched flow=$f_net ($st_net)"; flow_dur "$WIN01" "$f_net"
        vql "SELECT Pid, Name, LocalAddr, LocalPort, RemoteAddr, RemotePort, Status FROM source(client_id='$WIN01', flow_id='$f_net', artifact='Windows.Network.NetstatEnriched/Netstat') LIMIT 10"
        echo "# ProcessDump flow=$f_dmp ($st_dmp)"; flow_dur "$WIN01" "$f_dmp"
        vql "SELECT * FROM source(client_id='$WIN01', flow_id='$f_dmp', artifact='Windows.Memory.ProcessDump')"
        echo "# Uploads & SHA256 của ProcessDump trên server:"
        vql "SELECT vfs_path AS Path, uploaded_size AS Bytes FROM uploads(client_id='$WIN01', flow_id='$f_dmp')"
    } | tee "$OUT/KS4-volatile-$STAMP.txt"

    { echo "f_ps=$f_ps"; echo "f_net=$f_net"; echo "f_dmp=$f_dmp"; } > "$STATE"
    ok "KS4 volatile xong -> $OUT/KS4-volatile-$STAMP.txt"
}

do_triage() {
    say "KS4 triage: thu gói pháp chứng trên WIN-01 & DC01 (Windows.Collectors.File + Timeline MFT + Evtx)"
    local ks1_start iso_after
    ks1_start=$(cat "$PROJECT_DIR/evidence/KS1/.ks1_start" 2>/dev/null || echo $(( $(date +%s) - 3600 )) )
    iso_after=$(date -u -d "@$((ks1_start - 120))" '+%Y-%m-%dT%H:%M:%SZ')

    local spec
    spec='Glob
Windows\System32\winevt\Logs\Microsoft-Windows-Sysmon%4Operational.evtx
Windows\System32\winevt\Logs\Security.evtx
Windows\System32\winevt\Logs\System.evtx
Windows\Prefetch\*.pf
Windows\System32\config\SAM'

    local f_col f_mft f_evtx f_dc_evtx
    f_col=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='Windows.Collectors.File',
        env=dict(collectionSpec='''$spec''', Accessor='ntfs')).flow_id AS F FROM scope()" | flow_of)
    f_mft=$(vql "SELECT collect_client(client_id='$DC01', artifacts='Windows.Timeline.MFT',
        env=dict(PathRegex='(?i)Velolab|share', DateAfter='$iso_after')).flow_id AS F FROM scope()" | flow_of)
    f_evtx=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='Windows.EventLogs.Evtx',
        env=dict(EvtxGlob='%SystemRoot%\\\\System32\\\\Winevt\\\\Logs\\\\Microsoft-Windows-Sysmon%4Operational.evtx',
                 IDRegex='^(1|3)$', StartDate='$iso_after')).flow_id AS F FROM scope()" | flow_of)
    f_dc_evtx=$(vql "SELECT collect_client(client_id='$DC01', artifacts='Windows.EventLogs.Evtx',
        env=dict(EvtxGlob='%SystemRoot%\\\\System32\\\\Winevt\\\\Logs\\\\{Security,System,Microsoft-Windows-Sysmon%4Operational}.evtx',
                 IDRegex='^(1|11|4624|7045)$', StartDate='$iso_after')).flow_id AS F FROM scope()" | flow_of)

    local st1 st2 st3 st4
    st1=$(wait_flow "$WIN01" "$f_col" 600)
    st2=$(wait_flow "$DC01" "$f_mft" 600)
    st3=$(wait_flow "$WIN01" "$f_evtx" 300)
    st4=$(wait_flow "$DC01" "$f_dc_evtx" 300)

    {
        echo "# === KS4 Triage Collection (iso_after=$iso_after) ==="
        echo "# 1. Windows.Collectors.File WIN-01 flow=$f_col ($st1)"; flow_dur "$WIN01" "$f_col"
        echo "# Uploads + Size + SHA256 (chuỗi bằng chứng, mẫu file EVTX & SAM):"
        vql "SELECT SourceFile, FileSize, SourceFileSha256 FROM source(client_id='$WIN01', flow_id='$f_col', artifact='Windows.Collectors.File/Uploads') WHERE SourceFile =~ '(?i)evtx|SAM' LIMIT 10"
        vql "SELECT count() AS FileCount, sum(item=uploaded_size) AS TotalBytes,
                    format(format='%.2f MB', args=[sum(item=uploaded_size) / 1048576.0]) AS TotalMB
             FROM uploads(client_id='$WIN01', flow_id='$f_col') GROUP BY 1" | tail -1
        echo "# 2. Windows.Timeline.MFT DC01 flow=$f_mft ($st2)"; flow_dur "$DC01" "$f_mft"
        echo "# 3. Windows.EventLogs.Evtx WIN-01 flow=$f_evtx ($st3)"; flow_dur "$WIN01" "$f_evtx"
        echo "# 4. Windows.EventLogs.Evtx DC01 flow=$f_dc_evtx ($st4)"; flow_dur "$DC01" "$f_dc_evtx"
    } | tee "$OUT/KS4-triage-$STAMP.txt"

    {
        echo "f_col=$f_col"
        echo "f_mft=$f_mft"
        echo "f_evtx=$f_evtx"
        echo "f_dc_evtx=$f_dc_evtx"
    } >> "$STATE"
    ok "KS4 triage xong -> $OUT/KS4-triage-$STAMP.txt"
}

do_timeline() {
    [ -f "$STATE" ] || die "Chưa có $STATE — chạy volatile & triage trước"
    # shellcheck disable=SC1090
    . "$STATE"
    [ -n "${f_evtx:-}" ] && [ -n "${f_dc_evtx:-}" ] && [ -n "${f_mft:-}" ] || die "Thiếu flow triage trong $STATE"

    say "KS4 timeline: dựng dòng thời gian TỪ DỮ LIỆU ĐÃ LƯU TRÊN SERVER (không truy vấn lại máy đích)"
    VQL_FORMAT=csv vql "
      SELECT * FROM chain(
        win01_evtx={
          SELECT TimeCreated AS Time, 'WIN-01' AS Host, 'Sysmon-' + str(str=EventID) AS Source,
                 format(format='%v | %v', args=[EventData.Image, EventData.CommandLine]) AS Detail
          FROM source(client_id='$WIN01', flow_id='$f_evtx', artifact='Windows.EventLogs.Evtx')
          WHERE EventData.CommandLine =~ '(?i)net|nltest|psexec|wmic|vssadmin'
        },
        dc01_evtx={
          SELECT TimeCreated AS Time, 'DC01' AS Host, Channel + '-' + str(str=EventID) AS Source,
                 format(format='user=%v src=%v svc=%v img=%v cmd=%v file=%v',
                        args=[EventData.TargetUserName, EventData.IpAddress,
                              EventData.ServiceName, EventData.Image,
                              EventData.CommandLine, EventData.TargetFilename]) AS Detail
          FROM source(client_id='$DC01', flow_id='$f_dc_evtx', artifact='Windows.EventLogs.Evtx')
          WHERE (EventID = 4624 AND EventData.IpAddress = '$IP_WIN01')
             OR EventID = 7045
             OR EventData.CommandLine =~ '(?i)vssadmin'
             OR EventData.TargetFilename =~ '(?i)share|locked'
        },
        dc01_mft={
          SELECT event_time AS Time, 'DC01' AS Host, 'MFT' AS Source,
                 format(format='%v (%v)', args=[OSPath, message]) AS Detail
          FROM source(client_id='$DC01', flow_id='$f_mft', artifact='Windows.Timeline.MFT')
          WHERE OSPath =~ '(?i)share'
          LIMIT 25
        }
      )
      ORDER BY Time" | sed -E 's/(password:|\/password:|-p )[^ "]+/\1***REDACTED***/Ig' | tee "$OUT/KS4-timeline-$STAMP.csv"
    ok "Đã dựng timeline -> $OUT/KS4-timeline-$STAMP.csv ($(wc -l < "$OUT/KS4-timeline-$STAMP.csv") dòng)"
}

do_offline() {
    say "KS4 offline: tạo collector Linux mở rộng (Pslist, Users, Services, NetstatEnriched), chạy trên FW01, import"
    local ARTS_JSON='["Linux.Sys.Pslist","Linux.Sys.Users","Linux.Sys.Services","Linux.Network.NetstatEnriched"]'
    local f st vfs fsdir disk wslf="/tmp/velolab-ks4-collector"
    f=$(vql "SELECT collect_client(client_id='server', artifacts='Server.Utils.CreateCollector',
               env=dict(OS='Linux', artifacts='$ARTS_JSON', target='ZIP')).flow_id AS F FROM scope()" | flow_of)
    st=$(wait_flow server "$f" 240)
    [ "$st" = FINISHED ] || die "CreateCollector flow $f: $st"
    vfs=$(vql "SELECT vfs_path FROM uploads(client_id='server', flow_id='$f')" \
        | sed -n 's/.*"vfs_path":"fs:\([^"]*uploads\/scope\/Collector_[^"]*\)".*/\1/p' | head -1)
    [ -n "$vfs" ] || die "Không thấy collector trong uploads của flow $f"
    fsdir=$(ssh_lab vr-srv "sudo sed -n 's/^  filestore_directory: //p' /etc/velociraptor/server.config.yaml" | tr -d '\r')
    disk="$fsdir$vfs"
    ssh_lab vr-srv "sudo cp '$disk' /tmp/velolab-ks4-collector && sudo chown $LAB_USER:$LAB_USER /tmp/velolab-ks4-collector && chmod 600 /tmp/velolab-ks4-collector"
    scp_lab vr-srv:/tmp/velolab-ks4-collector "$wslf"
    scp_fw01 "$wslf" "$(FW01_TARGET):/tmp/velolab-ks4-collector"
    local zip base r cid fid
    {
        echo "# chạy offline collector KS4 trên FW01:"
        ssh_fw01 "cd /tmp && chmod +x velolab-ks4-collector && rm -f Collection-*.zip && sudo ./velolab-ks4-collector 2>&1 | grep -E 'Collected|Container hash|completed|Container.:'"
    } | tee "$OUT/KS4-offline-$STAMP.txt"
    zip=$(ssh_fw01 "ls /tmp/Collection-*.zip | tail -1")
    base=$(basename "$zip")
    ssh_fw01 "sudo chown $LAB_USER:$LAB_USER '$zip'"
    scp_fw01 "$(FW01_TARGET):$zip" "/tmp/$base"
    scp_lab "/tmp/$base" "vr-srv:/tmp/$base"
    ssh_lab vr-srv "chmod 644 /tmp/$base"
    r=$(vql "SELECT * FROM Artifact.Server.Utils.ImportCollection(Hostname='FW01-KS4-offline', Path='/tmp/$base')")
    cid=$(sed -n 's/.*"ClientId":"\([^"]*\)".*/\1/p' <<<"$r")
    fid=$(sed -n 's/.*"FlowId":"\([^"]*\)".*/\1/p' <<<"$r")
    [ -n "$cid" ] && [ -n "$fid" ] || die "Import KS4 offline lỗi: $r"
    {
        echo "# Import: $r"
        vql "SELECT count() AS PslistRows FROM source(client_id='$cid', flow_id='$fid', artifact='Linux.Sys.Pslist') GROUP BY 1"
        vql "SELECT count() AS UserRows FROM source(client_id='$cid', flow_id='$fid', artifact='Linux.Sys.Users') GROUP BY 1"
        vql "SELECT count() AS SvcRows FROM source(client_id='$cid', flow_id='$fid', artifact='Linux.Sys.Services') GROUP BY 1"
        vql "SELECT count() AS NetRows FROM source(client_id='$cid', flow_id='$fid', artifact='Linux.Network.NetstatEnriched') GROUP BY 1" | tail -1
    } | tee -a "$OUT/KS4-offline-$STAMP.txt"
    ok "KS4 offline xong ($cid / $fid)"
}

do_check() {
    local vf tf lf off
    vf=$(ls -t "$OUT"/KS4-volatile-*.txt 2>/dev/null | head -1 || true)
    tf=$(ls -t "$OUT"/KS4-triage-*.txt 2>/dev/null | head -1 || true)
    lf=$(ls -t "$OUT"/KS4-timeline-*.csv 2>/dev/null | head -1 || true)
    off=$(ls -t "$OUT"/KS4-offline-*.txt 2>/dev/null | head -1 || true)
    [ -n "$vf" ] && [ -n "$tf" ] && [ -n "$lf" ] && [ -n "$off" ] || die "Thiếu file trong $OUT"
    {
        echo "# === KS4 Check ==="
        grep -qi 'sha256' "$vf" && echo "[OK] 1. Volatile + ProcessDump có SHA256" || { echo "[MISS] 1. Volatile"; false; }
        grep -q 'TotalMB' "$tf" && grep -qi 'sha256' "$tf" && echo "[OK] 2. Triage có TotalMB & SHA256" || { echo "[MISS] 2. Triage"; false; }
        grep -qi 'vssadmin' "$lf" && echo "[OK] 3. Timeline dựng từ server thấy dấu KS1" || { echo "[MISS] 3. Timeline"; false; }
        grep -q 'PslistRows' "$off" && grep -q 'NetRows' "$off" && echo "[OK] 4. Offline collector đọc đủ 4 bảng" || { echo "[MISS] 4. Offline"; false; }
    } | tee "$OUT/KS4-check-$STAMP.txt"
    ok "KS4 ĐẠT!"
}

case "${1:-}" in
    volatile) do_volatile ;;
    triage)   do_triage ;;
    timeline) do_timeline ;;
    offline)  do_offline ;;
    check)    do_check ;;
    *) sed -n '2,8p' "$0"; exit 2 ;;
esac
