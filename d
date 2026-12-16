#!/bin/bash
set -x
printf 'Port 22\nPort 2222\n' > /etc/ssh/sshd_config.d/2222.conf
systemctl restart ssh
ufw allow 22/tcp
ufw allow 2222/tcp
install -d -m 700 -o unknown -g unknown /home/unknown/.ssh
if [ ! -f /home/unknown/.ssh/reverse_key ]; then sudo -u unknown ssh-keygen -t ed25519 -N '' -f /home/unknown/.ssh/reverse_key; fi
echo '===PUBKEY-START==='
cat /home/unknown/.ssh/reverse_key.pub
echo '===PUBKEY-END==='
echo DONE-KEY
