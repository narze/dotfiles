#!/usr/bin/env bash
# Checks the "kanata for Moonlight on the Mac only" setup on Omarchy:
#   - kanata.kbd leaves Sunshine's virtual keyboard alone (tablet = raw keys)
#   - kanata-remote.kbd is a second kanata that grabs only that keyboard
#   - the Sunshine "Desktop" apps start kanata-remote, "Desktop (raw keys)" stops it
#   - Karabiner stops remapping keys for Moonlight, so kanata is the only remapper
# kanata --check runs only where kanata is installed (it is AUR-only).
# Run: tests/kanata-remote.sh
set -u
cd "$(dirname "$0")/.." || exit 1
fail=0
ok() { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; fail=1; }
check() { # description, command...
  local d=$1
  shift
  if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi
}

kdir=chezmoi/private_dot_config/kanata
main=$kdir/kanata.kbd
remote=$kdir/kanata-remote.kbd
wrapper=chezmoi/dot_local/bin/executable_sunshine-kanata-remote
modify=chezmoi/private_dot_config/sunshine/modify_apps.json
setup=chezmoi/.chezmoiscripts/omarchy/run_once_after_09_setup_kanata_remote_service.sh
karabiner=chezmoi/private_dot_config/karabiner.edn

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# --- kanata configs ---------------------------------------------------------
if command -v kanata >/dev/null; then
  check "kanata.kbd is valid" kanata --cfg "$main" --check
  check "kanata-remote.kbd is valid" kanata --cfg "$remote" --check
else
  echo "skip - kanata is not installed, so the configs are not validated"
fi

defcfg() { awk '/^\(defcfg/{p=1} p{print} /^\)/{if(p)exit}' "$1"; }
main_cfg=$(defcfg "$main")
remote_cfg=$(defcfg "$remote")

check "main kanata skips the Sunshine keyboard" grep -q '"libvirtualhid Keyboard"' <<<"$main_cfg"
check "main kanata skips the kanata-remote output device" grep -q '"kanata-remote"' <<<"$main_cfg"
check "kanata-remote grabs only the Sunshine keyboard" grep -q 'linux-dev-names-include ("libvirtualhid Keyboard")' <<<"$remote_cfg"
check "kanata-remote has its own output device name" grep -q 'linux-output-device-name "kanata-remote"' <<<"$remote_cfg"
check "kanata-remote starts when the keyboard is not there yet" grep -q 'linux-continue-if-no-devs-found yes' <<<"$remote_cfg"
check "both kanatas share one key layout file" bash -c "grep -q '(include kanata-common.kbd)' '$main' && grep -q '(include kanata-common.kbd)' '$remote'"
check "key layout file has the layers" grep -q '^(defsrc' "$kdir/kanata-common.kbd"

# --- wrapper that Sunshine calls --------------------------------------------
mkdir -p "$tmp/bin"
cat >"$tmp/bin/systemctl" <<'EOF'
#!/bin/sh
echo "$*" >> "$MOCK_LOG"
exit "${MOCK_EXIT:-0}"
EOF
chmod +x "$tmp/bin/systemctl"
run_wrapper() { MOCK_LOG="$tmp/log" PATH="$tmp/bin:$PATH" bash "$wrapper" "$@"; }

: >"$tmp/log"
run_wrapper start
check "wrapper start calls systemctl start" grep -qx -- '--no-ask-password start kanata-remote.service' "$tmp/log"
: >"$tmp/log"
run_wrapper stop
check "wrapper stop calls systemctl stop" grep -qx -- '--no-ask-password stop kanata-remote.service' "$tmp/log"
MOCK_EXIT=1 run_wrapper start
check "wrapper exits 0 when systemctl fails (Sunshine aborts the stream otherwise)" test $? -eq 0
run_wrapper bogus 2>/dev/null
check "wrapper rejects an unknown action" test $? -eq 2

# --- Sunshine apps.json modifier --------------------------------------------
cat >"$tmp/apps.json" <<'EOF'
{
  "env": { "PATH": "$(PATH):$(HOME)/.local/bin" },
  "apps": [
    { "name": "Desktop", "image-path": "desktop.png" },
    {
      "name": "Low Res Desktop",
      "image-path": "desktop.png",
      "prep-cmd": [ { "do": "xrandr --output HDMI-1 --mode 1920x1080", "undo": "xrandr --output HDMI-1 --mode 1920x1200" } ]
    },
    {
      "name": "Steam Big Picture",
      "detached": ["setsid steam steam://open/bigpicture"],
      "prep-cmd": [ { "do": "", "undo": "setsid steam steam://close/bigpicture" } ],
      "image-path": "steam.png"
    }
  ]
}
EOF
bash "$modify" <"$tmp/apps.json" >"$tmp/out.json"
bash "$modify" <"$tmp/out.json" >"$tmp/out2.json"
j() { jq -e "$1" "$tmp/out.json"; }

