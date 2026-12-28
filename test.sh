#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
for f in *.sh PKGBUILD; do bash -n "$f"; done
filter=$(awk -F"'" '/^    jq .del/{print $2}' migrate.sh)
fixture='{"bar":{"layout":{"centerEnd":[{"id":"clock"},{"id":"omarchy.system-update"}]}},"dock":{"pinned":["folio","terminal"]}}'
jq "$filter" <<<"$fixture" | jq -e '.dock.pinned == ["folio","terminal"] and .bar.layout.centerEnd == [{"id":"clock"}]'
grep -q 'subvol=/@arch-native' stage.sh
