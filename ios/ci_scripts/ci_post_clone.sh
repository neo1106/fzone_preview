#!/bin/sh
set -e

# Pindah ke direktori utama repositori
cd "$CI_PRIMARY_REPOSITORY_PATH"

# Unduh Flutter SDK dari URL lengkap
git clone https://github.com --depth 1 -b stable "$HOME/flutter"
export PATH="$PATH:$HOME/flutter/bin"

# Siapkan artefak iOS dan konfigurasi release
flutter config --no-enable-swift-package-manager
flutter precache --ios
flutter pub get
flutter build ios --release --config-only --no-codesign

exit 0
