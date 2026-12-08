#!/bin/sh
set -e

cd "$CI_PRIMARY_REPOSITORY_PATH"

REPO_HOST="github.com"
REPO_PATH="flutter/flutter.git"
git clone "https://${REPO_HOST}/${REPO_PATH}" --depth 1 -b stable "$HOME/flutter"

export PATH="$PATH:$HOME/flutter/bin"

flutter precache --ios
flutter pub get
flutter build ios --release --config-only --no-codesign

if [ -f "ios/Podfile" ]; then
  cd ios && pod install
fi

exit 0
EOF