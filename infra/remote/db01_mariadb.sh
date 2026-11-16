#!/usr/bin/env bash
# T7.2 - DB01: MariaDB có general log, user `dvwa` chỉ đăng nhập được từ WEB01.
# Chạy trong DB01 bằng sudo (t71_linux.sh db đẩy file này lên).
#   db01_mariadb.sh <ip-bind-của-DB01> <ip-WEB01> <mật khẩu user dvwa>
# apt chỉ chạy được trong lúc FW01 còn luật tạm của t71_linux.sh apt-open.
set -euo pipefail
BIND="$1" WEB="$2" PASS="$3"
CNF=/etc/mysql/mariadb.conf.d/60-velolab.cnf
export DEBIAN_FRONTEND=noninteractive

if ! command -v mariadb >/dev/null; then
    apt-get update -qq
    # --no-remove: dừng lại nếu apt muốn gỡ gói nào (thay cho việc đọc dòng Remove: bằng mắt)
    apt-get install -y --no-remove mariadb-server
fi
for c in mariadb mariadb-dump; do
    command -v $c >/dev/null || { echo "[x] thiếu $c sau khi cài"; exit 1; }
done
echo "--- which mariadb mariadb-dump"; which mariadb mariadb-dump

# general log: nguồn log của KB5 (design.md §1.5, artifact Custom.Velolab.Linux.MariaDBEvents)
install -d -o mysql -g adm -m 2750 /var/log/mysql
cat > "$CNF" <<EOF
# T7.2 (design.md KB5 chuẩn bị) - sinh bởi infra/remote/db01_mariadb.sh
[mysqld]
general_log = 1
general_log_file = /var/log/mysql/mysql.log
bind-address = $BIND
# Vùng SERVER không ra được DNS (luật FW01), mà MariaDB mặc định tra ngược tên của client:
# mỗi lần WEB01 mở kết nối sẽ chờ hết thời gian DNS (đo được 20 s/trang DVWA). Quyền của user
# dvwa vốn ghi theo IP nên tắt tra tên không mất gì.
skip-name-resolve = 1
EOF
chmod 644 "$CNF"
systemctl restart mariadb
for i in $(seq 15); do mariadb -e 'SELECT 1' >/dev/null 2>&1 && break; sleep 2; done

mariadb -e "CREATE DATABASE IF NOT EXISTS dvwa;"
mariadb -e "CREATE USER IF NOT EXISTS 'dvwa'@'$WEB' IDENTIFIED BY '$PASS';"
mariadb -e "ALTER USER 'dvwa'@'$WEB' IDENTIFIED BY '$PASS';"
mariadb -e "GRANT ALL PRIVILEGES ON dvwa.* TO 'dvwa'@'$WEB';"
mariadb -e "FLUSH PRIVILEGES;"

echo "--- SHOW VARIABLES LIKE 'general_log%'"
mariadb -e "SHOW VARIABLES LIKE 'general_log%';"
echo "--- user dvwa (host phải là WEB01 $WEB)"
mariadb -e "SELECT user, host FROM mysql.user WHERE user='dvwa';"
echo "--- cổng 3306 đang nghe"
ss -tlnp | grep 3306 || echo "(không thấy 3306)"
echo "--- $CNF"
cat "$CNF"
echo "--- kích thước general log"
ls -l /var/log/mysql/mysql.log
