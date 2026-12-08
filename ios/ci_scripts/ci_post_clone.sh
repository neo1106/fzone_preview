#!/bin/sh
set -e

# Pindah ke direktori utama repositori
cd "$CI_PRIMARY_REPOSITORY_PATH"

# Unduh Flutter SDK
git clone https://github.com --depth 1 -b stable "$HOME/flutter"
export PATH="$PATH:$HOME/flutter/bin"

# Siapkan artefak iOS dan generate FlutterGeneratedPluginSwiftPackage
flutter precache --ios
flutter pub get
flutter build ios --release --config-only --no-codesign

exit 0
