#!/usr/bin/env bash
# Checks that chezmoi/dot_agents/executable_update-readme builds ~/.agents/README.md
# from .skill-lock.json and the SKILL.md files, and that chezmoi installs README.md.
# Run: tests/skills-readme.sh
set -u
cd "$(dirname "$0")/.." || exit 1
fail=0
ok() { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; fail=1; }
has() { if grep -qF -- "$2" <<<"$readme"; then ok "$1"; else bad "$1 (missing: $2)"; fi; }
hasnt() { if grep -qF -- "$2" <<<"$readme"; then bad "$1 (found: $2)"; else ok "$1"; fi; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/skills/alpha" "$tmp/skills/beta" "$tmp/skills/gamma"
cat > "$tmp/.skill-lock.json" <<'JSON'
{
  "version": 3,
  "skills": {
    "gamma": {"source": "owner/one", "installedAt": "2026-02-03T10:00:00.000Z", "updatedAt": "2026-03-04T10:00:00.000Z"},
    "alpha": {"source": "owner/one", "installedAt": "2026-01-02T10:00:00.000Z", "updatedAt": "2026-01-02T10:00:00.000Z"},
    "beta": {"source": "other/two", "installedAt": "2026-01-05T10:00:00.000Z", "updatedAt": "2026-01-05T10:00:00.000Z"},
    "ghost": {"source": "other/two", "installedAt": "2026-01-06T10:00:00.000Z", "updatedAt": "2026-01-06T10:00:00.000Z"}
  }
}
JSON
printf -- '---\nname: alpha\ndescription: Plain one line text.\n---\nbody\n' > "$tmp/skills/alpha/SKILL.md"
printf -- '---\nname: beta\ndescription: >\n  Folded text\n  over two lines. Has a | pipe.\nlicense: MIT\n---\nbody\n' > "$tmp/skills/beta/SKILL.md"
printf -- '---\nname: gamma\ndescription: "Quoted: with colon, say \\"hi\\""\n---\nbody\n' > "$tmp/skills/gamma/SKILL.md"

script=chezmoi/dot_agents/executable_update-readme
[[ -f $script ]] || { echo "FAIL - $script does not exist"; exit 1; }
AGENTS_DIR="$tmp" python3 "$script" || { echo "FAIL - script exited with an error"; exit 1; }
readme=$(cat "$tmp/README.md" 2>/dev/null) || { echo "FAIL - README.md was not written"; exit 1; }

has "title" "# Agent skills"
has "count" "4 skills"
has "source heading with link" "## [owner/one](https://github.com/owner/one)"
has "second source heading" "## [other/two](https://github.com/other/two)"
has "plain description" "| \`alpha\` | Plain one line text. |"
has "folded description joins lines" "Folded text over two lines. Has a \\| pipe."
has "quoted description loses quotes and escapes" "| \`gamma\` | Quoted: with colon, say \"hi\" |"
has "skill without SKILL.md is flagged" "| \`ghost\` | _not installed_ |"
hasnt "frontmatter keys after description are not included" "MIT"
# Sources are sorted, and skills are sorted inside a source.
order=$(grep -oE '`(alpha|gamma|beta)`' <<<"$readme" | tr -d '`' | tr '\n' ' ')
[[ $order == "beta alpha gamma " ]] && ok "sources and skills are sorted" || bad "sort order (got: $order)"
# Running it twice gives the same file.
cp "$tmp/README.md" "$tmp/first.md"
AGENTS_DIR="$tmp" python3 "$script" && cmp -s "$tmp/README.md" "$tmp/first.md" \
  && ok "output is stable" || bad "output changed on second run"

# chezmoi must install the README: .chezmoiignore skips */README.md.
managed=$(chezmoi --source chezmoi managed --include=files 2>/dev/null)
grep -qxF ".agents/README.md" <<<"$managed" && ok "chezmoi manages .agents/README.md" || bad "chezmoi does not manage .agents/README.md"

exit $fail
