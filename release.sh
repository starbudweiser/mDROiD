#!/bin/zsh
# Publie une version : compile, notarise (Apple), zippe puis crée la release GitHub.
# Ne jamais exécuter sans accord explicite de Stéphan.
set -euo pipefail
cd "$(dirname "$0")"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
TAG="v$VERSION"
DIST="$PWD/dist"
NOTES="${1:-mDROÏD $VERSION}"

git diff --quiet && git diff --cached --quiet || { echo "Modifications non commitées : commiter avant la release." >&2; exit 1; }
! git rev-parse "$TAG" >/dev/null 2>&1 || { echo "La version $TAG existe déjà." >&2; exit 1; }

NO_INSTALL=1 ./build_app.sh
rm -rf "$DIST"
DIST="$DIST" "/Volumes/OWC 6To/TAF/DEV/_TOOLS/notarize_app.sh" "mDROÏD.app"
ZIP="$DIST/mDROiD-$VERSION.zip"
mv "$DIST/mDROÏD.zip" "$ZIP"

git tag "$TAG" && git push -q origin "$TAG"
gh release create "$TAG" "$ZIP" --title "mDROÏD $VERSION" --notes "$NOTES"
