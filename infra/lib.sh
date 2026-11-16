# Hàm dùng chung cho t01_*.sh, t02_*.sh. Chạy trên WSL, không chạy trên máy lab.
# shellcheck shell=bash

INFRA_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$INFRA_DIR")"
BUILD_DIR="${BUILD_DIR:-$INFRA_DIR/build}"
EVIDENCE_DIR="$PROJECT_DIR/evidence/KB0"
# Kết quả T0.1: dải VMnet8 và MAC từng card của FW01, T0.2 đọc lại file này
VMWARE_ENV="$BUILD_DIR/t01/vmware.env"

# shellcheck source=lab.env
. "$INFRA_DIR/lab.env"

say()  { printf '\033[1;34m[*]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

need_var() {
    local v
    for v in "$@"; do
        [ -n "${!v:-}" ] || die "Chưa có $v (điền trong infra/lab.env, hoặc chạy ./t01_vmware_check.sh trước)"
    done
}

# Giữ một kết nối SSH dùng lại trong 10 phút để không phải gõ mật khẩu SSH nhiều lần.
SSH_CTL_DIR="${XDG_RUNTIME_DIR:-/tmp}/velolab-ssh"
SSH_OPTS=(-o ControlMaster=auto -o "ControlPath=$SSH_CTL_DIR/%C" -o ControlPersist=10m
          -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10)
[ -f "$LAB_KEY" ] && SSH_OPTS+=(-i "$LAB_KEY")

# WSL (chế độ NAT) -> Windows -> card VMnet8 -> FW01, không có máy trung gian
FW01_TARGET() { printf '%s@%s' "$FW01_USER" "$FW01_WAN_IP"; }
ssh_fw01() { mkdir -p -m 700 "$SSH_CTL_DIR"; ssh "${SSH_OPTS[@]}" "$(FW01_TARGET)" "$@"; }
scp_fw01() { mkdir -p -m 700 "$SSH_CTL_DIR"; scp -q "${SSH_OPTS[@]}" "$@"; }
# Kết nối mới hoàn toàn (không dùng lại ControlMaster) để thử luật firewall vừa áp.
ssh_fw01_fresh() {
    ssh -o ControlMaster=no -o ControlPath=none -o StrictHostKeyChecking=accept-new \
        -o ConnectTimeout=10 -o BatchMode=no ${LAB_KEY:+-i "$LAB_KEY"} "$(FW01_TARGET)" "$@"
}

# Máy Linux trong vùng trong: SSH nhảy qua FW01 (FW01 không lọc gói nó tự gửi đi).
# File cấu hình dùng được cả bằng tay: ssh -F infra/build/ssh_config vr-srv
SSH_CFG="$BUILD_DIR/ssh_config"
write_ssh_config() {
    mkdir -p "$BUILD_DIR"
    cat > "$SSH_CFG" <<EOF
# sinh tự động từ infra/lab.env (lib.sh write_ssh_config)
Host *
    User $LAB_USER
    IdentityFile $LAB_KEY
    IdentitiesOnly yes
    StrictHostKeyChecking accept-new
    UserKnownHostsFile $BUILD_DIR/known_hosts
    ConnectTimeout 10
    ControlMaster auto
    ControlPath $SSH_CTL_DIR/%C
    ControlPersist 10m
Host fw01
    HostName $FW01_WAN_IP
Host vr-srv
    HostName $IP_VR_SRV
    ProxyJump fw01
Host web01
    HostName $IP_WEB01
    ProxyJump fw01
Host db01
    HostName $IP_DB01
    ProxyJump fw01
Host wazuh
    HostName $IP_WAZUH
    ProxyJump fw01
EOF
}
ssh_lab() { mkdir -p -m 700 "$SSH_CTL_DIR"; write_ssh_config; ssh -F "$SSH_CFG" "$@"; }
scp_lab() { mkdir -p -m 700 "$SSH_CTL_DIR"; write_ssh_config; scp -q -F "$SSH_CFG" "$@"; }

# Ghi biến cần cho script chạy trên FW01, để FW01 không phải có lab.env.
write_remote_env() {
    local out="$1" z
    {
        echo "# sinh tự động từ infra/lab.env và $VMWARE_ENV"
        printf 'ZONES=%q\nFW01_WAN_IP=%q\nPREFIXLEN=%q\nMAC_wan=%q\n' \
            "wan $ZONES_IN" "$FW01_WAN_IP" "$PREFIXLEN" "$MAC_wan"
        for z in $ZONES_IN; do
            local mac="MAC_$z" net="NET_$z" fip="FW01_$z"
            printf 'MAC_%s=%q\nNET_%s=%q\nFW01_%s=%q\n' "$z" "${!mac}" "$z" "${!net}" "$z" "${!fip}"
        done
    } > "$out"
}

# ---- Luật tạm mở đường ra WAN cho apt (tasks.md điểm chốt 7; t71_linux.sh, test_fw01_netns.sh) ----
# In ra lệnh shell để chạy bằng bash trên FW01 (hoặc trong namespace của test), dấu nháy giữ
# nguyên cho nft: comment không nhận chuỗi có dấu gạch nếu thiếu nháy.
TMP_APT_TAG="velolab-tmp-apt"
tmp_apt_add() {   # $1 card của vùng, $2 card WAN, $3 IP máy được mở
    local f='nft insert rule inet velolab forward iifname "%s" oifname "%s" ip saddr %s %s accept comment "%s"\n'
    # shellcheck disable=SC2059
    printf "$f" "$1" "$2" "$3" 'tcp dport { 80, 443 }' "$TMP_APT_TAG"
    # shellcheck disable=SC2059
    printf "$f" "$1" "$2" "$3" 'meta l4proto { tcp, udp } th dport 53' "$TMP_APT_TAG"
}
tmp_apt_del() {   # xoá theo handle của những luật mang comment ở trên
    cat <<SH
for h in \$(nft -a list chain inet velolab forward | grep '$TMP_APT_TAG' | sed 's/.*# handle //'); do
    nft delete rule inet velolab forward handle \$h
done
SH
}

# Chạy VQL trên server Velociraptor qua API client (như một ô notebook), in jsonl.
#   vql "SELECT * FROM clients() LIMIT 1"
# Truy vấn đi qua stdin nên không bị shell hai đầu đổi dấu nháy. VQL_VERBOSE=1 in thêm log (lỗi VQL),
# VQL_FORMAT=csv in CSV.
vql() {
    local v=""; [ -n "${VQL_VERBOSE:-}" ] && v="-v"
    printf '%s' "$*" | ssh_lab vr-srv "velociraptor --api_config /etc/velociraptor/api.config.yaml query --nobanner $v --format ${VQL_FORMAT:-jsonl} \"\$(cat)\""
}
# client id theo hostname, vd client_of WIN-01
client_of() { vql "SELECT client_id FROM clients() WHERE os_info.hostname = '$1'" | sed -n 's/.*"client_id":"\([^"]*\)".*/\1/p'; }
# flow id trong hàng {"F": ...} của collect_client(...).flow_id AS F
flow_of() { sed -n 's/.*"F":"\([^"]*\)".*/\1/p'; }
# $1 client id, $2 flow id: chờ flow xong (tối đa $3 giây, mặc định 180), in state
wait_flow() {
    local st i
    for i in $(seq $(( ${3:-180} / 5 ))); do
        st=$(vql "SELECT state FROM flows(client_id='$1', flow_id='$2')" | sed -n 's/.*"state":"\([^"]*\)".*/\1/p')
        case "$st" in FINISHED|ERROR) echo "$st"; return ;; esac
        sleep 5
    done
    echo "TIMEOUT"
}

