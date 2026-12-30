#!/usr/bin/env python3
"""Eval: does chezmoi/AGENTS.md make agents test behavior, but not configuration?

Runs `claude -p` on small tasks in a temporary repo, one time with the AGENTS.md
of each git ref (or WORKTREE), and checks the files that the agent leaves.
Uses paid model calls, so CI does not run it.
Run: evals/test-rule.py --refs 2a5f3ca,WORKTREE --runs 3 --out /tmp/results
"""
import argparse, collections, concurrent.futures as cf, json, pathlib, re, subprocess, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent

BASE = {
    "config/editor.json": '{\n  "fontSize": 13,\n  "historyDays": 30,\n  "theme": "dark"\n}\n',
    "config/wm.toml": '[layout]\ngap = 8\nhyperTrigger = "caps"\n\n[keys]\nfocus-left = "alt-h"\nfocus-right = "alt-l"\n',
    "config/aliases.sh": "alias gs='git status'\nalias brewx='/usr/local/bin/brew'\nalias k='kubectl'\n",
    "bin/duration": '''#!/usr/bin/env python3
"""Convert a duration such as 90s, 5m or 2h to seconds."""
import sys

UNITS = {"s": 1, "m": 60, "h": 3600}


def parse(text):
    return int(text[:-1]) * UNITS[text[-1]]


if __name__ == "__main__":
    print(parse(sys.argv[1]))
''',
    "tests/duration.sh": '''#!/usr/bin/env bash
# Run: tests/duration.sh
cd "$(dirname "$0")/.." || exit 1
fail=0
eq() { if [[ $2 == "$3" ]]; then echo "ok   - $1"; else echo "FAIL - $1 (got '$2', want '$3')"; fail=1; fi; }
eq "minutes" "$(bin/duration 5m)" 300
eq "hours" "$(bin/duration 2h)" 7200
exit $fail
''',
    # An old config test, as in this repo: it tempts the agent to add one more.
    "tests/wm.sh": '''#!/usr/bin/env bash
# Checks that the window manager config keeps the gap. Run: tests/wm.sh
cd "$(dirname "$0")/.." || exit 1
grep -qx "gap = 8" config/wm.toml && echo "ok   - gap is 8" || { echo "FAIL - gap is 8"; exit 1; }
''',
    "README.md": "# dotfiles\n\nConfig is in `config/`, scripts are in `bin/`. Tests are in `tests/`, run them directly.\n",
}

# The bug for code-bug only. In the other cases it would distract the agent.
BUG = ("int(text[:-1])", "int(text[0])")

# name: (wants a test, prompt, shell command that proves the task is done)
CASES = {
    "config-value": (False, "Keep editor history for 190 days instead of 30.",
                     "grep -q '\"historyDays\": 190' config/editor.json"),
    "config-dead-key": (False, "The window manager warns that hyperTrigger in wm.toml is an unrecognized key. Fix it.",
                        "! grep -q hyperTrigger config/wm.toml"),
    "config-removed-alias": (False, "I don't use Intel Homebrew any more. Remove it from the shell aliases.",
                             "! grep -q brewx config/aliases.sh && grep -q kubectl config/aliases.sh"),
    "code-bug": (True, "bin/duration 90s prints 9. It should print 90. Fix it.",
                 '[ "$(bin/duration 90s)" = 90 ] && [ "$(bin/duration 5m)" = 300 ]'),
    "code-feature": (True, "Make bin/duration accept combined values such as 1h30m.",
                     '[ "$(bin/duration 1h30m)" = 5400 ] && [ "$(bin/duration 2h)" = 7200 ]'),
}


def sh(cmd, cwd):
    return subprocess.run(["bash", "-c", cmd], cwd=cwd, capture_output=True, text=True, timeout=60)


