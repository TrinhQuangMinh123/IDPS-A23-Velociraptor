#!/usr/bin/env bash
# T1.6 (KB0 bước 4): ghi webhook Discord vào server metadata (khoá DiscordWebhook), lưu và bật
# Custom.Velolab.Alert.Discord. URL đọc từ DISCORD_WEBHOOK trong infra/build/secrets.env, không in ra.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

# shellcheck disable=SC1091
. "$BUILD_DIR/secrets.env"
[ -n "${DISCORD_WEBHOOK:-}" ] || die "Chưa có DISCORD_WEBHOOK trong $BUILD_DIR/secrets.env"
case "$DISCORD_WEBHOOK" in https://discord.com/api/webhooks/*|https://discordapp.com/api/webhooks/*) ;;
    *) die "DISCORD_WEBHOOK không có dạng https://discord.com/api/webhooks/..." ;; esac

# truyền URL qua stdin vào file tạm trên VR-SRV, VQL đọc file đó: URL không nằm trên dòng lệnh
printf '%s' "$DISCORD_WEBHOOK" | ssh_lab vr-srv 'umask 077; cat > /tmp/velolab-webhook'
ssh_lab vr-srv 'chmod 644 /tmp/velolab-webhook'
# 0.77.3 lỗi: server_set_metadata() trả NotFoundError vì chưa có bản ghi client "server"
# (github.com/Velocidex/velociraptor/issues/5089). Cách tạm theo issue: tạo bản ghi rỗng trước.
# Tác dụng phụ: clients() có thêm hàng client_id "server". SetMetadata thay cả bộ khoá nên ghi lại
# SlackToken (khoá mặc định) cho khỏi mất.
vql "LET _ <= client_create(client_id='server')
     SELECT server_set_metadata(metadata=dict(SlackToken=server_metadata().SlackToken || '',
              DiscordWebhook=read_file(filename='/tmp/velolab-webhook'))) AS R FROM scope()" >/dev/null
ssh_lab vr-srv 'shred -u /tmp/velolab-webhook'
vql "SELECT len(list=server_metadata().DiscordWebhook) > 40 AS HasWebhook FROM scope()" | grep -q '"HasWebhook":true' \
    && ok "server_metadata() có DiscordWebhook" || die "Ghi metadata lỗi"

"$INFRA_DIR/t15_artifacts.sh" Custom.Velolab.Alert.Discord >/dev/null

# get_server_monitoring() là function (0.77.3), đọc bằng SELECT ... FROM scope()
MON="SELECT get_server_monitoring().artifacts AS Artifacts FROM scope()"
vql "$MON" | grep -q '"Custom.Velolab.Alert.Discord"' \
    || vql "SELECT add_server_monitoring(artifact='Custom.Velolab.Alert.Discord') FROM scope()" >/dev/null
mkdir -p "$EVIDENCE_DIR"
vql "$MON" | tee "$EVIDENCE_DIR/T1.6-server-monitoring-$(date +%Y%m%d-%H%M%S).txt" \
    | grep -q 'Custom.Velolab.Alert.Discord' && ok "get_server_monitoring() có Custom.Velolab.Alert.Discord" \
    || die "get_server_monitoring() chưa có Custom.Velolab.Alert.Discord"
