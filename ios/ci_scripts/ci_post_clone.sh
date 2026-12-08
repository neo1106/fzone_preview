#!/bin/sh
set -e

# Clone Flutter SDK (gunakan branch sesuai kebutuhan, misal stable)
git clone https://github.com -b stable --depth 1 $HOME/flutter
export PATH="$PATH:$HOME/flutter/bin"

# Siapkan Flutter & dependensi iOS
flutter precache --ios
flutter pub get

# Install dependensi CocoaPods jika menggunakan pods
cd ios && pod install --repo-update && cd ..