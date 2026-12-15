#!/bin/zsh
# Construit, notarise et prépare l'archive de diffusion GitHub Release de mPIXELS.
set -euo pipefail
cd "$(dirname "$0")"

./build_app.sh
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "mPIXELS.app/Contents/Info.plist")
mkdir -p dist
ZIP="dist/mPIXELS-${VERSION}.zip"
rm -f "$ZIP"

NOTARIZE="/Volumes/OWC 6To/TAF/DEV/_TOOLS/notarize_app.sh"
if [ -x "$NOTARIZE" ]; then
  "$NOTARIZE" "mPIXELS.app"
  cp "/Volumes/OWC 6To/TAF/DEV/_TOOLS/notarized/mPIXELS.zip" "$ZIP"
else
  /usr/bin/ditto -c -k --keepParent "mPIXELS.app" "$ZIP"
fi
echo "Archive notarisée prête : $ZIP"
