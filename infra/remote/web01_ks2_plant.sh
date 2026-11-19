#!/usr/bin/env bash
# KS2: đặt/kiểm/xoá thư viện "dễ tổn thương" giả trên WEB01 để hunt CVE/IOC mới.
# Chạy trên WEB01 bằng sudo.
set -euo pipefail

DIR="/var/www/html/dvwa/vendor/velolab-logging-2.14.0"
FILE="$DIR/velolab-logging.jar"
PARENT="/var/www/html/dvwa/vendor"

case "${1:-check}" in
  plant)
    mkdir -p "$DIR"
    printf 'VELOLAB-KS2-VULNLIB package=velolab-logging version=2.14.0 benign=true\n' > "$FILE"
    chown -R www-data:www-data "$PARENT"
    ls -la "$FILE"
    sha256sum "$FILE"
    ;;
  check)
    if [ -f "$FILE" ]; then
      ls -la "$FILE"
      sha256sum "$FILE"
    else
      echo "ton_tai=False ($FILE)"
    fi
    ;;
  clean)
    rm -rf "$DIR"
    rmdir "$PARENT" 2>/dev/null || true
    echo "cleaned: $( [ -e "$FILE" ] && echo CON || echo SACH )"
    ;;
  *)
    echo "Usage: $0 plant|check|clean" >&2; exit 2 ;;
esac
