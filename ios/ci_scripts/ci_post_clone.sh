#!/bin/sh
set -e

cd "$CI_PRIMARY_REPOSITORY_PATH"

FLUTTER_VERSION="3.27.1"
curl -O "https://googleapis.com{FLUTTER_VERSION}-stable.zip"
unzip -q "flutter_macos_arm64_${FLUTTER_VERSION}-stable.zip" -d "$HOME"
export PATH="$PATH:$HOME/flutter/bin"

flutter precache --ios
flutter pub get
flutter build ios --release --config-only --no-codesign

if [ -f "ios/Podfile" ]; then
  cd ios && pod install
fi

exit 0
EOF