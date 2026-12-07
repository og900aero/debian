#!/bin/bash

set -x

# log all commands
exec > >(tee -a "output.log") 2>&1

apt update && apt upgrade -y && apt install -y sudo curl
usermod -aG sudo shyciii

# Add contrib, non-free non-free-firmware backports
cat <<EOF >/etc/apt/sources.list
deb http://deb.debian.org/debian trixie main contrib non-free non-free-firmware
deb http://deb.debian.org/debian trixie-updates main contrib non-free non-free-firmware
deb http://security.debian.org/debian-security trixie-security main contrib non-free non-free-firmware
deb http://deb.debian.org/debian trixie-backports main contrib non-free non-free-firmware
EOF
rm -f /etc/apt/sources.list.d/debian.sources
apt update

# Sound and bluetooth
apt install -y pipewire-audio pavucontrol blueman
systemctl enable --now bluetooth

# Window management software and add-ons
apt install -y xwayland dunst libnotify-bin acpi brightnessctl cliphist swaybg grim slurp wf-recorder wlrctl kanshi

# Fonts
apt install -y fonts-font-awesome fonts-dejavu ttf-mscorefonts-installer fonts-noto-color-emoji
# apt install -y font-manager

# File manager add-ons
apt install -y unrar-free libfuse3-4 ifuse sshfs mediainfo zip unzip zstd 7zip poppler-utils ffmpegthumbnailer xlsx2csv bat catdoc docx2txt jq libimage-exiftool-perl chafa

# Other programs
apt install -y imagemagick libreoffice libreoffice-gtk3 libreoffice-l10n-hu transmission-gtk gnome-calculator mpv rsync grsync btop inxi ffmpeg ncdu zoxide fastfetch fd-find

# For compiles
apt install -y libxft-dev build-essential cmake make pkg-config fontconfig libxinerama-dev libxcb-res0 libgtkmm-3.0-dev libimlib2-dev libdbus-1-dev libx11-xcb-dev libxcb-res0-dev libyajl-dev libevent-dev bison ncurses-dev libxcb-util-dev libxcb-icccm4-dev libxcb-keysyms1-dev libxcb-ewmh-dev libxcb-randr0-dev libxcb-cursor-dev libxcb-xinerama0-dev automake 

# Others
apt install -y apt-file testdisk tealdeer ripgrep git-delta libsecret-tools cuetools shntool flac eza psmisc gnome-keyring heif-gdk-pixbuf bc zenity ncal yamllint speedtest-cli keyutils gpg
apt-file update

# Lockscreen
apt install -y -t trixie-backports hyprlock

# Install LocalSend
wget https://github.com/localsend/localsend/releases/download/v1.18.2/LocalSend-1.18.2-linux-x86-64.deb
dpkg -i LocalSend-1.18.2-linux-x86-64.deb
rm -rf LocalSend-1.18.2-linux-x86-64.deb
apt install -f -y

# Install fish shell
echo 'deb http://download.opensuse.org/repositories/shells:/fish:/release:/4/Debian_13/ /' | sudo tee /etc/apt/sources.list.d/shells:fish:release:4.list
curl -fsSL https://download.opensuse.org/repositories/shells:fish:release:4/Debian_13/Release.key | gpg --dearmor | sudo tee /etc/apt/trusted.gpg.d/shells_fish_release_4.gpg > /dev/null
apt update
apt install -y fish
chsh -s /usr/bin/fish shyciii

# install Chrome
wget https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
apt install -y ./google-chrome-stable_current_amd64.deb
rm -f google-chrome-stable_current_amd64.deb

# Mount Data partition and privilege settings
mkdir -p /home/Data
chmod 744 /home/Data
chown shyciii:users /home/Data

# Modify fstab
sed -i 's/errors=remount-ro/defaults,relatime/g' /etc/fstab
sed -i 's/home\/Data      ext4    defaults/home\/Data      ext4    defaults,relatime/g' /etc/fstab

# Modify grub timeout
sed -i 's/GRUB_TIMEOUT=5/GRUB_TIMEOUT=2/g' /etc/default/grub
sed -i 's/quiet/loglevel=3/g' /etc/default/grub
update-grub

# Create and set swap file
SWAPFILE=/swapfile
SWAP_MIB=$(awk '/MemTotal/ {print int(($2 + 1048575) / 1048576) * 1024}' /proc/meminfo)
dd if=/dev/zero of="$SWAPFILE" bs=1M count="$SWAP_MIB" status=progress
chmod 600 "$SWAPFILE"
mkswap "$SWAPFILE"
swapon "$SWAPFILE"
echo "$SWAPFILE     none     swap    defaults    0    0" >> /etc/fstab

