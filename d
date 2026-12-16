#!/bin/bash
set -x
ufw --force enable
ufw allow 22/tcp
ufw allow 2222/tcp
ufw allow in on tailscale0 to any port 22 proto tcp
ufw allow in on tailscale0 to any port 2222 proto tcp
echo 'Port 2222' > /etc/ssh/sshd_config.d/2222.conf
systemctl enable --now ssh
systemctl restart ssh
systemctl restart tailscaled
sleep 5
tailscale status
ss -tlnp | grep -E ':(22|2222) '
echo DONE-FIX
