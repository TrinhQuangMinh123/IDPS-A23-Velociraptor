#!/usr/bin/env bash
# T2.1-T2.4, V2.2 (KB1): chạy các ô VQL của design.md KB1 qua API client (như notebook), ghi kết
# quả vào evidence/KB1/. Ô 6 và V2.2 cần WIN-01 online; script mở một PowerShell trên WIN-01 qua
# VMware Tools để có tiến trình cho FindPowerShell tìm.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KB1"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
WIN01=$(client_of WIN-01)
[ -n "$WIN01" ] || die "Chưa thấy client WIN-01"

say "Ô 1: info() trên server"
vql "SELECT * FROM info()" | tee "$OUT/o1-info-$STAMP.jsonl"

say "Ô 2: pslist() lọc theo tên"
vql "SELECT Pid, Name, Exe FROM pslist() WHERE Name =~ 'velociraptor'" | tee "$OUT/o2-pslist-$STAMP.jsonl"

# Ô 3: cùng một truy vấn, procs là LET = (lười, chạy lại pslist() mỗi lần dùng) và LET <= (chạy
# một lần). CLI không in thời gian chạy nên đo trên server bằng đồng hồ của WSL, trừ thời gian của
# SELECT 1; trên WIN-01 thì đọc thời gian và PluginsCalled từ log flow.
q3() {   # $1 = hoặc <=
    printf '%s\n' "LET procs $1 SELECT Pid, Ppid, Name FROM pslist()" \
        "LET parent(P) = SELECT Name FROM procs WHERE Pid = P" \
        "SELECT Pid, Name, parent(P=Ppid)[0].Name AS ParentName FROM procs"
}
say "Ô 3: LET = so với LET <= trên server"
{
    s=$(date +%s.%N); vql "SELECT 1 FROM scope()" >/dev/null; e=$(date +%s.%N)
    echo "nền SELECT 1: $(echo "$e - $s" | bc) s"
    for k in "=" "<=" "=" "<="; do
        s=$(date +%s.%N); n=$(vql "$(q3 "$k")" | grep -c '"ParentName":"' || true); e=$(date +%s.%N)
        echo "LET procs $k : $n hàng có ParentName, $(echo "$e - $s" | bc) s"
    done
} | tee "$OUT/o3-server-$STAMP.txt"

say "Ô 3: LET = so với LET <= trên WIN-01 (Generic.Client.VQL, đọc log flow)"
for k in "=" "<="; do
    f=$(vql "SELECT collect_client(client_id='$WIN01', artifacts='Generic.Client.VQL',
               env=dict(Command='''$(q3 "$k")''')).flow_id AS F FROM scope()" | flow_of)
    st=$(wait_flow "$WIN01" "$f")
    {
        echo "# LET procs $k, flow $f, $st"
        vql "SELECT total_collected_rows AS Rows, execution_duration / 1000000 AS DurationMs FROM flows(client_id='$WIN01', flow_id='$f')"
        vql "SELECT message FROM flow_logs(client_id='$WIN01', flow_id='$f') WHERE message =~ 'done after|Query Stats'"
    } | tee -a "$OUT/o3-win01-$STAMP.txt"
done

say "Ô 4: foreach + hash() trên /etc/cron*, so với sha256sum"
vql "SELECT * FROM foreach(
       row={ SELECT OSPath FROM glob(globs='/etc/cron*/*') WHERE NOT IsDir },
       query={ SELECT OSPath, hash(path=OSPath).SHA256 AS SHA256 FROM scope() })" | tee "$OUT/o4-cron-hash-$STAMP.jsonl"
ssh_lab vr-srv 'sha256sum /etc/cron.daily/logrotate' | tee "$OUT/o4-sha256sum-$STAMP.txt"
h=$(cut -d' ' -f1 "$OUT/o4-sha256sum-$STAMP.txt")
grep -q "\"OSPath\":\"/etc/cron.daily/logrotate\",\"SHA256\":\"$h\"" "$OUT/o4-cron-hash-$STAMP.jsonl" \
    && ok "SHA256 của /etc/cron.daily/logrotate trùng sha256sum" || warn "SHA256 lệch sha256sum"

# Ô 5: Ubuntu 24.04 ghi syslog giờ ISO 8601 nên %{SYSLOGLINE} (giờ kiểu "Oct 22 09:37:00") ra null.
# Server chạy bằng user velociraptor, phải thuộc nhóm adm mới đọc được /var/log/syslog.
say "Ô 5: parse_lines() + grok() trên /var/log/syslog"
{
    echo "# %{SYSLOGLINE}"
    vql "SELECT grok(grok='%{SYSLOGLINE}', data=Line) AS Parsed FROM parse_lines(filename='/var/log/syslog') LIMIT 5"
    echo "# %{TIMESTAMP_ISO8601}"
    vql "SELECT grok(grok='%{TIMESTAMP_ISO8601:timestamp} %{SYSLOGHOST:logsource} %{SYSLOGPROG}: %{GREEDYDATA:message}',
                data=Line) AS Parsed FROM parse_lines(filename='/var/log/syslog') LIMIT 5"
} | tee "$OUT/o5-syslog-grok-$STAMP.jsonl"

say "Ô 6: mở PowerShell trên WIN-01, thu thập Custom.Velolab.FindPowerShell"
# shellcheck disable=SC1091
. "$BUILD_DIR/secrets.env"
GUEST_USER=Administrator GUEST_PASS="$WIN_PASS" vmrun_guest runProgramInGuest "$VM_ROOT_WIN\\WIN-01\\WIN-01.vmx" -noWait \
    'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -NoProfile -Command 'Start-Sleep 600'
collect_fps() {   # $1 regex, $2 tên file
    local f st
    f=$(vql "SELECT collect_client(client_id='$WIN01', artifacts=['Custom.Velolab.FindPowerShell'],
               env=dict(ProcessRegex='$1')).flow_id AS F FROM scope()" | flow_of)
    st=$(wait_flow "$WIN01" "$f")
    {
        echo "# ProcessRegex=$1, flow $f, $st"
        vql "SELECT total_collected_rows AS Rows FROM flows(client_id='$WIN01', flow_id='$f')"
        vql "SELECT level, message FROM flow_logs(client_id='$WIN01', flow_id='$f')"
        vql "SELECT * FROM source(client_id='$WIN01', flow_id='$f', artifact='Custom.Velolab.FindPowerShell')"
    } | tee "$OUT/$2-$STAMP.txt"
}
collect_fps 'powershell|cmd' o6-findpowershell
grep '"Name":"powershell.exe"' "$OUT/o6-findpowershell-$STAMP.txt" | grep -q '"ParentName":"' \
    && ok "Có hàng powershell.exe với ParentName" || warn "Không có hàng powershell.exe có ParentName"

say "V2.2: ProcessRegex không khớp tiến trình nào"
collect_fps 'khongcotientrinhnay' V2.2-findpowershell-empty
grep -q '"Rows":0' "$OUT/V2.2-findpowershell-empty-$STAMP.txt" && ! grep -q '"level":"ERROR"' "$OUT/V2.2-findpowershell-empty-$STAMP.txt" \
    && ok "Flow xong, 0 hàng, không có log ERROR" || warn "V2.2 không như mong đợi, xem $OUT/V2.2-findpowershell-empty-$STAMP.txt"
