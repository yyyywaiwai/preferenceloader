#!/bin/sh
# Start at the bottom of the single-column Settings list.
set -eu
vm=${1:?Pass a vphone name followed by the visible tweak labels}
shift
rpc() { vphone-launchpad-cli guest rpc "$vm" "$@"; }
tap() {
    rpc ui.tap_element "$1" | jq -e '.result.tapped' >/dev/null
    sleep 0.7  # Accessibility updates before the navigation animation accepts taps.
}
check_list() {
    rpc ui.tree '{"max_elements":150}' | python3 "$(dirname "$0")/check-sidebar.py" "$@"
}

check_list "$@"
for label do
    row=$(jq -nc --arg id "PreferenceLoader.$label" '{identifier:$id,match:"exact"}')
    tap "$row"
    rpc ui.wait_gone "$row" | jq -e '.result.disappeared' >/dev/null
    tap '{"identifier":"BackButton","match":"exact"}'
    rpc ui.wait "$row" | jq -e '.result.found' >/dev/null
    check_list "$@"
done
