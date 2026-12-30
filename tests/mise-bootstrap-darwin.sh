#!/usr/bin/env bash
# Checks that mise can read the macOS package list,
# chezmoi/private_dot_config/mise/conf.d/bootstrap-darwin.toml.
# Run: tests/mise-bootstrap-darwin.sh
set -u
cd "$(dirname "$0")/.." || exit 1

command -v mise >/dev/null || { echo "FAIL - mise is not installed"; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp chezmoi/private_dot_config/mise/conf.d/bootstrap-darwin.toml "$tmp/mise.toml" || exit 1
if status=$(cd "$tmp" && MISE_TRUSTED_CONFIG_PATHS="$tmp" mise bootstrap packages status 2>&1); then
  echo "ok   - mise reads the package list"
else
  echo "FAIL - mise reads the package list"
  # Show why mise failed.
  sed 's/^/# /' <<<"$status"
  exit 1
fi
