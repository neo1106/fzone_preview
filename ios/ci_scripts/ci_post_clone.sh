#!/bin/sh
set -e

# Pindah ke direktori utama repositori
cd "$CI_PRIMARY_REPOSITORY_PATH"

# Unduh Flutter SDK dari repositori resmi yang lengkap
git clone https://github.com --depth 1 -b stable "$HOME/flutter"
export PATH="$PATH:$HOME/flutter/bin"

# Siapkan artefak iOS dan generate FlutterGeneratedPluginSwiftPackage
flutter precache --ios
flutter pub get
flutter build ios --release --config-only --no-codesign

# Jalankan pod install hanya jika Podfile ada
if [ -f "ios/Podfile" ]; then
  cd ios && pod install
fi

exit 0