# Set hibernation
RESUME_UUID=$(findmnt -no UUID -T "$SWAPFILE")
RESUME_OFFSET=$(filefrag -v "$SWAPFILE" | awk 'NR==4 {gsub(/\./, "", $4); print $4}')
sed -i -E 's/ ?resume(_offset)?=[^ "]*//g' /etc/default/grub
sed -i -E "s/^(GRUB_CMDLINE_LINUX_DEFAULT=\"[^\"]*)\"/\1 resume=UUID=$RESUME_UUID resume_offset=$RESUME_OFFSET\"/" /etc/default/grub
echo "RESUME=UUID=$RESUME_UUID" > /etc/initramfs-tools/conf.d/resume
echo "RESUME_OFFSET=$RESUME_OFFSET" >> /etc/initramfs-tools/conf.d/resume
update-grub
update-initramfs -u -k all

# Enable BBR network congestion
echo "net.core.default_qdisc = fq" >> /etc/sysctl.d/local.conf
echo "net.ipv4.tcp_congestion_control = bbr" >> /etc/sysctl.d/local.conf

# Other sysctl config
echo "net.core.rmem_max=4194304" >> /etc/sysctl.d/local.conf
echo "net.core.wmem_max=4194304" >> /etc/sysctl.d/local.conf
echo "vm.swappiness=10" >> /etc/sysctl.d/local.conf
echo "vm.vfs_cache_pressure=75" >> /etc/sysctl.d/local.conf
echo "kernel.nmi_watchdog=0" >> /etc/sysctl.d/local.conf
echo "vm.min_free_kbytes=81920" >> /etc/sysctl.d/local.conf
echo "#vm.dirty_ratio=10" >> /etc/sysctl.d/local.conf
echo "#vm.dirty_background_ratio=3" >> /etc/sysctl.d/local.conf
echo "# Little write buffer for pendrive-copy's progress bar shows the real value" >> /etc/sysctl.d/local.conf
echo "vm.dirty_bytes=67108864" >> /etc/sysctl.d/local.conf
echo "vm.dirty_background_bytes=16777216" >> /etc/sysctl.d/local.conf
sysctl -q -p /etc/sysctl.d/local.conf

mkdir -p /etc/systemd/journald.conf.d /etc/systemd/system.conf.d /etc/systemd/logind.conf.d
# change log settings
printf '[Journal]\nMaxRetentionSec=15day\n' > /etc/systemd/journald.conf.d/60-local.conf
# Set timeout
printf '[Manager]\nDefaultTimeoutStopSec=5s\n' > /etc/systemd/system.conf.d/60-local.conf
# Set notebook's lid settings
printf '[Login]\nHandleLidSwitch=ignore\nHandleLidSwitchExternalPower=ignore\nHandleLidSwitchDocked=ignore\n' > /etc/systemd/logind.conf.d/60-local.conf

# Disable services
systemctl mask suspend-then-hibernate.target hybrid-sleep.target suspend.target

# Install Oh-my-posh
#curl -s https://ohmyposh.dev/install.sh | bash -s -- -d /usr/local/bin

