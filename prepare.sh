# Sourced in a private mount namespace. No ESP or home mount inside the copy.
prepare() {
  mount -t proc proc "$root/proc"
  mount --rbind /dev "$root/dev"
  mount --bind /sys "$root/sys"
  mount -o remount,ro,bind "$root/sys"
  mount -t tmpfs tmpfs "$root/run"
  mkdir -p "$root/run/systemd/resolve"
  cp -L /etc/resolv.conf "$root/run/systemd/resolve/stub-resolv.conf"
  mount --bind /var/cache/pacman/pkg "$root/var/cache/pacman/pkg"
  touch "$root/run/arch-stage"
  if chroot "$root" pacman -Q omarchy-hyprland-titlebars; then
    mkdir "$root/run/title-src"
    tar xf "$archive" -C "$root/run/title-src" --no-same-owner
    cp PKGBUILD "$root/run/title-src/"
  fi
  chroot "$root" /bin/bash -s <stage.sh
}

publish_root() {
  # Both paths are on the top-level Btrfs mount. The private mount follows
  # the subvolume through the rename. Never replace an existing installation.
  mv -T --no-clobber "$top/$staging" "$top/@arch-native"
  [[ ! -e $top/$staging ]] || die 'Existing @arch-native found. No overwrite.'
}
