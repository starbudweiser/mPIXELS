#!/bin/zsh
# Construit mPIXELS.app (app macOS + mpixels-cli/MCP + 6 plugins .mpixelsmod + worker Python),
# signe avec Developer ID puis installe dans ~/Applications/Applications Personnelles.
# DEV=1 : édition de développement isolée « mPIXELS Dev.app » (fr.stephan.mpixels.dev, données remises à zéro, jamais installée).
# NO_INSTALL=1 : ne pas copier dans ~/Applications/Applications Personnelles.
set -euo pipefail
cd "$(dirname "$0")"

NAME="mPIXELS"
BID="fr.stephan.mpixels"
if [ -n "${DEV:-}" ]; then
  NAME="mPIXELS Dev"
  BID="fr.stephan.mpixels.dev"
  NO_INSTALL=1
  # Build de test vierge : reproduit le premier lancement d'un nouvel utilisateur
  rm -rf "$HOME/Library/Application Support/mPIXELS Dev"
fi

APP="$NAME.app"
DEST="$HOME/Applications/Applications Personnelles"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# Compilation des 2 binaires distincts (APFS insensible à la casse : mPIXELS + mpixels-cli)
swiftc -O -swift-version 5 -parse-as-library -target arm64-apple-macos15 \
  -o "$APP/Contents/MacOS/mPIXELS" \
  Sources/Core/*.swift Sources/App/*.swift

swiftc -O -swift-version 5 -target arm64-apple-macos15 \
  -o "$APP/Contents/MacOS/mpixels-cli" \
  Sources/Core/*.swift Sources/CLI/main.swift

# Ressources : icône, 4 langues, 6 plugins .mpixelsmod, worker Python
cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R Resources/Lang "$APP/Contents/Resources/Lang"
cp -R Resources/Modules "$APP/Contents/Resources/Modules"
cp -R Resources/worker "$APP/Contents/Resources/worker"
cp -R Resources/splash "$APP/Contents/Resources/splash"
cp docs/KIT_PROMPTING_PLUGIN.md "$APP/Contents/Resources/KIT_PROMPTING_PLUGIN.md"
chmod +x "$APP/Contents/Resources/worker/pixel_worker.py"
chmod +x "$APP/Contents/Resources/worker/fast_batch_worker.py"
chmod +x "$APP/Contents/Resources/worker/fibo_batch_worker.py"
chmod +x "$APP/Contents/Resources/worker/flux_batch_worker.py"

cp Resources/Info.plist "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy \
  -c "Set :CFBundleIdentifier $BID" \
  -c "Set :CFBundleDisplayName $NAME" \
  -c "Set :CFBundleName $NAME" \
  "$APP/Contents/Info.plist"

for l in fr en es it; do
  mkdir -p "$APP/Contents/Resources/$l.lproj"
  cp "Resources/$l.lproj/InfoPlist.strings" "$APP/Contents/Resources/$l.lproj/"
done

SIGN="/Volumes/OWC 6To/TAF/DEV/_TOOLS/sign_app.sh"
if [ -x "$SIGN" ]; then
  "$SIGN" "$APP"
else
  codesign --force --deep -s - "$APP"
fi

if [ -z "${NO_INSTALL:-}" ]; then
  mkdir -p "$DEST"
  pkill -x mPIXELS 2>/dev/null || true
  rm -rf "$DEST/$APP"
  cp -R "$APP" "$DEST/$APP"
  echo "Installée : $DEST/$APP"
fi

echo "OK : $APP"
