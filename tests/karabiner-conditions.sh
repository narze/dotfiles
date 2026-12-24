#!/usr/bin/env bash
# Goku keeps only the last of several bare conditions in :rules, so
# [:colemakstd :!remote-omarchy [...]] runs on every layout. Rules that need
# :!remote-omarchy and one more condition must use [:condi ...].
# Run: tests/karabiner-conditions.sh [karabiner.edn]
set -u
file=${1:-$(dirname "$0")/../chezmoi/private_dot_config/karabiner.edn}
[ -r "$file" ] || { echo "FAIL - cannot read $file"; exit 1; }

if grep -nE '^[^;]*:rules \[(:[^] []+ +)+:!remote-omarchy +\[' "$file"; then
  echo "FAIL - the rules above lose their other conditions, use [:condi ...]"
  exit 1
fi
echo "ok   - no rule loses its conditions to :!remote-omarchy"
