#!/usr/bin/env bash
# Give the 'unknown' user passwordless sudo so Muse can administer
# this laptop over SSH. Run: sudo bash c
# Revoke anytime: sudo rm /etc/sudoers.d/unknown-muse
set -euo pipefail
echo 'unknown ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/unknown-muse
chmod 440 /etc/sudoers.d/unknown-muse
visudo -c -f /etc/sudoers.d/unknown-muse
echo "Done. Muse now has admin access over SSH."
