#!/usr/bin/env bash
# Checks that the OmniWM settings source has no keys that OmniWM ignores.
# OmniWM 0.8.0 warns "Unrecognized settings keys" for each key listed below.
# Run: tests/omniwm-settings.sh
set -u
cd "$(dirname "$0")/.." || exit 1
fail=0
src=chezmoi/private_dot_config/omniwm/settings.toml

# Keys OmniWM does not recognize, as dotted TOML paths.
unknown_keys='dwindle.singleWindowAspectRatio
general.hyperKeyHoldThresholdMilliseconds
general.hyperTrigger
general.spacesTrackingEnabled
niri.columnWidthPresets
niri.defaultColumnWidth
niri.maxVisibleColumns
niri.singleWindowAspectRatio
workspaceBar.labelFontSize
workspaceBar.notchAware'

while read -r path; do
  if python3 - "$src" "$path" <<'PY'
import sys, tomllib
with open(sys.argv[1], "rb") as f:
    node = tomllib.load(f)
for part in sys.argv[2].split("."):
    if not isinstance(node, dict) or part not in node:
        sys.exit(1)
    node = node[part]
PY
  then
    echo "FAIL - $src still sets $path"
    fail=1
  else
    echo "ok   - $src does not set $path"
  fi
done <<<"$unknown_keys"

exit $fail
