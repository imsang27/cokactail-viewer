#!/bin/bash
# Builds "TailRemote Viewer.app", signs it, and installs it to /Applications.
#   SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" ./build.sh
#   INSTALL=0 ./build.sh   # build only (.build/TailRemote Viewer.app)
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

app=".build/TailRemote Viewer.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin_dir/TailRemoteViewer" "$app/Contents/MacOS/TailRemoteViewer"
cp Packaging/Info.plist "$app/Contents/Info.plist"

codesign --force --options runtime --timestamp=none --sign "$SIGN_IDENTITY" "$app"
codesign --verify --deep --strict "$app"
echo "Built $app"

if [[ "${INSTALL:-1}" == "1" ]]; then
    dest="/Applications/TailRemote Viewer.app"
    rm -rf "$dest"
    ditto "$app" "$dest"
    echo "Installed $dest"
fi
