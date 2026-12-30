# narze's agent instructions

## Machine notes (Omarchy / ThinkPad)

- English layout is Colemak-DHM via the xkb variant `us(colemak_dh_ortho)` - NEVER plain `us(colemak_dh)`. The ortho variant keeps Z/X/C on their physical keys and maps V->d, B->v, which is what `~/.config/kanata/kanata.kbd` assumes (M on home row, H on M position, B on T).
- Thai layout is `th(mnc)` (Manoonchai). Switch between layouts with Left Alt + Right Alt (`grp:alts_toggle`).
- Verify changes with `xkbcli compile-keymap --layout us --variant <variant>`, then `hyprctl reload` and `hyprctl configerrors`.

## Rules & Guidelines

- Never use em dash "—" - use plain dash "-" instead
- Always answer in English, even if prompted in Thai - write in ASD-STE100 Simplified Technical English
- Commit often & prefer small commits
- Write the test first for behavior that can break: logic, parsing, scripts with branches, and fixes for bugs in code. Extend an existing test before you add a new test file, and keep only the cases that find different failures
- Do not add tests for configuration files, static values, docs, or removed code, or tests that only search source files for text. Check these changes one time with the real tool (its validate command, a dry run, or a reload) and report the result
- Weigh quality, simplicity, robustness, scalability, and long-term maintainability over development cost
- Prefer battle-tested libraries & frameworks over custom or bare-metal solutions
- Make minimal changes - do not touch or refactor unrelated code
- Prefer `mise` as the version manager for programming languages
- In a project, run language runtimes and their tools through `mise exec --` (for example `mise exec -- ruby -v`, `mise exec -- bundle exec rspec`, `mise exec -- bin/setup`). The agent shell is not interactive, so the `mise activate` hook does not run when you change directory. The PATH then keeps the global versions, and the project's `mise.toml` or `.tool-versions` has no effect
- Before the first Ruby, Node or Python command in a project, compare `mise current` with `<tool> --version`. If they are different, use `mise exec --` for all commands in that project
- Prefer `pnpm` over `npm` for installing packages and running scripts
- Prefer the Cloudflare `cf` CLI over Wrangler (https://developers.cloudflare.com/cf) - for existing Wrangler projects, run `cf migrate` before using `cf dev`, `cf build`, or `cf deploy`
- When fixing bugs, first reproduce the bug in an E2E setting as close as possible to how a user would encounter it, so you're fixing the real problem, not a symptom
- Fix any clearly broken thing you notice along the way - UI glitches, lint errors, failing or flaky tests - even if unrelated to your current task; during E2E testing be especially picky about pixel-perfect UI
- Always open a pull request once your changes are pushed, so CI can run on GitHub - skip only if explicitly told not to

## Brain vault

The user's personal knowledge vault is in `~/Documents/brain`. Skip this section on a machine without that directory. The `obsidian` CLI needs Obsidian to be running.

- Before a task, look for related research, decisions or solved problems when they can help: `obsidian search query="topic" vault="brain"`
- Read a note: `obsidian read file="note-name" vault="brain"`. Read the context of a project: `obsidian read path="Projects/project-name/_overview.md" vault="brain"`. Read today's note: `obsidian daily:read vault="brain"`
- When you learn something notable (a decision and its reason, a solved problem, a new tool or pattern), capture it in 1-3 lines: `obsidian daily:append vault="brain" content="- [project-name] what was learned"`. Do not use `append file="daily"`, because it writes to the wrong file
- Capture a new idea in the inbox: `obsidian append vault="brain" path="inbox.md" content="- idea keyword"`
