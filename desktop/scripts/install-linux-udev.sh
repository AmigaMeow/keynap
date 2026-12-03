#!/usr/bin/env bash
set -euo pipefail

# Grants current user read/write access to keyboard /dev/input/event* devices
# so Keynap can use Linux evdev (EVIOCGRAB) on both Wayland and X11 without running as root.

USER_NAME="${SUDO_USER:-$USER}"
echo "Adding '$USER_NAME' to the 'input' group..."
sudo usermod -aG input "$USER_NAME"

cat <<'RULE' | sudo tee /etc/udev/rules.d/99-keynap.rules >/dev/null
KERNEL=="event*", SUBSYSTEM=="input", MODE="0660", GROUP="input"
RULE

sudo udevadm control --reload-rules
sudo udevadm trigger
echo "Done! Log out and log back in once so the 'input' group membership takes effect."
