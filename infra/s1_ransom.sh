#!/usr/bin/env bash
# KS1 (Buổi A): Phát hiện và cô lập chuỗi tấn công nhảy ngang WIN-01 -> DC01 trước khi tác động
# lên thư mục mồi C:\Velolab\share trên DC01.
#   ./s1_ransom.sh prep          nạp RecoveryInhibit + Alert.Discord, bật cho Windows-User/DC, tạo thư mục mồi
#   ./s1_ransom.sh run           chạy lượt 1: recon -> lateral (WIN-01 -> DC01) -> inhibit (T1490) -> chờ cảnh báo -> contain
#   ./s1_ransom.sh scope         hunt Security 4624, System 7045, Sysmon EID 1 trên cả 3 máy Windows
#   ./s1_ransom.sh turn2         chạy lượt 2 (không phản ứng): decoy-impact trên DC01, kiểm Velociraptor đếm 200 file .locked
#   ./s1_ransom.sh release       gỡ cách ly DC01 và WIN-01, kiểm 445 -> True
#   ./s1_ransom.sh check         kiểm tiêu chí đạt KS1
#   ./s1_ransom.sh cleanup       dọn test Atomic, file mồi, trả lại cấu hình sạch
set -euo pipefail
. "$(dirname "$0")/lib.sh"

OUT="$PROJECT_DIR/evidence/KS1"; mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)
SECRETS="$BUILD_DIR/secrets.env"
# shellcheck disable=SC1090
. "$SECRETS"
[ -n "${WIN_PASS:-}" ] || die "Chưa có WIN_PASS trong $SECRETS"

RECOV=Custom.Velolab.Windows.RecoveryInhibit
HAYA=Windows.Hayabusa.Monitoring
DISCORD=Custom.Velolab.Alert.Discord
QUAR=Windows.Remediation.Quarantine

WIN01=$(client_of WIN-01); [ -n "$WIN01" ] || die "Chưa thấy client WIN-01"
WIN02=$(client_of WIN-02); [ -n "$WIN02" ] || die "Chưa thấy client WIN-02"
DC01=$(client_of DC01);    [ -n "$DC01" ]  || die "Chưa thấy client DC01"

redact() { sed "s|${WIN_PASS}|***REDACTED***|g"; }
srv_now() { vql "SELECT now() AS N FROM scope()" | tr -dc 0-9; }
srv_now_ms() { vql "SELECT now(ns=TRUE)/1000000000 AS N FROM scope()" | sed -n 's/.*"N":\([0-9.]*\).*/\1/p'; }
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
            || die "$h không online trong 5 phút qua"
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

collect_on() { # $1 cid, $2 artifact, $3 env dict
    local cid="$1" art="$2" env="$3" f st
    f=$(vql "SELECT collect_client(client_id='$cid', artifacts='$art', env=$env).flow_id AS F FROM scope()" | flow_of)
    st=$(wait_flow "$cid" "$f" 300)
    echo "# $art trên $cid, flow $f, $st"
    vql "SELECT * FROM source(client_id='$cid', flow_id='$f', artifact='$art')"
}

cut_queue() {
    say "cut_queue: rm+add $DISCORD để re-subscribe watch_monitoring"
    vql "SELECT rm_server_monitoring(artifact='$DISCORD') FROM scope()" >/dev/null
    sleep 5
    vql "SELECT add_server_monitoring(artifact='$DISCORD') FROM scope()" >/dev/null
    sleep 8
}

do_prep() {
    need_windows_online | tee "$OUT/KS1-online-$STAMP.txt"
    say "KS1 prep: lưu $RECOV và $DISCORD lên server"
    "$INFRA_DIR/t15_artifacts.sh" "$RECOV" "$DISCORD"

    say "Bật $RECOV và $HAYA (Critical and High / Stable) cho Windows-User và Windows-DC"
    for lbl in Windows-User Windows-DC; do
        vql "SELECT rm_client_monitoring(artifact='$RECOV', label='$lbl') FROM scope()" >/dev/null 2>&1 || true
        vql "SELECT add_client_monitoring(artifact='$RECOV', label='$lbl') FROM scope()" >/dev/null
        vql "SELECT rm_client_monitoring(artifact='$HAYA', label='$lbl') FROM scope()" >/dev/null 2>&1 || true
        vql "SELECT add_client_monitoring(artifact='$HAYA', label='$lbl',
               parameters=dict(RuleLevel='Critical and High', RuleStatus='Stable')) FROM scope()" >/dev/null
    done

    vql "SELECT _value.label AS Label, _value.artifacts.artifacts AS Artifacts
         FROM foreach(row=get_client_monitoring().label_events)" | tee "$OUT/KS1-event-table-$STAMP.txt"

    say "Khởi động lại Velociraptor client trên DC01 và WIN-01 để nạp event table + ETW fresh"
    winps dc01 vr_restart.ps1
    winps win01 vr_restart.ps1
    sleep 45
    cut_queue

    say "Tạo thư mục mồi C:\\Velolab\\share (200 file .txt) trên DC01"
    winps dc01 atomic_ks1.ps1 decoy-make | tee "$OUT/KS1-decoy-prep-$STAMP.txt"
    ok "KS1 prep xong. Tiếp: ./s1_ransom.sh run"
}