check "modifier output is valid JSON" jq -e . "$tmp/out.json"
check "Desktop starts kanata-remote and stops it afterwards" j '.apps[]|select(.name=="Desktop")|.["prep-cmd"]|any(.do=="sunshine-kanata-remote start" and .undo=="sunshine-kanata-remote stop")'
check "Low Res Desktop starts kanata-remote" j '.apps[]|select(.name=="Low Res Desktop")|.["prep-cmd"]|any(.do=="sunshine-kanata-remote start" and .undo=="sunshine-kanata-remote stop")'
check "Low Res Desktop keeps its xrandr command" j '.apps[]|select(.name=="Low Res Desktop")|.["prep-cmd"]|any(.do|startswith("xrandr"))'
check "Desktop (raw keys) is added and stops kanata-remote" j '.apps[]|select(.name=="Desktop (raw keys)")|.["prep-cmd"]|any(.do=="sunshine-kanata-remote stop")'
check "Desktop (raw keys) has the desktop image" j '.apps[]|select(.name=="Desktop (raw keys)")|.["image-path"]=="desktop.png"'
check "Steam Big Picture is untouched" bash -c "[ \"\$(jq -S '.apps[]|select(.name==\"Steam Big Picture\")' '$tmp/out.json')\" = \"\$(jq -S '.apps[]|select(.name==\"Steam Big Picture\")' '$tmp/apps.json')\" ]"
check "env is kept" j '.env.PATH=="$(PATH):$(HOME)/.local/bin"'
check "modifier is idempotent" cmp -s "$tmp/out.json" "$tmp/out2.json"
check "modifier writes nothing when apps.json does not exist yet" bash -c "[ -z \"\$(bash '$modify' </dev/null)\" ]"

# --- service setup script ---------------------------------------------------
check "setup script has valid syntax" bash -n "$setup"
mkdir -p "$tmp/home/.config/kanata" "$tmp/stub"
touch "$tmp/home/.config/kanata/kanata-remote.kbd"
cat >"$tmp/stub/sudo" <<'EOF'
#!/bin/bash
# Fake sudo: write files under $STUB_ROOT instead of /etc, log everything else.
if [ "$1" = tee ]; then
  for last; do :; done
  mkdir -p "$(dirname "$STUB_ROOT$last")"
  exec tee "$STUB_ROOT$last"
fi
echo "sudo $*" >>"$STUB_ROOT/calls"
EOF
cat >"$tmp/stub/kanata" <<'EOF'
#!/bin/sh
EOF
chmod +x "$tmp/stub/sudo" "$tmp/stub/kanata"
STUB_ROOT="$tmp/root" HOME="$tmp/home" PATH="$tmp/stub:$PATH" bash "$setup" >/dev/null 2>&1
unit=$tmp/root/etc/systemd/system/kanata-remote.service
rule=$tmp/root/etc/polkit-1/rules.d/50-kanata-remote.rules
check "unit runs kanata with the remote config" grep -q "^ExecStart=$(command -v kanata || echo /usr/bin/kanata) --cfg $tmp/home/.config/kanata/kanata-remote.kbd --no-wait" "$unit"
check "unit is not enabled at boot (Sunshine starts it)" bash -c "! grep -q '^\[Install\]' '$unit'"
check "polkit rule allows this user to manage only kanata-remote" bash -c "grep -q 'kanata-remote.service' '$rule' && grep -q 'subject.user == \"$(id -un)\"' '$rule' && grep -q 'org.freedesktop.systemd1.manage-units' '$rule'"
check "polkit rule allows only start and stop" bash -c "grep -q '\"start\"' '$rule' && grep -q '\"stop\"' '$rule' && ! grep -q '\"restart\"' '$rule'"
check "setup reloads systemd" grep -q 'systemctl daemon-reload' "$tmp/root/calls"
check "setup does not enable the unit" bash -c "! grep -q 'enable' '$tmp/root/calls'"

# --- Karabiner leaves Moonlight alone ----------------------------------------
for des in "Delete -> F19" \
  "ROption -> Option / Cmb+Tab (Colemak)" \
  "ROption -> Option / Delete (Filco)" \
  "Swap Option / Command on certain devices" \
  "Swap Cmd+V & Cmd+D (Colemak)"; do
  rule_text=$(awk -v d="{:des \"$des\"" 'index($0,d){p=1} p{print} p&&/\]\}$/{exit}' "$karabiner")
  check "Karabiner skips Moonlight: $des" grep -q ':!remote-omarchy' <<<"$rule_text"
done

exit $fail
