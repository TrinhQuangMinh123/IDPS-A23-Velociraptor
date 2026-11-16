#!/usr/bin/env bash
# T7.4 - WEB01: Apache + PHP + DVWA trỏ database của DB01, mức bảo mật low (để KB4 upload .php).
# Chạy trong WEB01 bằng sudo (t71_linux.sh web đẩy file này lên).
#   web01_dvwa.sh <ip-DB01> <mật khẩu user dvwa>
# apt và git clone chỉ chạy được trong lúc FW01 còn luật tạm của t71_linux.sh apt-open.
set -euo pipefail
DB="$1" PASS="$2"
ROOT=/var/www/html/dvwa
export DEBIAN_FRONTEND=noninteractive

if ! command -v apache2ctl >/dev/null || ! command -v auditctl >/dev/null; then
    apt-get update -qq
    # --no-remove: dừng lại nếu apt muốn gỡ gói nào
    apt-get install -y --no-remove apache2 php libapache2-mod-php php-mysqli php-gd \
        auditd nftables git curl netcat-openbsd
fi
for c in apache2ctl auditctl nft git curl nc php; do
    command -v $c >/dev/null || { echo "[x] thiếu $c sau khi cài"; exit 1; }
done
echo "--- which apache2ctl auditctl nft git"; which apache2ctl auditctl nft git
# WebShellExec (KB4 §4.4) đọc execve qua audit() của Velociraptor, dùng socket netlink audit.
# auditd daemon chiếm socket unicast đó, nên tắt+mask daemon (giữ gói để có binary auditctl);
# Velociraptor tự cài luật procmon và đọc audit. Xem design.md §4.4.
systemctl disable --now auditd >/dev/null 2>&1 || true
systemctl mask auditd >/dev/null 2>&1 || true
echo "--- auditd daemon (mong đợi inactive, Velociraptor tự quản audit): $(systemctl is-active auditd 2>&1)"
php -r 'exit(extension_loaded("mysqli") ? 0 : 1);' || { echo "[x] PHP không có mysqli"; exit 1; }
echo "--- php $(php -r 'echo PHP_VERSION;') có mysqli, gd: $(php -r 'echo extension_loaded("gd") ? "co" : "khong";')"

if [ ! -d "$ROOT/.git" ]; then
    rm -rf "$ROOT"
    git clone --depth 1 https://github.com/digininja/DVWA.git "$ROOT"
fi
cd "$ROOT"
echo "--- DVWA $(git log -1 --format='%h %ad' --date=short)"

[ -f config/config.inc.php ] || cp config/config.inc.php.dist config/config.inc.php
# Bản DVWA 2026-10 ghi mỗi khoá dạng `getenv('DB_SERVER') ?: '127.0.0.1';`, nên chỉ thay chuỗi
# mặc định sau `?:` (giữ nguyên cách đọc biến môi trường của DVWA).
set_dvwa() {   # $1 khoá, $2 giá trị
    sed -i -E "s|^(\\\$_DVWA\[ *'$1' *\][[:space:]]*=.*\?:[[:space:]]*)'[^']*'|\1'$2'|" config/config.inc.php
    grep -qE "^\\\$_DVWA\[ *'$1' *\].*'$2'" config/config.inc.php \
        || { echo "[x] chưa đặt được $1 trong config.inc.php"; grep -n "'$1'" config/config.inc.php; exit 1; }
}
set_dvwa db_server "$DB"
set_dvwa db_user dvwa
set_dvwa db_password "$PASS"
set_dvwa db_database dvwa
set_dvwa default_security_level low
echo "--- config.inc.php (ẩn dòng mật khẩu)"
grep -E "^\\\$_DVWA\[ *'(db_server|db_user|db_database|db_port|default_security_level)'" config/config.inc.php

# DVWA ghi file trong thư mục của chính nó (upload, phpids log) nên cả cây thuộc www-data
chown -R www-data:www-data "$ROOT"
systemctl enable --now apache2 >/dev/null
systemctl restart apache2
sleep 2

# Tạo bảng của DVWA: bấm "Create / Reset Database" của setup.php bằng curl (có user_token)
CJ=$(mktemp); trap 'rm -f "$CJ"' EXIT   # giữ lại /tmp/dvwa-*.html để dò lỗi
tok() { grep -o "user_token' *value='[0-9a-f]*" "$1" | head -1 | sed "s/.*value='//"; }
curl -s -c "$CJ" http://127.0.0.1/dvwa/setup.php -o /tmp/dvwa-setup.html
T=$(tok /tmp/dvwa-setup.html)
[ -n "$T" ] || { echo "[x] không đọc được user_token của setup.php"; head -5 /tmp/dvwa-setup.html; exit 1; }
curl -s -b "$CJ" -c "$CJ" --data-urlencode "create_db=Create / Reset Database" \
    --data-urlencode "user_token=$T" http://127.0.0.1/dvwa/setup.php -o /tmp/dvwa-setup2.html
echo "--- setup.php trả về (kết luận thật lấy từ SHOW TABLES trên DB01, không từ trang này)"
grep -oiE 'database (has been )?created[^<]*|setup successful|could not connect[^<]*|access denied[^<]*' \
    /tmp/dvwa-setup2.html | sort -u || echo "(không có dòng nào khớp, đọc /tmp/dvwa-setup2.html trong WEB01)"

# Đăng nhập thử bằng tài khoản mặc định của DVWA
curl -s -c "$CJ" http://127.0.0.1/dvwa/login.php -o /tmp/dvwa-login.html
T=$(tok /tmp/dvwa-login.html)
echo "--- đăng nhập admin (302 tới index.php là đạt)"
curl -s -b "$CJ" -c "$CJ" -o /dev/null -w '%{http_code} %{redirect_url}\n' \
    -d username=admin -d password=password -d Login=Login --data-urlencode "user_token=$T" \
    http://127.0.0.1/dvwa/login.php

echo "--- curl -sI http://127.0.0.1/"
curl -sI http://127.0.0.1/ | head -3
echo "--- curl -sI http://127.0.0.1/dvwa/login.php"
curl -sI http://127.0.0.1/dvwa/login.php | head -1
echo "--- auditctl -l (luật procmon do artifact ở T8.1 cài, giờ còn rỗng là đúng)"
auditctl -l
echo "--- hai dòng cuối access.log"
tail -2 /var/log/apache2/access.log