# ---- VMware Workstation trên Windows (vm_build.sh, win_build.sh) ----
VM_ROOT="$(wslpath -u "$VM_ROOT_WIN")"
VMBIN="$(wslpath -u "$VMWARE_BIN_WIN")"
VMRUN="$VMBIN/vmrun.exe"
VDISK="$VMBIN/vmware-vdiskmanager.exe"
VMWARE_EXE="$VMBIN/vmware.exe"

# pvnID của LAN segment, đọc từ preferences.ini (VMware chỉ ghi file này khi đóng cửa sổ)
seg_pvn() {
    local prefs id
    prefs="$(wslpath -u "$(cmd.exe /c 'echo %APPDATA%' 2>/dev/null | tr -d '\r')")/VMware/preferences.ini"
    id=$(awk -v s="$1" 'BEGIN{IGNORECASE=1}
         match($0,/^pref\.namedPVNs([0-9]+)\.(name|pvnID) *= *"([^"]*)"/,m) { v[m[1],tolower(m[2])]=m[3] }
         END { for (k in v) { split(k,p,SUBSEP); if (p[2]=="name" && v[k]==s) print v[p[1],"pvnid"] } }' "$prefs")
    [ -n "$id" ] || die "Chưa thấy LAN segment $1 trong $prefs. Tạo trên giao diện VMware (đóng VMware nếu đã tạo mà vẫn báo)"
    echo "$id"
}

