#!/usr/bin/env bash
# Cody's laptop server bootstrap for Debian 13 (Trixie).
#
# Run AFTER a minimal Debian install (no desktop needed), as your normal user:
#   bash bootstrap.sh
#
# What it does:
#   - updates the system and installs SSH, sudo, firewall, auto security updates
#   - adds Muse's SSH *public* key so Muse can log in over Tailscale
#     (public keys are not secret; delete that line from ~/.ssh/authorized_keys
#      any time to revoke Muse's access)
#   - installs Tailscale and starts the login (you approve the link it prints)
#   - stops the laptop sleeping when the lid closes, Wi-Fi power-save off
#   - firewall: SSH + DNS only from your home network / Tailscale, nothing public
#
# What it does NOT do:
#   - it does not touch your disks or partitions
#   - it does not install Pi-hole yet (we do that together once SSH works,
#     so we can test DNS before pointing the whole house at it)

set -euo pipefail

MUSE_PUBKEY="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOWZenQYqH/mr6IiuNw/SAghx5NgvlVJI0TF8n/DpfnP hatch"
HOSTNAME_WANTED="${HOSTNAME_WANTED:-cody-server}"

# --- who are we setting up? -------------------------------------------------
TARGET_USER="${TARGET_USER:-${SUDO_USER:-$(id -un)}}"
if [ "$TARGET_USER" = "root" ]; then
  read -rp "Username to set up (the one you created in the installer): " TARGET_USER
fi
id "$TARGET_USER" >/dev/null 2>&1 || { echo "User '$TARGET_USER' does not exist."; exit 1; }
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

# --- sudo wrapper -----------------------------------------------------------
if [ "$(id -u)" -eq 0 ]; then SUDO=""; else SUDO="sudo"; fi

echo "==> Setting up user '$TARGET_USER', hostname '$HOSTNAME_WANTED'"
$SUDO hostnamectl set-hostname "$HOSTNAME_WANTED" || true

# --- packages ---------------------------------------------------------------
echo "==> Updating and installing base packages (this is the slow part)"
export DEBIAN_FRONTEND=noninteractive
$SUDO apt-get update
$SUDO apt-get -y full-upgrade
$SUDO apt-get install -y \
  openssh-server sudo curl ca-certificates gnupg ufw \
  unattended-upgrades git tmux htop iw

$SUDO usermod -aG sudo "$TARGET_USER"

# --- SSH --------------------------------------------------------------------
echo "==> Configuring SSH"
$SUDO install -d -m 700 -o "$TARGET_USER" -g "$TARGET_USER" "$USER_HOME/.ssh"
AUTH_KEYS="$USER_HOME/.ssh/authorized_keys"
$SUDO touch "$AUTH_KEYS"
if ! $SUDO grep -qF "$MUSE_PUBKEY" "$AUTH_KEYS"; then
  echo "$MUSE_PUBKEY" | $SUDO tee -a "$AUTH_KEYS" >/dev/null
  echo "    Muse's public key added."
else
  echo "    Muse's public key already present."
fi
$SUDO chown "$TARGET_USER:$TARGET_USER" "$AUTH_KEYS"
$SUDO chmod 600 "$AUTH_KEYS"

# Password login stays ON for now so you can't lock yourself out.
# Once Muse confirms key login works, we can switch it off together.
$SUDO tee /etc/ssh/sshd_config.d/10-cody-server.conf >/dev/null <<'EOF'
PermitRootLogin no
PasswordAuthentication yes
PubkeyAuthentication yes
EOF
$SUDO systemctl enable --now ssh
$SUDO systemctl restart ssh

# --- never sleep ------------------------------------------------------------
echo "==> Disabling sleep / lid-close suspend"
$SUDO systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target >/dev/null 2>&1 || true
$SUDO install -d /etc/systemd/logind.conf.d
$SUDO tee /etc/systemd/logind.conf.d/10-no-sleep.conf >/dev/null <<'EOF'
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
IdleAction=ignore
EOF
# (logind picks this up on next reboot; restarting it mid-script can
#  kick your login session, so we don't.)

# Wi-Fi power-save off (survives reboot via a small service)
$SUDO tee /etc/systemd/system/wifi-powersave-off.service >/dev/null <<'EOF'
[Unit]
Description=Disable Wi-Fi power saving
After=network.target

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'for i in /sys/class/net/wl*; do [ -e "$i" ] && /usr/sbin/iw dev "$(basename "$i")" set power_save off || true; done'
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
$SUDO systemctl daemon-reload
$SUDO systemctl enable --now wifi-powersave-off.service || true

# --- automatic security updates ---------------------------------------------
echo "==> Enabling automatic security updates"
$SUDO tee /etc/apt/apt.conf.d/20auto-upgrades >/dev/null <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
$SUDO systemctl enable --now unattended-upgrades || true

# --- firewall ---------------------------------------------------------------
echo "==> Firewall: SSH + DNS from home network and Tailscale only"
$SUDO ufw default deny incoming
$SUDO ufw default allow outgoing
$SUDO ufw allow from 192.168.1.0/24 to any port 22 proto tcp comment 'SSH from LAN'
$SUDO ufw allow in on tailscale0 to any port 22 proto tcp comment 'SSH from Tailscale'
# DNS ports ready for Pi-hole, LAN only:
$SUDO ufw allow from 192.168.1.0/24 to any port 53 proto udp comment 'DNS from LAN'
$SUDO ufw allow from 192.168.1.0/24 to any port 53 proto tcp comment 'DNS from LAN'
$SUDO ufw --force enable

# --- Tailscale --------------------------------------------------------------
echo "==> Installing Tailscale"
. /etc/os-release
CODENAME="${VERSION_CODENAME:-trixie}"
$SUDO install -d -m 0755 /usr/share/keyrings
curl -fsSL "https://pkgs.tailscale.com/stable/debian/${CODENAME}.noarmor.gpg" \
  | $SUDO tee /usr/share/keyrings/tailscale-archive-keyring.gpg >/dev/null
curl -fsSL "https://pkgs.tailscale.com/stable/debian/${CODENAME}.tailscale-keyring.list" \
  | $SUDO tee /etc/apt/sources.list.d/tailscale.list >/dev/null
$SUDO apt-get update
$SUDO apt-get install -y tailscale
$SUDO systemctl enable --now tailscaled

echo
echo "==> Joining your Tailscale network."
echo "    A login link will print below. Open it on your phone/computer"
echo "    and approve this device. (Creates a free account if you don't have one.)"
echo
# --accept-dns=false: this box will BE the DNS server, it must not take
# DNS settings from Tailscale or we can get a resolution loop.
$SUDO tailscale up --hostname="$HOSTNAME_WANTED" --accept-dns=false

echo
echo "================ DONE ================"
echo "Hostname:      $(hostname)"
echo "LAN IP:        $(hostname -I | awk '{print $1}')"
echo "Tailscale IP:  $($SUDO tailscale ip -4 2>/dev/null || echo 'not connected yet')"
echo "SSH user:      $TARGET_USER"
echo
echo "Tell Muse the Tailscale IP above and Muse will test the SSH login."
echo "Next steps we do together: static LAN IP, Pi-hole, second bot build."
