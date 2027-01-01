# Omarchy to Arch

Keep this machine's Omarchy desktop, applications and shortcuts. Build an Arch Linux root in a new Btrfs snapshot, then make it the systemd-boot default. The original Omarchy root and boot image stay available.

## Run

Back up personal data and have your LUKS recovery passphrase available. Git and Bash are required. No GitHub login is needed. From a writable directory, run as your normal desktop user.

```bash
git clone https://github.com/DanielCoffey1/omarchy-to-arch.git && cd omarchy-to-arch && bash migrate.sh
```

Review the checks and type `ARCH` to proceed. To inspect compatibility only, run `bash migrate.sh --check` in the clone. Reboot manually after success.

## Supported layout

Designed for the Omarchy 4.6.3 x86-64 systemd-boot layout with Secure Boot disabled, encrypted Btrfs on /dev/mapper/root, root @, shared @home, a FAT ESP mounted at /boot, linux-omarchy, yay and the Omarchy splash and encryption hooks. Requires at least 15 GiB free on root plus room for another kernel and initramfs on the ESP. Custom storage, boot hooks and other kernels need individual review.

**Passwordless unlock** uses the existing machine's settings. If /crypto_keyfile.bin is configured, the initramfs on the unencrypted ESP can contain the disk key. Someone with physical access could use it to unlock the disk. Do not proceed if that is unacceptable.

## What changes

- Switches the copy to core, extra and multilib using Arch's geographic mirror. Replaces custom pacman settings and saves originals under /root/original-boot.
- Installs Arch Linux, headers, Hyprland and Quickshell. Replaces linux-omarchy-nvidia-open with nvidia-open when present. Removes xpadneo in the copy and relies on kernel controller support.
- Rebuilds the installed Omarchy titlebar plugin from pinned upstream v0.7.4. Future Hyprland updates may require a new build. Ignores the unrelated AUR hype package when the Omacom editor is installed.
- Retains local Omarchy desktop packages without Omarchy repository updates. Removes the update indicator from the invoking user's shared shell.json after making a sibling backup. Both installations see that edit.
- Uses the target machine's kernel command line. No personal files, keys, device IDs or desktop configuration are downloaded from the first computer.

## Verify and recover

After booting, check `findmnt -no FSROOT /` for /@arch-native, `pacman-conf --repo-list`, `hyprctl configerrors`, `hyprctl plugin list` and `yay -Syu`. Review AUR proposals for unrelated packages with matching names.

Hold Space at power-on and choose Omarchy to return to the original root. Shared home files and application data are not rolled back. To restore the old default from the migrated root, inspect /root/original-boot/loader.conf and copy it back to /boot/loader/loader.conf.

The installer refuses to overwrite existing migration files. Each migration saves terminal output under `$XDG_STATE_HOME/omarchy-to-arch` (default `~/.local/state/omarchy-to-arch`). Package downloads are retried once. The installation transaction runs once.

Preparation uses a unique `@arch-native.staging-*` snapshot. If preparation fails, review the log, check free space and rerun `bash migrate.sh`. Retained copies consume space and may contain nested snapshots. After preparation the script renames the snapshot to `@arch-native`. A later failure may leave that name or files in /boot/arch-native. Inspect those before retrying. Never delete a mounted root. Run `bash test.sh` for syntax and menu checks.
