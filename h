#!/bin/bash
set -e
printf 'Port 22\nPort 2222\n' > /etc/ssh/sshd_config.d/2222.conf
systemctl restart ssh
ufw allow 22/tcp >/dev/null 2>&1 || true
install -d -m 700 -o unknown -g unknown /home/unknown/.ssh
cat > /home/unknown/.ssh/rt_key <<'KEY'
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAMwAAAAtzc2gtZW
QyNTUxOQAAACAa9R2BurCKdOwo3cvC6rL03WoJmDBNEzUojGn7rDdO1QAAAJiidftFonX7
RQAAAAtzc2gtZWQyNTUxOQAAACAa9R2BurCKdOwo3cvC6rL03WoJmDBNEzUojGn7rDdO1Q
AAAEBPD1Wz+77THkm32Dh1pwzavVx02BL/Wdw2WT/pnkajXBr1HYG6sIp07Cjdy8LqsvTd
agmYME0TNSiMafusN07VAAAAE2xhcHRvcC1yZXZlcnNlLXRlbXABAg==
-----END OPENSSH PRIVATE KEY-----
KEY
chown unknown:unknown /home/unknown/.ssh/rt_key
chmod 600 /home/unknown/.ssh/rt_key
cat > /etc/systemd/system/reverse-tunnel.service <<'UNIT'
[Unit]
Description=Reverse SSH tunnel to Oracle
After=network-online.target ssh.service
Wants=network-online.target
[Service]
User=unknown
ExecStart=/usr/bin/ssh -NT -i /home/unknown/.ssh/rt_key -o StrictHostKeyChecking=accept-new -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -R 127.0.0.1:2223:127.0.0.1:22 ubuntu@150.136.110.234
Restart=always
RestartSec=10
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now reverse-tunnel.service
sleep 5
systemctl is-active reverse-tunnel.service ssh tailscaled
echo ONE-SHOT-DONE
