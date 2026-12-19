#!/bin/bash
# Builds "CokacRemote Viewer.app", signs it, and installs it to /Applications.
#   SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" ./build.sh
#   INSTALL=0 ./build.sh   # build only (.build/CokacRemote Viewer.app)
#   RELEASE=1 ./build.sh   # sign with a secure timestamp, as notarization requires
set -euo pipefail
cd "$(dirname "$0")"

: "${SIGN_IDENTITY:?SIGN_IDENTITY를 지정하세요. 예: SIGN_IDENTITY=\"Developer ID Application: Name (TEAMID)\" ./build.sh}"

# Some setups resolve a Command Line Tools SDK that xcodebuild cannot read; use Xcode's.
if ! xcrun --show-sdk-version >/dev/null 2>&1; then
    export SDKROOT="$(xcodebuild -version -sdk macosx Path)"
fi

arch="${ARCH:-$(uname -m)}"
swift build -c release --arch "$arch"
bin_dir="$(swift build -c release --arch "$arch" --show-bin-path)"

app=".build/CokacRemote Viewer.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/CokacRemoteViewer" "$app/Contents/MacOS/CokacRemoteViewer"
cp Packaging/Info.plist "$app/Contents/Info.plist"
cp Packaging/CokacRemoteViewer.icns "$app/Contents/Resources/"
# Every copy of the app carries its license (AGPL-3.0).
cp LICENSE "$app/Contents/Resources/"

# Everyday builds skip Apple's timestamp server so they work offline. A build that will
# be notarized needs the real timestamp.
if [[ "${RELEASE:-0}" == "1" ]]; then timestamp=--timestamp; else timestamp=--timestamp=none; fi
codesign --force --options runtime "$timestamp" --sign "$SIGN_IDENTITY" "$app"
codesign --verify --deep --strict "$app"
echo "Built $app"

if [[ "${INSTALL:-1}" == "1" ]]; then
    dest="/Applications/CokacRemote Viewer.app"
    rm -rf "$dest"
    ditto "$app" "$dest"
    echo "Installed $dest"
fi
