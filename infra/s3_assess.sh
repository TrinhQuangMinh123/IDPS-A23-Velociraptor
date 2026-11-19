#!/usr/bin/env bash
# KS3 (Buổi A): Đánh giá xâm nhập khi không có cảnh báo nào (Compromise Assessment + Stacking).
# Đặt 5 mục persistence/thực thi vô hại trên WIN-01 (và DC01), giữ WIN-02 sạch làm máy chuẩn,
# rồi hunt toàn mạng Windows + lọc stacking bằng VQL để tìm lại đủ 5/5 mục.
#   ./s3_assess.sh plant     đặt 5 mục trên WIN-01 và DC01 (WIN-02 giữ sạch)
#   ./s3_assess.sh hunt      tạo hunt nhiều artifact (os='windows') và chờ cả 3 máy xong
#   ./s3_assess.sh stack     chạy các truy vấn VQL stacking so với WIN-02, lưu evidence/KS3/
#   ./s3_assess.sh check     kiểm tiêu chí đạt KS3 (đủ 5/5 mục, WIN-02 sạch, số dương tính giả)
#   ./s3_assess.sh clean     dọn sạch 5 mục trên WIN-01 và DC01
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KS3"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
HUNT_FILE="$OUT/.last_hunt"

TASKS=Windows.System.TaskScheduler
TASKS_SRC=Windows.System.TaskScheduler/Analysis
SVCS=Windows.System.Services
WMIP=Windows.Persistence.PermanentWMIEvents
ADMS=Windows.System.LocalAdmins
USERS=Windows.Sys.AllUsers
PREF=Windows.Forensics.Prefetch

hunt_id_of() { sed -n 's/.*"H":"\([^"]*\)".*/\1/p'; }
winps() { "$INFRA_DIR/win_build.sh" ps "$1" "$INFRA_DIR/remote/win/$2" "${@:3}"; }

windows_online() {
    vql "SELECT client_id, os_info.hostname AS Host, now() - last_seen_at / 1000000 < 300 AS Online
         FROM clients() WHERE os_info.system = 'windows'"
}
need_windows_online() {
    local w h; w=$(windows_online); echo "$w"
    for h in WIN-01 WIN-02 DC01; do
        grep "\"Host\":\"$h\"" <<<"$w" | grep -q '"Online":true' \
            || die "$h không online trong 5 phút qua (bật máy rồi chạy lại)"
    done
}

wait_hunt() {
    local i n=0
    for i in $(seq $(( $3 / 10 ))); do
        n=$(vql "SELECT stats.total_finished_clients AS N FROM hunts(hunt_id='$1')" | tr -dc 0-9)
        [ "${n:-0}" -ge "$2" ] && break
        sleep 10
    done
    echo "${n:-0}"
}

do_plant() {
    say "KS3 plant: đặt 5 mục persistence/thực thi vô hại trên WIN-01 và DC01 (WIN-02 giữ sạch)"
    local tmp_pass
    tmp_pass="$(openssl rand -base64 15 | tr -dc 'A-Za-z0-9' | head -c 12)Aa!9"
    {
        echo "# === WIN-01 ==="
        winps win01 ks3_plant.ps1 plant "$tmp_pass"
        echo "# === DC01 ==="
        winps dc01 ks3_plant.ps1 plant "$tmp_pass"
        echo "# === WIN-02 (đối chứng sạch) ==="
        winps win02 ks3_plant.ps1 check
    } | tee "$OUT/KS3-plant-$STAMP.txt"
    ok "Đã đặt 5 mục trên WIN-01 & DC01; kiểm WIN-02 sạch"
}

