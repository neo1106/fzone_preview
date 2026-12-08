#!/bin/sh
set -e

cd "$CI_PRIMARY_REPOSITORY_PATH"

git clone https://github.com --depth 1 -b stable "$HOME/flutter"
export PATH="$PATH:$HOME/flutter/bin"

flutter config --no-enable-swift-package-manager
flutter precache --ios
flutter pub get
flutter build ios --config-only --no-codesign

exit 0
