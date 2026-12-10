#!/bin/zsh
# Optional: lets your user kill TGOnDeviceInferenceProviderService as root
# without a password prompt, by allowing exactly one command via sudoers:
#
#   /usr/bin/pkill -9 -f <the service's executable path>
#
# The app detects this rule automatically (`sudo -n -l`) and skips the admin
# prompt. Run this script yourself; it will ask for your password once.
# Undo with: sudo rm /etc/sudoers.d/inference-provider-assassin
set -euo pipefail

TARGET="/System/Library/ExtensionKit/Extensions/TGOnDeviceInferenceProviderService.appex/Contents/MacOS/TGOnDeviceInferenceProviderService"
RULE="$USER ALL=(root) NOPASSWD: /usr/bin/pkill -9 -f $TARGET"
DEST="/etc/sudoers.d/inference-provider-assassin"
TMP="$(mktemp)"
trap 'rm -f -- "$TMP"' EXIT

print -r -- "$RULE" > "$TMP"
sudo visudo -cf "$TMP"
sudo install -m 0440 -o root -g wheel "$TMP" "$DEST"
echo "Installed $DEST:"
echo "  $RULE"