do_hunt() {
    need_windows_online | tee "$OUT/KS3-online-$STAMP.txt"
    say "KS3 hunt: tạo hunt 6 artifact trên os='windows' (TaskScheduler, Services, PermanentWMIEvents, LocalAdmins, AllUsers, Prefetch)"
    local hid
    hid=$(vql "SELECT hunt(
        description='KS3 - Compromise Assessment Sweep',
        artifacts=['$TASKS','$SVCS','$WMIP','$ADMS','$USERS','$PREF'],
        spec=dict(
            \`$SVCS\`=dict(Calculate_hashes='Y', CertificateInfo='Y')
        ),
        os='windows',
        expires=now() + 7200).HuntId AS H FROM scope()" | hunt_id_of)
    [ -n "$hid" ] || die "Không tạo được hunt KS3"
    echo "$hid" > "$HUNT_FILE"
    say "Hunt ID: $hid — chờ 3/3 máy Windows xong (tối đa 10 phút)..."
    local n
    n=$(wait_hunt "$hid" 3 600)
    say "Đã xong $n/3 máy"
    {
        echo "# Hunt ID: $hid"
        vql "SELECT stats.total_clients_scheduled AS Scheduled, stats.total_finished_clients AS Finished,
                    stats.total_clients_with_errors AS Errors FROM hunts(hunt_id='$hid')"
        vql "LET h <= SELECT create_time FROM hunts(hunt_id='$hid')
             SELECT Flow.client_id AS ClientId, Flow.state AS State,
                    (Flow.active_time - h[0].create_time) / 1000000 AS Seconds
             FROM hunt_flows(hunt_id='$hid')"
    } | tee "$OUT/KS3-hunt-$STAMP.txt"
    [ "${n:-0}" -ge 3 ] || warn "Chỉ $n/3 máy xong trong thời gian chờ"
    ok "Hunt $hid xong. Chạy tiếp: ./s3_assess.sh stack"
}

do_stack() {
    local hid
    hid=$(cat "$HUNT_FILE" 2>/dev/null || true)
    [ -n "$hid" ] || die "Chưa có $HUNT_FILE — chạy ./s3_assess.sh hunt trước"
    say "KS3 stack: phân tích tầng 1 (tổng) -> tầng 2 (vắng trên WIN-02) -> tầng 3 (lọc chữ ký/đường dẫn) cho hunt $hid"

    # 1. Scheduled Tasks stacking (source tên là Windows.System.TaskScheduler/Analysis)
    VQL_FORMAT=csv vql "
      LET all_tasks <= SELECT Fqdn, TaskName, Command, Arguments, UserId, Authenticode.Trusted AS Trusted
        FROM hunt_results(hunt_id='$hid', artifact='$TASKS_SRC')
      LET win02_tasks <= SELECT TaskName FROM all_tasks WHERE Fqdn =~ '^WIN-02'
      SELECT TaskName, Command, UserId, Trusted,
             join(array=enumerate(items=Fqdn), sep='; ') AS Hosts, count(items=Fqdn) AS HostCount
      FROM all_tasks
      WHERE NOT (TaskName IN win02_tasks.TaskName)
      GROUP BY TaskName, Command, UserId, Trusted
      ORDER BY HostCount" > "$OUT/KS3-stack-tasks-$STAMP.csv"

    # 2. Services stacking (distinct by Fqdn per service, compare vs WIN-02 + Authenticode)
    VQL_FORMAT=csv vql "
      LET svc_per_host <= SELECT Fqdn, Name, DisplayName, PathName, AbsoluteExePath,
                                 HashServiceExe.SHA256 AS SHA256,
                                 CertinfoServiceExe.Trusted AS Trusted
        FROM hunt_results(hunt_id='$hid', artifact='$SVCS')
        GROUP BY Fqdn, Name
      LET win02_svcs <= SELECT Name FROM svc_per_host WHERE Fqdn =~ '^WIN-02'
      SELECT Name, DisplayName, AbsoluteExePath, SHA256, Trusted,
             join(array=enumerate(items=Fqdn), sep='; ') AS Hosts, count(items=Fqdn) AS HostCount
      FROM svc_per_host
      WHERE NOT (Name IN win02_svcs.Name)
      GROUP BY Name, DisplayName, AbsoluteExePath, SHA256, Trusted
      ORDER BY HostCount" > "$OUT/KS3-stack-services-$STAMP.csv"

    # 3. Permanent WMI Event Subscriptions (so với WIN-02: SCM Event Log Filter là mặc định)
    VQL_FORMAT=csv vql "
      LET wmi <= SELECT Fqdn, Namespace,
                        FilterDetails.Name AS FilterName,
                        FilterDetails.Query AS FilterQuery,
                        ConsumerDetails.Name AS ConsumerName,
                        ConsumerDetails.CommandLineTemplate AS CommandLine
        FROM hunt_results(hunt_id='$hid', artifact='$WMIP')
      LET win02_wmi <= SELECT FilterName FROM wmi WHERE Fqdn =~ '^WIN-02'
      SELECT FilterName, FilterQuery, ConsumerName, CommandLine,
             join(array=enumerate(items=Fqdn), sep='; ') AS Hosts, count(items=Fqdn) AS HostCount
      FROM wmi
      WHERE NOT (FilterName IN win02_wmi.FilterName)
      GROUP BY FilterName, FilterQuery, ConsumerName, CommandLine" > "$OUT/KS3-stack-wmi-$STAMP.csv"

    # 4. LocalAdmins + AllUsers stacking vs WIN-02 (bỏ tiền tố hostname bằng split trên '\')
    VQL_FORMAT=csv vql "
      LET admins <= SELECT Fqdn, Name, split(string=Name, sep_string='\\\\')[-1] AS Account, PrincipalSource
        FROM hunt_results(hunt_id='$hid', artifact='$ADMS')
      LET win02_adm <= SELECT Account FROM admins WHERE Fqdn =~ '^WIN-02'
      SELECT Account, PrincipalSource, join(array=enumerate(items=Fqdn), sep='; ') AS Hosts, count(items=Fqdn) AS HostCount
      FROM admins
      WHERE NOT (Account IN win02_adm.Account)
      GROUP BY Account, PrincipalSource" > "$OUT/KS3-stack-admins-$STAMP.csv"

    VQL_FORMAT=csv vql "
      LET users <= SELECT Fqdn, Name, Description, Uid
        FROM hunt_results(hunt_id='$hid', artifact='$USERS')
      LET win02_u <= SELECT Name FROM users WHERE Fqdn =~ '^WIN-02'
      SELECT Name, Description, join(array=enumerate(items=Fqdn), sep='; ') AS Hosts, count(items=Fqdn) AS HostCount
      FROM users
      WHERE NOT (Name IN win02_u.Name)
      GROUP BY Name, Description" > "$OUT/KS3-stack-users-$STAMP.csv"

    # 5. Prefetch stacking (executable / Public path, vs WIN-02)
    VQL_FORMAT=csv vql "
      LET pf <= SELECT Fqdn, Executable, ExecutableDosPath, RunCount, PrefetchFileName
        FROM hunt_results(hunt_id='$hid', artifact='$PREF')
      LET win02_pf <= SELECT Executable FROM pf WHERE Fqdn =~ '^WIN-02'
      SELECT Executable, ExecutableDosPath, join(array=enumerate(items=Fqdn), sep='; ') AS Hosts, count(items=Fqdn) AS HostCount
      FROM pf
      WHERE NOT (Executable IN win02_pf.Executable)
      GROUP BY Executable, ExecutableDosPath
      ORDER BY HostCount" > "$OUT/KS3-stack-prefetch-$STAMP.csv"

    # Tổng hợp số đếm qua từng tầng lọc (tầng 1: tổng thô -> tầng 2: vắng trên WIN-02 -> tầng 3: lọc sâu/nhạy cảm)
    {
        echo "# === Thống kê lọc nhiễu KS3 (hunt $hid) ==="
        for a in "$TASKS_SRC" "$SVCS" "$WMIP" "$ADMS" "$USERS" "$PREF"; do
            vql "SELECT '$a' AS Artifact, count() AS RawRows FROM hunt_results(hunt_id='$hid', artifact='$a') GROUP BY 1"
        done
        echo "# --- Tầng 2 (vắng trên WIN-02) & Tầng 3 (lọc chữ ký / đường dẫn user-writable) ---"
        echo "Tasks_sau_stack=$(($(wc -l < "$OUT/KS3-stack-tasks-$STAMP.csv") - 1))"
        echo "Tasks_unsigned_hoac_ProgramData=$(grep -ciE 'untrusted|unsigned|ProgramData|Users\\Public' "$OUT/KS3-stack-tasks-$STAMP.csv" || true)"
        echo "Services_sau_stack=$(($(wc -l < "$OUT/KS3-stack-services-$STAMP.csv") - 1))"
        echo "Services_unsigned=$(grep -ciE 'untrusted|unsigned|ProgramData' "$OUT/KS3-stack-services-$STAMP.csv" || true)"
        echo "WMI_sau_stack=$(($(wc -l < "$OUT/KS3-stack-wmi-$STAMP.csv") - 1))"
        echo "LocalAdmins_sau_stack=$(($(wc -l < "$OUT/KS3-stack-admins-$STAMP.csv") - 1))"
        echo "AllUsers_sau_stack=$(($(wc -l < "$OUT/KS3-stack-users-$STAMP.csv") - 1))"
        echo "Prefetch_sau_stack=$(($(wc -l < "$OUT/KS3-stack-prefetch-$STAMP.csv") - 1))"
        echo "Prefetch_Public_or_ProgramData=$(grep -ciE 'USERS\\PUBLIC|PROGRAMDATA' "$OUT/KS3-stack-prefetch-$STAMP.csv" || true)"
    } | tee "$OUT/KS3-stack-summary-$STAMP.txt"
    ok "Đã lưu CSV và bảng tóm tắt vào $OUT/"
}

do_check() {
    local hid
    hid=$(cat "$HUNT_FILE" 2>/dev/null || true)
    [ -n "$hid" ] || die "Chưa có $HUNT_FILE — chạy ./s3_assess.sh hunt trước"
    local latest_sum
    latest_sum=$(ls -t "$OUT"/KS3-stack-summary-*.txt 2>/dev/null | head -1 || true)
    [ -n "$latest_sum" ] || die "Chưa chạy stack"

    say "KS3 check: kiểm tìm đủ 5/5 mục trên hunt $hid"
    local t_csv s_csv w_csv a_csv u_csv p_csv
    t_csv=$(ls -t "$OUT"/KS3-stack-tasks-*.csv | head -1)
    s_csv=$(ls -t "$OUT"/KS3-stack-services-*.csv | head -1)
    w_csv=$(ls -t "$OUT"/KS3-stack-wmi-*.csv | head -1)
    a_csv=$(ls -t "$OUT"/KS3-stack-admins-*.csv | head -1)
    u_csv=$(ls -t "$OUT"/KS3-stack-users-*.csv | head -1)
    p_csv=$(ls -t "$OUT"/KS3-stack-prefetch-*.csv | head -1)

    local hits=0
    {
        echo "# === KS3 Check ($hid) ==="
        if grep -qi 'VelolabUpdater' "$t_csv"; then echo "[OK] 1. Task VelolabUpdater"; grep -i 'VelolabUpdater' "$t_csv"; hits=$((hits+1)); else echo "[MISS] 1. Task VelolabUpdater"; fi
        if grep -qi 'VelolabSvc' "$s_csv"; then echo "[OK] 2. Service VelolabSvc"; grep -i 'VelolabSvc' "$s_csv"; hits=$((hits+1)); else echo "[MISS] 2. Service VelolabSvc"; fi
        if grep -qi 'VelolabFilter' "$w_csv"; then echo "[OK] 3. WMI VelolabFilter"; grep -i 'VelolabFilter' "$w_csv"; hits=$((hits+1)); else echo "[MISS] 3. WMI VelolabFilter"; fi
        if grep -qi 'svc_backup' "$a_csv" || grep -qi 'svc_backup' "$u_csv"; then
            echo "[OK] 4. Admin/User svc_backup"
            grep -i 'svc_backup' "$a_csv" "$u_csv" || true
            hits=$((hits+1))
        else echo "[MISS] 4. Admin/User svc_backup"; fi
        if grep -qi 'VELOLAB_RUN' "$p_csv"; then echo "[OK] 5. Prefetch VELOLAB_RUN.EXE"; grep -i 'VELOLAB_RUN' "$p_csv"; hits=$((hits+1)); else echo "[MISS] 5. Prefetch VELOLAB_RUN.EXE"; fi
        echo "Tong_muc_tim_duoc=$hits/5"
        echo "# Kiểm WIN-02 sạch (không có dòng nào mang Velolab/svc_backup trên WIN-02):"
        vql "SELECT Fqdn, TaskName FROM hunt_results(hunt_id='$hid', artifact='$TASKS_SRC') WHERE Fqdn =~ '^WIN-02' AND TaskName =~ 'Velolab'"
        vql "SELECT Fqdn, Name FROM hunt_results(hunt_id='$hid', artifact='$SVCS') WHERE Fqdn =~ '^WIN-02' AND Name =~ 'Velolab'"
    } | tee "$OUT/KS3-check-$STAMP.txt"
    hits=$(grep -c '^\[OK\]' "$OUT/KS3-check-$STAMP.txt" || true)
    [ "$hits" = 5 ] && ok "KS3 ĐẠT: tìm đủ 5/5 mục!" || die "KS3 mới tìm được $hits/5 mục"
}

do_clean() {
    say "KS3 clean: gỡ 5 mục trên WIN-01 và DC01"
    {
        winps win01 ks3_plant.ps1 clean
        winps dc01 ks3_plant.ps1 clean
    } | tee "$OUT/KS3-clean-$STAMP.txt"
    ok "Đã dọn sạch KS3 trên WIN-01 và DC01"
}

case "${1:-}" in
    plant) do_plant ;;
    hunt)  do_hunt ;;
    stack) do_stack ;;
    check) do_check ;;
    clean) do_clean ;;
    *) sed -n '2,10p' "$0"; exit 2 ;;
esac
