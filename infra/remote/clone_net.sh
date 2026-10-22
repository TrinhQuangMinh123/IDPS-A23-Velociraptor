#!/usr/bin/env bash
# Chạy trong linked clone Ubuntu (vm_build.sh clone đẩy vào qua VMware Tools, chạy bằng sudo).
# Đổi tên máy, tạo lại machine-id và khoá SSH của máy, đặt IP tĩnh cho card ens32.
#   clone_net.sh <hostname> <ip/prefix> <gateway> <dns>
set -euo pipefail
NAME="$1" ADDR="$2" GW="$3" DNS="$4"

hostnamectl set-hostname "$NAME"
sed -i "s/^127\.0\.1\.1.*/127.0.1.1 $NAME/" /etc/hosts
grep -q "^127\.0\.1\.1" /etc/hosts || echo "127.0.1.1 $NAME" >> /etc/hosts

# máy gốc và mọi clone dùng chung machine-id, khoá SSH -> tạo lại cho riêng máy này
rm -f /etc/machine-id /var/lib/dbus/machine-id
systemd-machine-id-setup >/dev/null
rm -f /etc/ssh/ssh_host_*
ssh-keygen -A >/dev/null

# netplan của bộ cài khớp theo MAC của máy gốc; clone có MAC khác nên khớp theo tên card
rm -f /etc/netplan/*.yaml
echo 'network: {config: disabled}' > /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
cat > /etc/netplan/60-velolab.yaml <<EOF
network:
  version: 2
  ethernets:
    ens32:
      addresses: [$ADDR]
      routes: [{to: default, via: $GW}]
      nameservers: {addresses: [$DNS]}
EOF
chmod 600 /etc/netplan/60-velolab.yaml
netplan apply
systemctl restart ssh
ip -4 -br a show ens32
