# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Overview

Personal dotfiles managed with [chezmoi](https://chezmoi.io). Supports macOS, Debian Linux, Ubuntu, Arch/Omarchy, GitHub Codespaces, and Windows.

**Chezmoi source root:** the `chezmoi/` subdirectory (set in `.chezmoiroot`). All managed dotfiles live there — not the repo root.

## Common Commands

```bash
# Apply dotfiles to the current machine
chezmoi apply

# Preview what would change
chezmoi diff

# Re-run initialization (e.g. to change Debian profile)
chezmoi init

# Initialize with prompts for name/hostname/email/profile
ASK=1 chezmoi init

# Re-run once scripts (e.g. after testing a new install script)
# Delete the script hash from chezmoi's state to force re-run:
chezmoi state delete-bucket --bucket=scriptState

# Edit a managed file and apply in one step
chezmoi edit ~/.config/starship.toml --apply

# Add a new file to be managed
chezmoi add ~/.config/somefile
```

Make targets (thin wrappers):
```bash
make apply      # chezmoi apply
make bootstrap  # chezmoi init
make dotfiles   # chezmoi apply -i files (files only, no scripts)
make macos      # run macOS preference scripts
```

## Architecture

### Template System

Files ending in `.tmpl` are Go templates processed by chezmoi. Template data comes from `.chezmoi.yaml.tmpl`, which defines:
- `{{ .chezmoi.os }}` — `darwin`, `linux`, `windows`
- `{{ .chezmoi.osRelease.id }}` — `debian`, `ubuntu`, `omarchy`, `arch` (Linux only)
- `{{ .debian_profile }}` — active Debian profile
- `{{ .is_arch }}` — Arch-based distro (Arch or Omarchy)
- `{{ .is_omarchy }}` — Omarchy specifically
- `{{ .hostname }}`, `{{ .name }}`, `{{ .email }}`, `{{ .github_user }}`
- `{{ .flags.delta_is_not_installed }}`, `{{ .flags.gh_is_installed }}`, `{{ .flags.is_codespace }}`

### OS-Conditional File Ignoring

`.chezmoiignore` uses templates to exclude OS-specific files. macOS-only configs (karabiner, sketchybar, yabai, aerospace, omniwm, raycast, hammerspoon) are ignored on Linux. Linux-only configs are ignored on macOS. On Omarchy, desktop/terminal/editor config that Omarchy owns (hypr, omarchy, waybar, swayosd, walker, alacritty, foot, ghostty, btop, nvim) is ignored so Omarchy theming keeps working. The exceptions are the user override files `hypr/bindings.lua` and `hypr/input.lua`, which are managed, and `hypr/hypridle.conf`, which is managed on desktops only.

### Debian Profile System

On Debian, users choose a profile at `chezmoi init` time:
- **`minimal`** — zsh, git, curl, mise
- **`homelab`** — extends minimal with homelab tools
- **`ai-agent`** — extends minimal with Claude Code CLI and OpenCode CLI

Profiles live in `chezmoi/.chezmoiscripts/debian/<profile>/`. The active profile's scripts run; others are ignored via `.chezmoiignore`. Adding a new profile = create a new directory there.

### Script Execution Order

Scripts in `chezmoi/.chezmoiscripts/` follow chezmoi's naming convention:
- `run_once_before_*` — run once, before file application
- `run_once_after_*` — run once, after file application
- `run_before_*` / `run_after_*` — run every `chezmoi apply`
- `run_onchange_*` — run when the rendered script changes

The master dispatcher `run_after_00-run-scripts-by-os.sh.tmpl` routes to `scripts/darwin/`, `scripts/linux-ubuntu/`, `scripts/linux-debian/<profile>/`, or `scripts/linux-omarchy/` based on OS.

Arch/Omarchy run-once install scripts live in `chezmoi/.chezmoiscripts/omarchy/` and are excluded via `.chezmoiignore` on other systems.

### Encryption

Sensitive files (`.asc` suffix) use GPG symmetric encryption. The passphrase is set via `SETPASS=1 chezmoi init`. When installing fresh without a GPG key, pass `-x encrypted` to skip encrypted files.

### External Dependencies

`chezmoi/.chezmoiexternal.toml` manages downloaded artifacts (tmux config, zellij WASM plugins, Hammerspoon spoons). These are fetched automatically on `chezmoi apply`.

## Tests

Tests are scripts in `tests/`. Run one directly, for example `tests/abbr.zsh`. CI runs only the tests listed in `.github/workflows/test.yml`.

Add a test only for a script or for shell logic, such as a `modify_` script. For a change to a config value, use `chezmoi diff` and the tool's own validate command instead.

Before you commit a change to the test rules in `chezmoi/AGENTS.md`, run `evals/test-rule.py --refs master,WORKTREE --out <dir>`. It compares agent behavior with the old and new rules, and uses paid model calls (about $3).

## Key Files

| File | Purpose |
|------|---------|
| `chezmoi/AGENTS.md` | Global agent instructions, installed as `~/AGENTS.md`. Claude Code, Codex and OpenCode link to it |
| `chezmoi/.chezmoi.yaml.tmpl` | Template variables and Debian profile prompt |
| `chezmoi/.chezmoiignore` | Conditional per-OS file exclusions |
| `chezmoi/.chezmoiexternal.toml` | External downloads (plugins, configs) |
| `chezmoi/private_dot_config/starship.toml` | Starship prompt (uses `[os]` module for auto OS icon) |
| `chezmoi/dot_gitconfig.tmpl` | Git config (delta pager, gh credential helper, opencode as git worktree AI) |
| `chezmoi/dot_zshenv.tmpl` | Agent shells (Claude Code, Codex, Cursor, OpenCode): mise shims and bash-like options. All shells: telemetry opt-outs |
| `chezmoi/private_dot_config/mise/conf.d/bootstrap-darwin.toml` | macOS Homebrew, cask, and Mac App Store packages, installed by `mise bootstrap packages apply` (run by `run_onchange_after_darwin_31-mise-bootstrap-packages`) |

## Shell Setup

Zsh loads plugins via one of three plugin managers (zim, zinit, or zpm) — controlled by which is active in `~/.config/zsh/plugin-managers/`. Config pieces load from `~/.config/zsh/config/` in order: `00_aliases`, `10_options`, `20_functions`.

On Omarchy only, `00_omarchy.zsh` loads first (before `00_aliases`) as a zsh port of Omarchy's bash `envs`/`aliases`/`fns`/`completions`. Personal aliases and functions therefore override any same-named Omarchy ones.
