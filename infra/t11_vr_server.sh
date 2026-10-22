#!/usr/bin/env bash
# T1.1: cài Velociraptor server trên VR-SRV bằng gói .deb do chính binary sinh, tạo user admin
# cho GUI, API client cho script (chỉ nghe 127.0.0.1 trên VR-SRV), và MSI client đã nhúng cấu hình.
#   ./t11_vr_server.sh          cài (chạy lại không tạo lại khoá nếu đã có cấu hình)
#   ./t11_vr_server.sh gui      mở đường hầm SSH: https://127.0.0.1:8889 trên máy Windows -> VR-SRV
set -euo pipefail
. "$(dirname "$0")/lib.sh"

VER=0.77.3
DL_WIN="${VM_ROOT_WIN}\\dl"
DL="$(wslpath -u "$DL_WIN")"
SECRETS="$BUILD_DIR/secrets.env"
CONF=/etc/velociraptor/server.config.yaml

if [ "${1:-}" = gui ]; then
    say "Mở https://127.0.0.1:8889 trên trình duyệt Windows, user admin, mật khẩu VR_ADMIN_PASS trong $SECRETS"
    say "Ctrl+C để đóng đường hầm"
    exec ssh -F "$SSH_CFG" -N -L 127.0.0.1:8889:127.0.0.1:8889 vr-srv
fi

# mật khẩu admin của GUI: sinh một lần, giữ trong secrets.env (không in ra)
# shellcheck disable=SC1090
. "$SECRETS"
if [ -z "${VR_ADMIN_PASS:-}" ]; then
    VR_ADMIN_PASS=$(openssl rand -base64 18 | tr -d '/+=' | cut -c1-16)
    ( umask 077; printf 'VR_ADMIN_PASS=%q\n' "$VR_ADMIN_PASS" >> "$SECRETS" )
    ok "Đã ghi mật khẩu admin GUI vào $SECRETS"
fi

[ -f "$DL/velociraptor-v$VER-linux-amd64.gz" ] && [ -f "$DL/velociraptor-v$VER-windows-amd64.msi" ] \
    || die "Thiếu bản v$VER trong $DL (tải từ github.com/Velocidex/velociraptor/releases/tag/v$VER)"
scp_lab "$DL/velociraptor-v$VER-linux-amd64.gz" "$DL/velociraptor-v$VER-windows-amd64.msi" vr-srv:/tmp/

# cấu hình chèn vào bản sinh mặc định: client nối IP của VR-SRV, GUI nghe mọi card của VR-SRV
# (chỉ vùng SOC tới được vì FW01 không mở 8889), dữ liệu ở /opt/velociraptor
MERGE=$(cat <<EOF
{"Client": {"server_urls": ["https://$IP_VR_SRV:8000/"]},
 "Frontend": {"hostname": "$IP_VR_SRV", "bind_address": "0.0.0.0", "bind_port": 8000},
 "GUI": {"bind_address": "0.0.0.0", "bind_port": 8889},
 "Datastore": {"location": "/opt/velociraptor", "filestore_directory": "/opt/velociraptor"},
 "Logging": {"output_directory": "/opt/velociraptor/logs", "separate_logs_per_component": true}}
EOF
)

ssh_lab vr-srv "sudo bash -s" <<EOF
set -euo pipefail
cd /tmp
gunzip -f velociraptor-v$VER-linux-amd64.gz
install -m 755 velociraptor-v$VER-linux-amd64 /usr/local/bin/velociraptor
if [ ! -f $CONF ]; then
    velociraptor config generate --merge '$MERGE' > /tmp/server.config.yaml
    rm -rf /tmp/deb && mkdir /tmp/deb
    velociraptor debian server --config /tmp/server.config.yaml --binary /usr/local/bin/velociraptor --output /tmp/deb
    dpkg -i /tmp/deb/*.deb
    shred -u /tmp/server.config.yaml
fi
echo "--- service trong gói:"
dpkg -L \$(dpkg -S $CONF | cut -d: -f1) | grep -E '\.service$'
EOF

UNIT=$(ssh_lab vr-srv "systemctl list-unit-files 'velociraptor*' --no-legend | awk '{print \$1}' | head -1")
[ -n "$UNIT" ] || die "Không thấy unit velociraptor nào trên VR-SRV"
ok "Tên service thật: $UNIT"

# user admin cho GUI và API client cho script; chạy dưới user của service để file trong
# datastore đúng chủ
ssh_lab vr-srv "sudo bash -s" <<EOF
set -euo pipefail
RUNAS=\$(systemctl show -p User --value $UNIT); RUNAS=\${RUNAS:-root}
sudo -u \$RUNAS velociraptor --config $CONF user add --role administrator admin '$VR_ADMIN_PASS' >/dev/null
[ -f /etc/velociraptor/api.config.yaml ] || {
    sudo -u \$RUNAS velociraptor --config $CONF config api_client --name velolab-api --role administrator /tmp/api.config.yaml
    install -m 640 -o root -g $LAB_USER /tmp/api.config.yaml /etc/velociraptor/api.config.yaml
    shred -u /tmp/api.config.yaml
}
# notebook chạy bằng user của service; /var/log/syslog, auth.log (640 syslog:adm) và journal (ACL
# nhóm adm) chỉ đọc được khi user đó thuộc nhóm adm (KB1 ô 5)
[ "\$RUNAS" = root ] || usermod -aG adm \$RUNAS
systemctl restart $UNIT

# client: cấu hình rút từ cấu hình server, nhúng vào MSI chính thức
velociraptor --config $CONF config client > /tmp/client.config.yaml
velociraptor config repack --msi /tmp/velociraptor-v$VER-windows-amd64.msi /tmp/client.config.yaml /tmp/velolab-client-v$VER.msi
chown $LAB_USER /tmp/velolab-client-v$VER.msi /tmp/client.config.yaml
EOF
scp_lab vr-srv:/tmp/velolab-client-v$VER.msi vr-srv:/tmp/client.config.yaml "$DL/"
ok "MSI client: $DL_WIN\\velolab-client-v$VER.msi ($(du -h "$DL/velolab-client-v$VER.msi" | cut -f1))"

# Xong khi (tasks.md T1.1)
sleep 5
mkdir -p "$EVIDENCE_DIR"
ssh_lab vr-srv "systemctl list-units | grep -i velo; ss -tlnp 2>/dev/null | grep -E ':(8000|8889|8001) ' || sudo ss -tlnp | grep -E ':(8000|8889|8001) '; curl -skI https://127.0.0.1:8889/ | head -1" \
    | tee "$EVIDENCE_DIR/T1.1-vr-srv-$(date +%Y%m%d-%H%M%S).txt"
