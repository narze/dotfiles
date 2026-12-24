#!/usr/bin/env bash
# Checks that the dotfiles make coding agents keep history for 6 months or more.
# Run: tests/agent-history.sh
set -u
cd "$(dirname "$0")/.." || exit 1

# 6 months are 184 days at most. Without the key, Claude Code deletes
# transcripts after 30 days.
settings=chezmoi/dot_claude/settings.json
days=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1])).get("cleanupPeriodDays", 30))' "$settings")
if [[ $days =~ ^[0-9]+$ ]] && ((days >= 184)); then
  echo "ok   - claude: keeps history for 6 months or more ($days days)"
else
  echo "FAIL - claude: keeps history for 6 months or more (got '$days', want 184 or more)"
  exit 1
fi
