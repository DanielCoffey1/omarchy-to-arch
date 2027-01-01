#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
for f in *.sh PKGBUILD; do bash -n "$f"; done
filter=$(awk -F"'" '/^    jq .del/{print $2}' migrate.sh)
fixture='{"bar":{"layout":{"centerEnd":[{"id":"clock"},{"id":"omarchy.system-update"}]}},"dock":{"pinned":["folio","terminal"]}}'
jq "$filter" <<<"$fixture" | jq -e '.dock.pinned == ["folio","terminal"] and .bar.layout.centerEnd == [{"id":"clock"}]'
grep -q 'subvol=/@arch-native' stage.sh

# A failed build must not reserve the final name or be overwritten on retry.
source ./prepare.sh
top=$(mktemp -d)
trap 'rm -rf -- "$top"' EXIT
die() { echo "$*" >&2; exit 1; }
mkdir "$top/failed" "$top/retry"
touch "$top/failed/partial" "$top/retry/ready"
staging=retry
publish_root
[[ -f $top/@arch-native/ready && -f $top/failed/partial ]]
staging=failed
if (publish_root) 2>/dev/null; then exit 1; fi
[[ -f $top/@arch-native/ready && -f $top/failed/partial ]]

# Simulate a transient download error, then a failed install.
# Only the download may run twice.
sed -n '/^if ! pacman -Syyuw/,/^pacman -Su /p' stage.sh >"$top/upgrade"
targets=(linux)
sleep() { :; }
pacman() {
  echo "$1" >>"$top/calls"
  [[ $1 == -Syyuw && $(wc -l <"$top/calls") == 2 ]]
}
if (source "$top/upgrade") 2>/dev/null; then exit 1; fi
[[ $(cat "$top/calls") == $'-Syyuw\n-Syyuw\n-Su' ]]
