#!/bin/bash

# Install the kanata-remote systemd unit: a second kanata for keys that arrive
# from Moonlight through Sunshine (see ~/.config/kanata/kanata-remote.kbd). It is
# not enabled at boot. Sunshine starts and stops it per app through
# sunshine-kanata-remote, so a polkit rule lets this user start and stop that
# one unit without a password. Runs once, after files are applied.
set -u

if ! command -v kanata >/dev/null 2>&1; then
  echo "kanata is not installed, skipping kanata-remote setup."
  exit 0
fi

KANATA_BIN="$(command -v kanata)"
KANATA_CFG="${HOME}/.config/kanata/kanata-remote.kbd"
USER_NAME="$(id -un)"

if [ ! -f "$KANATA_CFG" ]; then
  echo "kanata config not found at ${KANATA_CFG}, skipping kanata-remote setup."
  exit 0
fi

sudo tee /etc/systemd/system/kanata-remote.service >/dev/null <<EOF
[Unit]
Description=Kanata keyboard remapper for Moonlight (Sunshine) input
Documentation=https://github.com/jtroo/kanata

[Service]
Type=simple
ExecStart=${KANATA_BIN} --cfg ${KANATA_CFG} --no-wait
Restart=on-failure
RestartSec=3
Nice=-20
OOMScoreAdjust=-500
EOF

sudo tee /etc/polkit-1/rules.d/50-kanata-remote.rules >/dev/null <<EOF
// Managed by dotfiles (run_once_after_09_setup_kanata_remote_service.sh).
// Lets ${USER_NAME} start and stop kanata-remote.service, nothing else.
polkit.addRule(function(action, subject) {
  if (action.id == "org.freedesktop.systemd1.manage-units" &&
      action.lookup("unit") == "kanata-remote.service" &&
      (action.lookup("verb") == "start" || action.lookup("verb") == "stop") &&
      subject.user == "${USER_NAME}") {
    return polkit.Result.YES;
  }
});
EOF

sudo systemctl daemon-reload
