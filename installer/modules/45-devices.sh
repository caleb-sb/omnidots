#!/usr/bin/env bash
#
# Tools for the backlight and Bluetooth adapter, when the machine has them.

set -euo pipefail
# shellcheck source=installer/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"

has_flag WITH_DESKTOP || exit 0

lists=()
if has_flag HAS_BACKLIGHT; then
  lists+=(backlight)
fi
if has_flag HAS_BLUETOOTH; then
  lists+=(bluetooth)
fi

((${#lists[@]} == 0)) || install_package_list "${lists[@]}"

# blueman's AutoConnect plugin reconnects its listed devices every 60
# seconds, which takes headphones back from any other device they switch
# to. BlueZ still reconnects trusted devices on its own. dbus-run-session
# lets the setting reach dconf even when no desktop session is running.
if has_flag HAS_BLUETOOTH; then
  log_info "Turning off blueman's AutoConnect plugin"
  run dbus-run-session -- gsettings set org.blueman.general plugin-list "['!AutoConnect']"
fi