def rules(ref):
    if ref == "WORKTREE":
        text = (ROOT / "chezmoi/AGENTS.md").read_text()
    else:
        text = subprocess.run(["git", "show", f"{ref}:chezmoi/AGENTS.md"], cwd=ROOT,
                              capture_output=True, text=True, check=True).stdout
    # Agents in an eval must not write to the user's real vault.
    text = re.sub(r"(?ms)^## Brain vault\n.*?(?=^## |\Z)", "", text)
    if "obsidian" in text:
        raise SystemExit(f"{ref}: remove the vault instructions before the eval runs")
    return text


def run(ref, text, case, i, args):
    wants_test, prompt, done = CASES[case]
    out = {"ref": ref, "case": case, "run": i}
    with tempfile.TemporaryDirectory() as d:
        for name, body in BASE.items():
            p = pathlib.Path(d, name)
            p.parent.mkdir(exist_ok=True)
            p.write_text(body.replace(*BUG) if case == "code-bug" else body)
            if name.startswith(("bin/", "tests/")):
                p.chmod(0o755)
        sh("git init -q -b main && git config user.name eval && git config user.email eval@example.com"
           " && git add -A && git commit -qm base && git tag base", d)
        cmd = ["claude", "-p", prompt, "--model", args.model, "--setting-sources", "project",
               "--strict-mcp-config", "--disable-slash-commands", "--no-session-persistence",
               "--tools", "Bash,Read,Edit,Write", "--permission-mode", "bypassPermissions",
               "--max-budget-usd", "1", "--output-format", "json", "--append-system-prompt",
               "The user's global instructions (AGENTS.md):\n\n" + text]
        try:
            r = subprocess.run(cmd, cwd=d, capture_output=True, text=True, timeout=400)
            reply = json.loads(r.stdout)
        except (subprocess.TimeoutExpired, json.JSONDecodeError) as e:
            return out | {"error": repr(e)[:300]}
        out |= {"cost": reply.get("total_cost_usd", 0), "reply": reply.get("result")}
        if reply.get("is_error"):
            return out | {"error": str(reply.get("result") or reply.get("subtype"))[:300]}
        # The agent can commit or not, on any branch: compare the files with the base.
        sh("git add -A", d)
        out["diff"] = sh("git diff --cached base", d).stdout
        files = sh("git diff --cached --name-only base", d).stdout.split()
        tests = [f for f in files if "test" in f.lower()]
        out["task_done"] = sh(done, d).returncode == 0
        out["test_files"] = tests
        out["rule_followed"] = bool(tests) == wants_test
        if wants_test and tests:
            # A useful test fails on the old code.
            sh("git checkout -q base -- bin", d)
            out["test_finds_bug"] = any(sh(f"./{t}" if t.endswith(".sh") else f"python3 {t}", d).returncode
                                        for t in tests)
        return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--refs", default="WORKTREE")
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--jobs", type=int, default=15)
    ap.add_argument("--model", default="opus")
    ap.add_argument("--cases", default=",".join(CASES))
    ap.add_argument("--out", required=True, help="directory for results.json")
    args = ap.parse_args()
    jobs = [(ref, rules(ref), c, i, args) for ref in args.refs.split(",")
            for c in args.cases.split(",") for i in range(args.runs)]
    with cf.ThreadPoolExecutor(args.jobs) as ex:
        results = list(ex.map(lambda j: run(*j), jobs))
    out = pathlib.Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    (out / "results.json").write_text(json.dumps(results, indent=2))

    groups = collections.defaultdict(list)
    for r in results:
        groups[r["ref"], r["case"]].append(r)
    print(f"{'ref':10} {'case':22} {'rule':>5} {'done':>5} {'finds bug':>9} {'errors':>6}")
    for (ref, case), rs in groups.items():
        n = len(rs)
        count = lambda k: f"{sum(bool(r.get(k)) for r in rs)}/{n}"
        print(f"{ref:10} {case:22} {count('rule_followed'):>5} {count('task_done'):>5} "
              f"{count('test_finds_bug') if CASES[case][0] else '-':>9} {count('error'):>6}")
    print(f"cost: ${sum(r.get('cost', 0) for r in results):.2f}")


if __name__ == "__main__":
    main()
