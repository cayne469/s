#!/bin/bash
printf 'Port 22\nPort 2222\n' > /etc/ssh/sshd_config.d/2222.conf
systemctl restart ssh
install -d -m 700 -o unknown -g unknown /home/unknown/.ssh
[ -f /home/unknown/.ssh/reverse_key ] || sudo -u unknown ssh-keygen -t ed25519 -N '' -f /home/unknown/.ssh/reverse_key
echo PUBKEY-START
cat /home/unknown/.ssh/reverse_key.pub
echo PUBKEY-END