# Trước khi bật máy cần $1 MB RAM: dừng nếu RAM Windows sau khi bật vượt MAX_HOST_RAM_GB hoặc
# ổ chứa máy ảo còn dưới MIN_D_FREE_GB
budget() {
    local used free
    used=$(powershell.exe -NoProfile -c '$o=Get-CimInstance Win32_OperatingSystem; [int](($o.TotalVisibleMemorySize-$o.FreePhysicalMemory)/1KB)' | tr -d '\r')
    free=$(df -BG --output=avail "$VM_ROOT" | tail -1 | tr -dc 0-9)
    say "RAM Windows đang dùng $((used/1024)) GB, máy mới cần $(($1/1024)) GB; ổ máy ảo còn ${free} GB"
    [ $(( (used + $1) / 1024 )) -lt "$MAX_HOST_RAM_GB" ] || die "Bật thêm sẽ vượt ${MAX_HOST_RAM_GB} GB RAM, dừng"
    [ "$free" -ge "$MIN_D_FREE_GB" ] || die "Ổ máy ảo còn dưới ${MIN_D_FREE_GB} GB, dừng"
}

# Lệnh trong máy khách qua VMware Tools; Windows đặt GUEST_USER=Administrator GUEST_PASS=$WIN_PASS
vmrun_guest() { "$VMRUN" -T ws -gu "${GUEST_USER:-$LAB_USER}" -gp "${GUEST_PASS:-$LAB_PASS}" "$@" | tr -d '\r'; }

# $1 = vmx (đường dẫn Windows); chờ VMware Tools nhận user/mật khẩu của lab, tối đa $2 phút.
# Linux: máy gốc chưa boot lần nào sau khi cài, user do cloud-init tạo ở lần boot đầu của clone
# (khoảng 2-3 phút, Tools đã "running" từ trước đó).
wait_guest() {
    local i dir=/tmp
    case "${GUEST_OS:-linux}" in windows) dir='C:\Windows' ;; esac
    for i in $(seq $(( ${2:-10} * 6 ))); do
        vmrun_guest directoryExistsInGuest "$1" "$dir" 2>/dev/null | grep -q exists && return 0
        sleep 10
    done
    die "Chưa đăng nhập được VMware Tools trong $1 sau ${2:-10} phút"
}

# ---- Kali (C2 giả của KB10) ----
# IP lấy từ VMware Tools nên không phụ thuộc dải NAT hiện thời (xem tasks.md điểm 30).
kali_ip() {
    need_var KALI_VMX_WIN
    local ip
    ip=$("$VMRUN" -T ws getGuestIPAddress "$KALI_VMX_WIN" 2>/dev/null | tr -d '\r' | tail -1)
    [[ "$ip" =~ ^[0-9]+(\.[0-9]+){3}$ ]] \
        || die "Không đọc được IP Kali qua VMware Tools (bật Kali, hoặc chạy 'ip -4 a' trên Kali rồi truyền IP vào lệnh)"
    echo "$ip"
}
# SSH tới Kali bằng khoá lab (cài một lần: ssh-copy-id -i $LAB_KEY.pub $KALI_USER@<IP Kali>)
ssh_kali() {
    need_var KALI_USER
    ssh -o StrictHostKeyChecking=accept-new -o "UserKnownHostsFile=$BUILD_DIR/known_hosts" \
        -o ConnectTimeout=10 -o BatchMode=yes -i "$LAB_KEY" \
        "$KALI_USER@${KALI_IP:-$(kali_ip)}" "$@"
}