# Install fresh text editor
curl -sL $(curl -s https://api.github.com/repos/sinelaw/fresh/releases/latest | grep "browser_download_url.*_$(dpkg --print-architecture)\.deb"\" | cut -d '"' -f 4) -o fresh-editor.deb && dpkg -i fresh-editor.deb
rm -f fresh-editor.deb

# Eligibility for a regular user when attaching a fusemount
sed -i 's/#user_allow_other/user_allow_other/' /etc/fuse.conf

# Firewall configuration
cat <<'EOF' > /etc/nftables.conf
#!/usr/sbin/nft -f

flush ruleset

table inet filter {
	chain input {
	      type filter hook input priority 0; policy drop;

	      # accept any localhost traffic
	      iif lo accept

          # Drop invalid connections
          ct state invalid drop

	      # accept traffic originated from us
	      ct state { established, related } accept
	
	      # accept neighbour discovery otherwise IPv6 connectivity breaks
	      icmpv6 type { nd-neighbor-solicit, nd-router-advert, nd-neighbor-advert } accept

          # SMB
          #ip saddr 192.168.0.0/24 tcp dport { 139, 445 } ct state new accept	
		  #ip saddr 192.168.0.0/24 udp dport { 137, 138 }	ct state new accept

          # Localsend
          ip saddr 192.168.0.0/24 meta l4proto { tcp, udp } th dport 53317 ct state new accept
          ip saddr 172.20.0.0/16 meta l4proto { tcp, udp } th dport 53317 ct state new accept
          # Torrent
          ip daddr 192.168.0.0/24 tcp dport 51413 ct state new accept
          ip daddr 192.168.0.0/24 udp dport 51413 ct state new accept
	}
	chain forward {
          type filter hook forward priority 0; policy drop;
	}
	chain output {
          type filter hook output priority 0; policy accept;
	}
}
EOF
systemctl enable --now nftables.service

# Restore own config files
tar -xvf /home/Data/Linux/Backup/home_backup_debian.tar.zst --directory /home/shyciii

chown -R shyciii:shyciii /home/shyciii/

mkdir -p /root/.config
ln -s /home/shyciii/.config/lf /root/.config/lf
ln -s /home/shyciii/.config/fresh /root/.config/fresh
mkdir -p /root/.config/micro
for f in settings.json bindings.json syntax colorschemes; do sudo ln -sfn /home/shyciii/.config/micro/$f /root/.config/micro/$f; done
cp -vr /home/shyciii/usr/local/bin/* /usr/local/bin
rm -rfv /home/shyciii/usr

# Download newest micro text editor
wget https://github.com/micro-editor/micro/releases/download/nightly/micro-nightly-linux64.tar.gz
tar xzvf micro-nightly-linux64.tar.gz
mkdir -p "/home/shyciii/.local/bin"
mv -fv micro-nightly/micro "/home/shyciii/.local/bin"
chown shyciii:shyciii /home/shyciii/.local/bin/micro
rm -rf micro-nightly micro-nightly-linux64.tar.gz

# Set default terminal emulator
# update-alternatives --install /usr/bin/x-terminal-emulator x-terminal-emulator /usr/bin/foot 100
update-alternatives --install /usr/bin/x-terminal-emulator x-terminal-emulator /home/shyciii/.local/bin/kitty 100

# Set default text editor
# update-alternatives --install /usr/bin/editor editor /usr/bin/fresh 100
update-alternatives --install /usr/bin/editor editor /home/shyciii/.local/bin/micro 100

# Trash folder settings
mkdir -p /home/Data/.Trash
chmod a+rw /home/Data/.Trash
chmod +t /home/Data/.Trash

# Printing
#apt install -y cups system-config-printer printer-driver-escpr
#usermod -aG lp,lpadmin shyciii
#lpadmin -p EpsonL3060 -E -v socket://192.168.0.105:9100 -m escpr:0/cups/model/epson-inkjet-printer-escpr/Epson-L3060_Series-epson-escpr-en.ppd

# Network management
apt install -y network-manager network-manager-gnome wireguard-tools openresolv

cat <<'EOF' > /etc/network/interfaces
source /etc/network/interfaces.d/*
auto lo
iface lo inet loopback
EOF

# Less boot-up time
systemctl disable NetworkManager-wait-online.service
systemctl mask NetworkManager-wait-online.service

# Turn off Wifi when an ethernet cable is connected
cat <<'EOF' > /etc/NetworkManager/dispatcher.d/70-wifi-wired-exclusive.sh
#!/bin/bash
export LC_ALL=C

enable_disable_wifi ()
{
    result=$(nmcli dev | grep "ethernet" | grep -w "connected")
    if [ -n "$result" ]; then
        nmcli radio wifi off
    else
        nmcli radio wifi on
    fi
}

if [ "$2" = "up" ]; then
    enable_disable_wifi
fi

if [ "$2" = "down" ]; then
    enable_disable_wifi
fi
EOF
chown root:root /etc/NetworkManager/dispatcher.d/70-wifi-wired-exclusive.sh
chmod 744 /etc/NetworkManager/dispatcher.d/70-wifi-wired-exclusive.sh
systemctl restart NetworkManager

# Turn off powersafe on wifi driver
cat <<'EOF' > /etc/NetworkManager/conf.d/wifi-powersave.conf
[connection]
wifi.powersave = 2
EOF

# Custom name resolution
cat <<'EOF' > /etc/NetworkManager/NetworkManager.conf
[main]
plugins=ifupdown,keyfile
dns=none
systemd-resolved=false

[ifupdown]
managed=false
EOF
cat <<'EOF' > /etc/resolv.conf
nameserver 1.1.1.1
nameserver 8.8.8.8
nameserver 8.8.4.4
EOF

# Default programs under root user
cat <<'EOF' > /root/.bashrc
export VISUAL=fresh
export EDITOR=fresh
EOF

# Stronger security setting for SSH client
cat <<'EOF' >> /etc/ssh/ssh_config
KexAlgorithms mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com,curve25519-sha256,curve25519-sha256@libssh.org
HostKeyAlgorithms ssh-ed25519-cert-v01@openssh.com,ssh-ed25519,sk-ssh-ed25519-cert-v01@openssh.com,sk-ssh-ed25519@openssh.com
PubkeyAcceptedAlgorithms ssh-ed25519-cert-v01@openssh.com,ssh-ed25519,sk-ssh-ed25519-cert-v01@openssh.com,sk-ssh-ed25519@openssh.com
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com
EOF

# sudo to add EDITOR environment and possibility to restart and shutdown a given user without password
cat <<'EOF' > /etc/sudoers.d/custom
Defaults    env_keep += "EDITOR"
shyciii ALL=(ALL:ALL) ALL
shyciii ALL=(ALL) NOPASSWD: /usr/bin/rmdir, /usr/bin/umount, /usr/bin/wg-quick up wg0, /usr/bin/wg-quick down wg0
EOF
chmod 440 /etc/sudoers.d/custom

# Open Gnome keyring automatically on login
grep -q pam_gnome_keyring /etc/pam.d/login || printf 'auth       optional     pam_gnome_keyring.so\nsession    optional     pam_gnome_keyring.so auto_start\n' >> /etc/pam.d/login
#update-desktop-database /home/shciii/.local/share/applications

# Set brightness to 70%
brightnessctl set 70%

sysctl --system

rm -rfv /usr/share/applications/btop.desktop /usr/share/applications/org.pulseaudio.pavucontrol.desktop
echo "NoDisplay=true" >> /usr/share/applications/display-im7.q16.desktop
echo "NoDisplay=true" >> /usr/share/applications/qt5ct.desktop
echo "NoDisplay=true" >> /usr/share/applications/qt6ct.desktop

# Add hungary location
sed -i 's/^# *\(hu_HU\.UTF-8 UTF-8\)/\1/' /etc/locale.gen
locale-gen
#update-locale LC_TIME=hu_HU.UTF-8
update-locale

# Fingerprint (ELAN 04f3:0c85)
# apt install -y fprintd libpam-fprintd usbutils /home/Data/Linux/compile/libfprint-2-2_1.94.9-1+elan0c851_amd64.deb
# apt-mark hold libfprint-2-2
# pam-auth-update --disable fprintd

# [ -f /etc/pam.d/swaylock.bak ] || cp /etc/pam.d/swaylock /etc/pam.d/swaylock.bak
# printf 'auth sufficient pam_unix.so nodelay nullok\nauth sufficient pam_fprintd.so max-tries=3 timeout=15\nauth required pam_deny.so\n' > /etc/pam.d/swaylock

# [ -f /etc/pam.d/sudo.bak ] || cp /etc/pam.d/sudo /etc/pam.d/sudo.bak
# grep -q pam_fprintd /etc/pam.d/sudo || sed -i '/^@include common-auth/i auth sufficient pam_fprintd.so max-tries=1 timeout=5' /etc/pam.d/sudo

# systemctl stop fprintd
# echo y | /home/Data/Linux/compile/elanmoc-clear-storage || true
# usbreset 04f3:0c85 || true
# systemctl start fprintd

# fprintd-enroll -f left-thumb shyciii
# left-thumb, left-little-finger, left-index-finger, left-middle-finger, left-ring-finger, and same with right side

# Remove GTK package, because slow down startup GTK programs
apt purge -y xdg-desktop-portal-gtk

# Remove unnecessary programs
apt autoremove --purge -y nano vim-common laptop-detect modemmanager

systemctl disable --now avahi-daemon.service avahi-daemon.socket
ln -sf /dev/null /etc/systemd/user/gcr-ssh-agent.socket
ln -sf /dev/null /etc/systemd/user/gcr-ssh-agent.service

tic -x -o /etc/terminfo /home/shyciii/.local/kitty.app/lib/kitty/terminfo/kitty.terminfo

apt modernize-sources --assume-yes

set +x

visudo -cf /etc/sudoers.d/custom || echo "ERROR: The custom sudoers file syntax is wrong!"
# echo "Jelentkezz be a felhasználóddal, és add ki a következő parancsot:"
# echo 'secret-tool store --label="RDP Password" rdp-server ipcim username felhasznalonev'
#echo "systemctl --user enable pipewire pipewire-pulse wireplumber"
echo "see log: grep -nE '^E:|No such file|command not found|cannot' $PWD/output.log" > /dev/tty
