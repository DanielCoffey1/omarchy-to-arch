#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
cd -- "$(dirname -- "$0")"
die() { echo "$*" >&2; exit 1; }
if (( EUID != 0 )); then
  [[ ${1:-} == --check || $# == 0 ]] || die 'Usage: bash migrate.sh [--check]'
  run_inside() {
    sudo unshare -m --propagation private bash ./migrate.sh --inside "$1"
  }
  if [[ ${1:-} == --check ]]; then
    run_inside --check
    exit 0
  fi
  logs="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-to-arch"
  mkdir -p "$logs"
  log=$(mktemp "$logs/migration-$(date +%Y%m%d-%H%M%S).XXXXXXXX")
  echo "Migration log: $log"
  run_inside "" 2>&1 | tee "$log" || {
    status=$?
    echo "Migration did not finish cleanly. Review $log before retrying." >&2
    exit "$status"
  }
  file="$HOME/.config/omarchy/shell.json"
  if [[ -f $file && ! -L $file ]] && grep -q omarchy.system-update "$file"; then
    tmp=$(mktemp "$file.XXXXXXXX")
    cp -p "$file" "$tmp.backup"
    jq 'del(.bar.layout[]? | arrays | .[] | objects | select(.id=="omarchy.system-update"))' "$file" >"$tmp"
    jq -e 'type=="object"' "$tmp" >/dev/null
    mv "$tmp" "$file"
    echo "Shell backup: $tmp.backup"
  fi
  echo 'Ready to reboot. Hold Space at startup for the original Omarchy entry.'
  exit 0
fi
[[ ${1:-} == --inside ]] || die 'Start as your desktop user without sudo.'
source ./prepare.sh
exec 9>/run/omarchy-to-arch.lock
flock -n 9 || die 'Another migration is running.'
[[ $(uname -m) == x86_64 && $(findmnt -no FSROOT /) == /@ && $(findmnt -no FSTYPE /) == btrfs ]] ||
  die 'Expected the original x86_64 Btrfs root @. Already migrated or unsupported layout.'
[[ $(findmnt -no FSTYPE -M /boot) == vfat && $(findmnt -no FSROOT -M /home) == /@home ]] || die 'Expected a FAT ESP on /boot and separate @home.'
[[ $(findmnt -no FSROOT -T /var/lib/pacman) == /@ && ! -e /var/lib/pacman/db.lck ]] || die 'Check the pacman database mount or lock.'
pacman -Q linux-omarchy omarchy-settings yay jq
bootctl is-installed || die 'Requires systemd-boot.'
bootctl status > /dev/null
bootctl status | grep -E 'Secure Boot: disabled' || die 'Requires Secure Boot disabled.'
loader=/boot/loader/loader.conf
grep -Eq '^default omarchy-.*\.efi' "$loader" || die 'Expected Omarchy as default.'
grep -q 'cryptdevice=.*:root' /etc/kernel/cmdline || die 'Requires the Omarchy encrypt hook layout.'
grep -qw 'root=/dev/mapper/root' /etc/kernel/cmdline || die 'Unexpected root mapping.'
[[ $(findmnt -no SOURCE / | cut -d'[' -f1) == /dev/mapper/root ]] || die 'Unexpected root device.'
[[ ! -e /boot/arch-native && ! -e /boot/loader/entries/arch-native.conf ]] || die 'Existing Arch boot files found.'
(( $(df -B1 --output=avail / | tail -1) > 15*1024**3 )) || die 'Free at least 15 GiB on root.'
work=$(mktemp -d /run/to-arch.XXXXXXXX)
top=$work/top
root=$work/root
mkdir "$top" "$root"
mount -o subvolid=5 /dev/mapper/root "$top"
[[ ! -e $top/@arch-native ]] || die 'Existing @arch-native found. No overwrite.'
echo 'Checks passed. The new root will use Arch mirrors and share /home with Omarchy.'
[[ ${2:-} != --check ]] || exit 0
echo 'Back up your data first. Existing passwordless unlock can embed a disk key in the unencrypted boot image.'
echo 'This switches the default boot entry, replaces custom pacman settings in the copy and removes xpadneo there.'
read -rp 'Type ARCH to proceed: ' answer </dev/tty
[[ $answer == ARCH ]] || die 'Cancelled.'
archive=$work/title.tar
if pacman -Q omarchy-hyprland-titlebars; then
  git clone --depth 1 --branch v0.7.4 https://github.com/omacom/omarchy-hyprland-titlebars.git "$work/src"
  [[ $(git -C "$work/src" rev-parse HEAD) == 7e901cb8f3e9b5c04fac26ffc36a93f209307521 ]] || die 'Unexpected plugin revision.'
  git -C "$work/src" archive HEAD >"$archive"
  rm -rf -- "$work/src"
fi
# Reserve the bootable name only after the build succeeds.
staging="@arch-native.staging-$(date +%Y%m%d-%H%M%S)-${work##*.}"
echo "Building in $staging. If preparation fails, this copy stays available for inspection."
[[ ! -e $top/$staging && ! -L $top/$staging ]] || die 'Staging name already exists.'
btrfs subvolume snapshot / "$top/$staging"
mount -o "subvol=$staging" /dev/mapper/root "$root"
prepare
cp "$loader" "$root/root/original-boot/loader.conf"
image=$root/boot/arch-native
(( $(df -B1 --output=avail /boot | tail -1) > $(du -sb "$image" | cut -f1) + 128*1024**2 )) || die 'Insufficient ESP space.'
publish_root
mkdir /boot/arch-native
for f in vmlinuz-linux initramfs-linux.img; do
  cp "$image/$f" "/boot/arch-native/$f"
  cmp "$image/$f" "/boot/arch-native/$f"
  rm "$image/$f"
done
rmdir "$image"
mkdir -p /boot/loader/entries
entry=/boot/loader/entries/arch-native.conf
{
  echo 'title Arch Linux (current desktop)'
  echo 'linux /arch-native/vmlinuz-linux'
  echo 'initrd /arch-native/initramfs-linux.img'
  echo "options $(cat "$root/etc/kernel/cmdline") quiet splash loglevel=0 systemd.show_status=false rd.udev.log_level=0 vt.global_cursor_default=0 initramfs_async=0"
} >"$entry"
sync
bootctl list | grep -F 'id: arch-native.conf'
sed -i 's/^default .*/default arch-native.conf/' "$loader"
sync
if ! bootctl status | grep -A5 'Default Boot Loader Entry' | grep -F 'id: arch-native.conf'; then
  cp "$root/root/original-boot/loader.conf" "$loader"
  die 'Could not verify the new default. Loader configuration restored.'
fi