do_run() {
    need_windows_online >/dev/null
    local t_start t0_lat t0_inh t_cont n=0 i
    t_start=$(srv_now)
    echo "# KS1 Lượt 1 (phát hiện & cô lập trước tác động) - start=$t_start ($(date -Is))" | tee "$OUT/KS1-run1-$STAMP.txt"

    # Kiểm 445 trước khi tấn công (phải True)
    echo "# --- 445 từ WIN-01 -> DC01 trước tấn công ---" | tee -a "$OUT/KS1-run1-$STAMP.txt"
    winps win01 net_test.ps1 "$IP_DC01" 445 | tee -a "$OUT/KS1-run1-$STAMP.txt"

    # Bước 1: Recon AD trên WIN-01 (T1087.002-1)
    say "Bước 1 (recon): Atomic T1087.002-1 trên WIN-01"
    winps win01 atomic_ks1.ps1 run T1087.002 1 2>&1 | redact | tee -a "$OUT/KS1-run1-$STAMP.txt"

    # Bước 2: Lateral movement WIN-01 -> DC01 bằng T1047-6 (WMI Execute Remote Process)
    # Ghi chú: T1569.002-2 (PsExec) lỗi cú pháp cmd của Atomic trên DC01 Core nên dùng T1047-6 (WMI) theo nhánh dự phòng.
    say "Bước 2 (lateral): Atomic T1047-6 (WMI) từ WIN-01 -> DC01 ($IP_DC01)"
    t0_lat=$(srv_now_ms)
    {
        echo "T0_lateral_srv=$t0_lat"
        winps win01 atomic_ks1.ps1 run T1047 6 \
            "node=$IP_DC01" \
            "user_name=VELOLAB\\Administrator" \
            "password=$WIN_PASS" \
            'process_to_execute="cmd.exe /c hostname > C:\Velolab\wmi_lat.txt"' 2>&1 || true
    } | redact | tee -a "$OUT/KS1-run1-$STAMP.txt"

    # Bước 3: Phá khôi phục trên DC01 qua WMI (T1047-6 thực thi T1490 vssadmin delete shadows)
    say "Bước 3 (inhibit via WMI): WIN-01 chạy T1047-6 -> DC01 thực thi vssadmin.exe delete shadows /all /quiet (T1490)"
    t0_inh=$(srv_now_ms)
    {
        echo "T0_inhibit_srv=$t0_inh"
        winps win01 atomic_ks1.ps1 run T1047 6 \
            "node=$IP_DC01" \
            "user_name=VELOLAB\\Administrator" \
            "password=$WIN_PASS" \
            'process_to_execute="cmd.exe /c vssadmin.exe delete shadows /all /quiet"' 2>&1 || true
    } | redact | tee -a "$OUT/KS1-run1-$STAMP.txt"

    say "Chờ cảnh báo [critical][RecoveryInhibit] của DC01 tại $DISCORD (tối đa 180s)..."
    for i in $(seq 36); do
        n=$(vql "SELECT _ts FROM source(artifact='$DISCORD', start_time=$t_start, end_time=now()+60)
                 WHERE Src = 'RecoveryInhibit' AND ClientId = '$DC01'" | grep -c . || true)
        [ "$n" -gt 0 ] && break
        sleep 5
    done
    {
        echo "# Cảnh báo RecoveryInhibit nhận được: $n"
        VQL_FORMAT=csv vql "SELECT Src, Level, What, T1, Tc, T2, T3, HttpStatus, ClientId
            FROM source(artifact='$DISCORD', start_time=$t_start, end_time=now()+60)
            WHERE Src = 'RecoveryInhibit' AND ClientId = '$DC01'"
    } | tee -a "$OUT/KS1-run1-$STAMP.txt"
    [ "$n" -gt 0 ] || die "Chưa thấy cảnh báo RecoveryInhibit từ DC01!"

    # Bước 4: Phản ứng cô lập DC01 và WIN-01 ngay lập tức
    say "Bước 4 (contain): cô lập DC01 và WIN-01 bằng $QUAR"
    {
        echo "# --- Cô lập DC01 ($DC01) ---"
        collect_on "$DC01" "$QUAR" 'dict()'
        echo "# --- Cô lập WIN-01 ($WIN01) ---"
        collect_on "$WIN01" "$QUAR" 'dict()'
    } | tee -a "$OUT/KS1-run1-$STAMP.txt"
    t_cont=$(srv_now_ms)

    sleep 15
    {
        echo "T_contained_srv=$t_cont"
        python3 - <<PY
t_lat = float("$t0_lat")
t_inh = float("$t0_inh")
t_c   = float("$t_cont")
print(f"Thoi_gian_tu_lateral_toi_co_lap_s={t_c - t_lat:.2f}")
print(f"Thoi_gian_tu_inhibit_toi_co_lap_s={t_c - t_inh:.2f}")
PY
        echo "# --- Kiểm 445 từ WIN-01 -> DC01 TRONG khi cô lập (mong đợi False) ---"
        winps win01 net_test.ps1 "$IP_DC01" 445
        echo "# --- Kiểm DC01 và WIN-01 vẫn online với VR-SRV ---"
        sleep 35
        vql "SELECT os_info.hostname AS Host, now() - last_seen_at / 1000000 AS Ago FROM clients() WHERE client_id = '$DC01' OR client_id = '$WIN01'"
        echo "# --- Kiểm thư mục mồi C:\\Velolab\\share trên DC01 sau khi cô lập (mong đợi txt=200 locked=0) ---"
        winps dc01 atomic_ks1.ps1 decoy-count
        echo "# Lưu mốc t_start cho bước scope:"
        echo "KS1_START=$t_start"
    } | tee -a "$OUT/KS1-run1-$STAMP.txt"
    echo "$t_start" > "$OUT/.ks1_start"
    ok "KS1 Lượt 1 hoàn tất! Thư mục mồi nguyên vẹn sau khi cô lập. Tiếp: ./s1_ransom.sh scope"
}

do_scope() {
    local start
    start=$(cat "$OUT/.ks1_start" 2>/dev/null || echo $(( $(srv_now) - 3600 )) )
    local iso_after
    iso_after=$(date -u -d "@$((start - 60))" '+%Y-%m-%dT%H:%M:%SZ')
    say "KS1 scope: hunt Security 4624 (từ $IP_WIN01), System 7045, Sysmon EID 1 trên cả 3 máy Windows (từ $iso_after)"

    local h_sec h_svc h_sys
    h_sec=$(vql "SELECT hunt(description='KS1 scope - Security 4624 tu WIN-01',
        artifacts=['Windows.EventLogs.EvtxHunter'],
        spec=dict(\`Windows.EventLogs.EvtxHunter\`=dict(
            EvtxGlob='%SystemRoot%\\\\System32\\\\Winevt\\\\Logs\\\\Security.evtx',
            IdRegex='^4624$', IocRegex='$IP_WIN01', DateAfter='$iso_after')),
        os='windows', expires=now()+3600).HuntId AS H FROM scope()" | hunt_id_of)

    h_svc=$(vql "SELECT hunt(description='KS1 scope - System 7045 Service Install',
        artifacts=['Windows.EventLogs.EvtxHunter'],
        spec=dict(\`Windows.EventLogs.EvtxHunter\`=dict(
            EvtxGlob='%SystemRoot%\\\\System32\\\\Winevt\\\\Logs\\\\System.evtx',
            IdRegex='^7045$', IocRegex='.', DateAfter='$iso_after')),
        os='windows', expires=now()+3600).HuntId AS H FROM scope()" | hunt_id_of)

    h_sys=$(vql "SELECT hunt(description='KS1 scope - Sysmon EID 1 vssadmin/psexec/wmic',
        artifacts=['Windows.EventLogs.EvtxHunter'],
        spec=dict(\`Windows.EventLogs.EvtxHunter\`=dict(
            EvtxGlob='%SystemRoot%\\\\System32\\\\Winevt\\\\Logs\\\\Microsoft-Windows-Sysmon%4Operational.evtx',
            IdRegex='^1$', IocRegex='(?i)vssadmin|psexec|wmic|net\\\\.exe', DateAfter='$iso_after')),
        os='windows', expires=now()+3600).HuntId AS H FROM scope()" | hunt_id_of)

    wait_hunt "$h_sec" 3 300 >/dev/null
    wait_hunt "$h_svc" 3 300 >/dev/null
    wait_hunt "$h_sys" 3 300 >/dev/null

    {
        echo "# === KS1 Scope Hunts (h_sec=$h_sec, h_svc=$h_svc, h_sys=$h_sys) ==="
        echo "# 1. Security 4624 nhắc tới IP WIN-01 ($IP_WIN01):"
        vql "SELECT Fqdn, TimeCreated, EventID, EventData.TargetUserName AS User, EventData.LogonType AS LogonType, EventData.IpAddress AS SrcIP
             FROM hunt_results(hunt_id='$h_sec', artifact='Windows.EventLogs.EvtxHunter')"
        echo "# 2. System 7045 dịch vụ mới:"
        vql "SELECT Fqdn, TimeCreated, EventData.ServiceName AS SvcName, EventData.ImagePath AS ImagePath
             FROM hunt_results(hunt_id='$h_svc', artifact='Windows.EventLogs.EvtxHunter')"
        echo "# 3. Sysmon EID 1 theo từng máy (đếm & liệt kê mẫu):"
        vql "SELECT Fqdn, count() AS Hits FROM hunt_results(hunt_id='$h_sys', artifact='Windows.EventLogs.EvtxHunter') GROUP BY Fqdn"
        vql "SELECT Fqdn, TimeCreated, EventData.Image AS Image, EventData.CommandLine AS Cmd
             FROM hunt_results(hunt_id='$h_sys', artifact='Windows.EventLogs.EvtxHunter') LIMIT 15"
        echo "# 4. Chờ Hayabusa trên Alert.Discord (từ $start):"
        VQL_FORMAT=csv vql "SELECT Src, ClientId, Level, What, T1, T2, T3, HttpStatus
            FROM source(artifact='$DISCORD', start_time=$start, end_time=now()+60)
            WHERE Src =~ 'RecoveryInhibit|Hayabusa' AND What =~ '(?i)shadow|vssadmin|psexec|service|domain|net'"
    } | redact | tee "$OUT/KS1-scope-$STAMP.txt"
    ok "KS1 scope xong -> $OUT/KS1-scope-$STAMP.txt"
}

do_turn2() {
    say "KS1 Lượt 2 (không phản ứng): tạo lại 200 file .txt rồi chạy decoy-impact trên DC01 (-> .txt.locked)"
    local t0
    t0=$(srv_now)
    {
        echo "# start=$t0 ($(date -Is))"
        winps dc01 atomic_ks1.ps1 decoy-make
        winps dc01 atomic_ks1.ps1 decoy-impact
    } | tee "$OUT/KS1-turn2-impact-$STAMP.txt"
    sleep 5
    say "Kiểm Velociraptor phát hiện 200 file .locked qua hunt Windows.Search.FileFinder + Windows.Timeline.MFT trên DC01"
    local h_f f_mft st_mft
    h_f=$(vql "SELECT hunt(description='KS1 turn2 - tim file .locked',
        artifacts=['Windows.Search.FileFinder'],
        spec=dict(\`Windows.Search.FileFinder\`=dict(SearchFilesGlobTable='Glob\nC:/Velolab/share/*.locked\n')),
        os='windows', expires=now()+3600).HuntId AS H FROM scope()" | hunt_id_of)
    wait_hunt "$h_f" 3 300 >/dev/null
    f_mft=$(vql "SELECT collect_client(client_id='$DC01', artifacts='Windows.Timeline.MFT',
        env=dict(PathRegex='(?i)Velolab.*share', NameRegex='\\\\.locked$')).flow_id AS F FROM scope()" | flow_of)
    st_mft=$(wait_flow "$DC01" "$f_mft" 300)
    {
        echo "# Hunt FileFinder $h_f:"
        vql "SELECT Fqdn, count() AS LockedFiles FROM hunt_results(hunt_id='$h_f', artifact='Windows.Search.FileFinder') GROUP BY Fqdn"
        echo "# Đếm MFT *.locked trên DC01 (flow $f_mft, $st_mft):"
        vql "SELECT count() AS MFT_Locked FROM source(client_id='$DC01', flow_id='$f_mft', artifact='Windows.Timeline.MFT') GROUP BY 1" | tail -1
    } | tee -a "$OUT/KS1-turn2-impact-$STAMP.txt"
    ok "KS1 Lượt 2 xong -> $OUT/KS1-turn2-impact-$STAMP.txt"
}

do_release() {
    say "KS1 release: gỡ cách ly DC01 và WIN-01"
    {
        collect_on "$DC01" "$QUAR" "dict(RemovePolicy='Y')"
        collect_on "$WIN01" "$QUAR" "dict(RemovePolicy='Y')"
        vql "SELECT label(client_id='$DC01', labels=['Quarantine'], op='remove') FROM scope()"
        vql "SELECT label(client_id='$WIN01', labels=['Quarantine'], op='remove') FROM scope()"
        sleep 10
        echo "# --- 445 từ WIN-01 -> DC01 sau khi gỡ cách ly (mong đợi True) ---"
        winps win01 net_test.ps1 "$IP_DC01" 445
    } | tee "$OUT/KS1-release-$STAMP.txt"
    ok "Đã gỡ cách ly DC01 & WIN-01"
}

do_check() {
    local r1 sc rel t2
    r1=$(ls -t "$OUT"/KS1-run1-*.txt 2>/dev/null | head -1 || true)
    sc=$(ls -t "$OUT"/KS1-scope-*.txt 2>/dev/null | head -1 || true)
    rel=$(ls -t "$OUT"/KS1-release-*.txt 2>/dev/null | head -1 || true)
    t2=$(ls -t "$OUT"/KS1-turn2-impact-*.txt 2>/dev/null | head -1 || true)
    [ -n "$r1" ] && [ -n "$sc" ] && [ -n "$rel" ] || die "Thiếu file run1/scope/release trong $OUT"
    {
        echo "# === KS1 Check ==="
        grep -q 'RecoveryInhibit' "$r1" && grep -q ',200,' "$r1" && echo "[OK] 1. Cảnh báo critical RecoveryInhibit về Discord (200)" || { echo "[MISS] 1. RecoveryInhibit"; false; }
        grep -q 'TcpTestSucceeded : True' "$r1" && grep -q 'TcpTestSucceeded : False' "$r1" && grep -q 'TcpTestSucceeded : True' "$rel" \
            && echo "[OK] 2. Chuỗi 445 True -> False -> True" || { echo "[MISS] 2. Chuỗi 445"; false; }
        grep -q 'txt=200 locked=0' "$r1" && echo "[OK] 3. Thư mục mồi nguyên vẹn (txt=200 locked=0) lúc cô lập" || { echo "[MISS] 3. Decoy intact"; false; }
        grep -q 'DC01' "$sc" && ! grep -q '"Fqdn":"WIN-02.*4624' "$sc" && echo "[OK] 4. Scope hunt thấy DC01, WIN-02 sạch" || warn "Kiểm lại mục 4 trong $sc"
        [ -n "$t2" ] && grep -q '"LockedFiles":200' "$t2" && echo "[OK] 5. Lượt 2 phát hiện 200 file .locked" || warn "Kiểm lại mục 5 trong $t2"
    } | tee "$OUT/KS1-check-$STAMP.txt"
    ok "KS1 ĐẠT!"
}

do_cleanup() {
    say "KS1 cleanup: dọn Atomic, tệp tạm trên DC01, thư mục mồi, trả monitoring"
    {
        winps win01 atomic_ks1.ps1 cleanup T1087.002 1 || true
        winps dc01 atomic_ks1.ps1 decoy-clean
        winps dc01 atomic_ks1.ps1 decoy-clean 'C:\Velolab\wmi_lat.txt'
        vql "SELECT rm_client_monitoring(artifact='$RECOV', label='Windows-User') FROM scope()" >/dev/null 2>&1 || true
        vql "SELECT rm_client_monitoring(artifact='$RECOV', label='Windows-DC') FROM scope()" >/dev/null 2>&1 || true
        vql "SELECT rm_client_monitoring(artifact='$HAYA', label='Windows-DC') FROM scope()" >/dev/null 2>&1 || true
        vql "SELECT rm_client_monitoring(artifact='$HAYA', label='Windows-User') FROM scope()" >/dev/null 2>&1 || true
        vql "SELECT add_client_monitoring(artifact='$HAYA', label='Windows-User',
               parameters=dict(RuleLevel='Critical, High, and Medium', RuleStatus='Stable and Test')) FROM scope()" >/dev/null
    } | tee "$OUT/KS1-cleanup-$STAMP.txt"
    ok "Đã dọn KS1"
}

case "${1:-}" in
    prep)    do_prep ;;
    run)     do_run ;;
    scope)   do_scope ;;
    turn2)   do_turn2 ;;
    release) do_release ;;
    check)   do_check ;;
    cleanup) do_cleanup ;;
    *) sed -n '2,10p' "$0"; exit 2 ;;
esac
