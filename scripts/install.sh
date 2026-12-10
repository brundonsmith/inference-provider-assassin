#!/bin/zsh
# Builds the app, installs it to ~/Applications, and (re)launches it.
set -euo pipefail
cd "${0:A:h}/.."

APP_NAME="Inference Provider Assassin"
EXECUTABLE="InferenceProviderAssassin"
BUILD_APP="build/$APP_NAME.app"
INSTALL_APP="$HOME/Applications/$APP_NAME.app"

swift build -c release --product "$EXECUTABLE"
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf -- "$BUILD_APP"
mkdir -p "$BUILD_APP/Contents/MacOS"
cp "$BIN_DIR/$EXECUTABLE" "$BUILD_APP/Contents/MacOS/"
cp Resources/Info.plist "$BUILD_APP/Contents/"
codesign --force --sign - "$BUILD_APP"

pkill -x "$EXECUTABLE" 2>/dev/null || true
mkdir -p "$HOME/Applications"
rm -rf -- "$INSTALL_APP"
cp -R "$BUILD_APP" "$INSTALL_APP"
open "$INSTALL_APP"
echo "Installed and launched: $INSTALL_APP"
