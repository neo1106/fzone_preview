#!/bin/sh
set -e

# Pindah ke folder utama proyek Flutter
cd "$CI_PRIMARY_REPOSITORY_PATH"

# Unduh Flutter SDK
git clone https://github.com --depth 1 -b stable "$HOME/flutter"
export PATH="$PATH:$HOME/flutter/bin"

# Generate file ephemeral dan FlutterGeneratedPluginSwiftPackage
flutter precache --ios
flutter pub get
flutter build ios --config-only --no-codesign

exit 0
