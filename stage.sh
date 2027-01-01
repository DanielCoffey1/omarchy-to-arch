#!/usr/bin/env bash
# Run only inside the new root, with its own empty /boot.
set -euo pipefail
export LC_ALL=C
[[ $(findmnt -nro FSROOT -T / 2>/dev/null || :) != /@ ]] || exit 1
[[ -f /run/arch-stage && ! -e /boot/loader && ! -e /var/lib/pacman/db.lck ]]
installed() { pacman -Qq "$1" &>/dev/null; }
installed linux-omarchy
backup=/root/original-boot
mkdir -m700 "$backup"
cp -a /etc/{fstab,kernel/cmdline,pacman.conf,pacman.d/mirrorlist} "$backup/"
cd /etc/pacman.d/hooks
for f in *mkinitcpio*.hook; do
  [[ ! -e $f && ! -L $f ]] || mv "$f" "$backup/"
done
for h in 00-omarchy-update-guard 90-omarchy-boot-splash 91-omarchy-initcpio-rebuild; do
  ln -sfn /dev/null "$h.hook"
done
cd /
cat >/etc/pacman.conf <<'CONF'
[options]
Architecture = auto
HoldPkg = pacman glibc
CheckSpace
Color
ParallelDownloads = 5
DownloadUser = alpm
SigLevel = Required DatabaseOptional
LocalFileSigLevel = Optional
CONF
if pacman -Qi hype 2>/dev/null | grep -qi 'github.com/omacom/hype'; then
  echo 'IgnorePkg = hype' >>/etc/pacman.conf
fi
for repo in core extra multilib; do
  printf '\n[%s]\nInclude = /etc/pacman.d/mirrorlist\n' "$repo" >>/etc/pacman.conf
done
echo 'Server = https://geo.mirror.pkgbuild.com/$repo/os/$arch' >/etc/pacman.d/mirrorlist
sed -Ei '/^[^#]+[[:space:]]+\/[[:space:]]+btrfs/s@subvol=/?\x40([,[:space:]])@subvol=/\x40arch-native\1@; /omarchy-boot/d; /Omarchy boot/d' /etc/fstab
grep -q 'subvol=/@arch-native' /etc/fstab
sed -Ei 's#rootflags=subvol=/?@([[:space:]]|$)#rootflags=subvol=@arch-native\1#' /etc/kernel/cmdline
grep -q 'rootflags=subvol=@arch-native' /etc/kernel/cmdline
for service in confirm sync; do
  ln -sfn /dev/null "/etc/systemd/system/omarchy-boot-$service.service"
done
if ! btrfs subvolume show /.snapshots &>/dev/null; then
  if [[ -d /.snapshots ]]; then rmdir /.snapshots; fi
  btrfs subvolume create /.snapshots
  chmod 750 /.snapshots
fi
remove=(linux-omarchy)
for pkg in linux-omarchy-headers linux-omarchy-xpadneo xpadneo linux-omarchy-nvidia-open; do
  if installed "$pkg"; then remove+=("$pkg"); fi
done
targets=(linux linux-headers hyprland quickshell)
if installed linux-omarchy-nvidia-open; then targets+=(nvidia-open); fi
if installed dotnet-runtime; then targets+=(dotnet-runtime-10.0); fi
for pkg in aquamarine expat greetd greetd-agreety kmscon kmscon-terminfo lib32-expat lib32-nvidia-utils nvidia-utils openai-codex steam steam-devices wlroots0.20 yt-dlp; do
  if installed "$pkg"; then targets+=("$pkg"); fi
done
if installed omarchy-hyprland-titlebars; then
  targets+=(base-devel cmake git)
  pacman -R --noconfirm omarchy-hyprland-titlebars
fi
pacman -R --noconfirm "${remove[@]}"
mkdir /boot/arch-native
cat >/etc/mkinitcpio.d/linux.preset <<'PRE'
ALL_kver="/boot/arch-native/vmlinuz-linux"
PRESETS=('default')
default_image="/boot/arch-native/initramfs-linux.img"
PRE
echo 'HOOKS=(base udev keyboard autodetect omarchy-splash microcode modconf omarchy-kms keymap consolefont block encrypt filesystems fsck)' >/etc/mkinitcpio.conf.d/zz-arch.conf
# Retry only the download phase. Never replay a partially applied upgrade.
if ! pacman -Syyuw --noconfirm "${targets[@]}"; then
  echo "Package download failed. Retrying once in five seconds..." >&2
  sleep 5
  pacman -Syyuw --noconfirm "${targets[@]}"
fi
pacman -Su --noconfirm "${targets[@]}"
if [[ -d /run/title-src ]]; then
  cd /run/title-src
  chown -R nobody:nobody .
  runuser -u nobody -- env HOME="$PWD" makepkg
  pacman -U --noconfirm ./*.pkg.tar.*
  ldd /usr/lib/omarchy-hyprland-titlebars/titlebars.so > /run/libs
  if grep 'not found' /run/libs; then exit 1; fi
  cd /
fi
pacman -Dk
yay -V
mkinitcpio -p linux
test -s /boot/arch-native/vmlinuz-linux
lsinitcpio /boot/arch-native/initramfs-linux.img >/run/image-list
grep -q 'hooks/encrypt' /run/image-list
if [[ -f /crypto_keyfile.bin ]]; then grep -q crypto_keyfile.bin /run/image-list; fi
