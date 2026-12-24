#!/bin/zsh
# Derler ve ~/Applications içine kurar. Haber arşivine dokunmaz.
set -e
cd "$(dirname "$0")"
xcodebuild -project SEOHaberleri.xcodeproj -target "SEO Haberleri" -configuration Release SYMROOT="$PWD/build" OBJROOT="$PWD/build/ara" -quiet build
KAYNAK="$PWD/build/Release/SEO Haberleri.app"; HEDEF="$HOME/Applications/SEO Haberleri.app"
codesign --verify --deep --strict "$KAYNAK"
osascript -e 'if application id "com.tuli.seohaberleri" is running then tell application id "com.tuli.seohaberleri" to quit' 2>/dev/null || true
sleep 1
mkdir -p "$HOME/Applications"; rm -rf "$HEDEF"; ditto "$KAYNAK" "$HEDEF"
# Derleme klasöründeki kopya widget listesinde ikinci kez görünmesin.
LS=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
$LS -u "$KAYNAK" 2>/dev/null || true; rm -rf "$KAYNAK"
$LS -f "$HEDEF"
echo "Kuruldu: $HEDEF"
