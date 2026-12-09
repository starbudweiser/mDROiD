#!/bin/zsh
# Construit « mDROÏD.app », la signe (Developer ID via DEV/_TOOLS/sign_app.sh) et l'installe dans
# ~/Applications/Applications Personnelles.
# DEV=1 : édition de développement « mDROÏD Dev.app » (identifiant fr.stephan.mdroid.dev), jamais installée.
# NO_INSTALL=1 : ne pas installer ; NO_OPEN=1 : ne pas lancer.
set -euo pipefail
cd "$(dirname "$0")"

APP="mDROÏD.app"
if [ -n "${DEV:-}" ]; then
  APP="mDROÏD Dev.app"
  NO_INSTALL=1
fi
DEST="${INSTALL_DIR:-$HOME/Applications/Applications Personnelles}"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" /tmp/swift-cache

swiftc -O -swift-version 5 -parse-as-library \
  -module-cache-path /tmp/swift-cache \
  -target arm64-apple-macos15 \
  -o "$APP/Contents/MacOS/mDROiD" \
  Sources/*.swift

cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Resources/Info.plist "$APP/Contents/Info.plist"

if [ -n "${DEV:-}" ]; then
  /usr/libexec/PlistBuddy \
    -c "Set :CFBundleIdentifier fr.stephan.mdroid.dev" \
    -c "Set :CFBundleName mDROÏD Dev" \
    -c "Set :CFBundleDisplayName mDROÏD Dev" \
    "$APP/Contents/Info.plist"
fi

for l in fr en es it; do
  mkdir -p "$APP/Contents/Resources/$l.lproj"
  cp "Resources/$l.lproj/InfoPlist.strings" "$APP/Contents/Resources/$l.lproj/InfoPlist.strings"
done

SIGN="/Volumes/OWC 6To/TAF/DEV/_TOOLS/sign_app.sh"
if [ -x "$SIGN" ]; then
  "$SIGN" "$APP"
else
  codesign --force --deep -s - "$APP"
fi

if [ -z "${NO_INSTALL:-}" ]; then
  mkdir -p "$DEST"
  pkill -x mDROiD 2>/dev/null || true
  rm -rf "$DEST/$APP"
  cp -R "$APP" "$DEST/$APP"
  echo "Installée : $DEST/$APP"
fi

echo "OK : $APP"
