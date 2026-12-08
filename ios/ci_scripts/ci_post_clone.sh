#!/bin/sh
set -e

cd "$CI_PRIMARY_REPOSITORY_PATH"

brew install --cask flutter

flutter config --no-enable-swift-package-manager
flutter precache --ios
flutter pub get
flutter build ios --release --config-only --no-codesign

if [ -f "ios/Podfile" ]; then
  cd ios && pod install
fi

exit 0
