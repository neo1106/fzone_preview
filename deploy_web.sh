#!/usr/bin/env bash
# Build the Flutter web app and publish it to https://preview.fzonegym.com
#
# Every build goes into its own folder /b/<version>/ and only /index.html (never
# cached) points at the current one via <base href>, so Cloudflare and browsers
# always fetch fresh files after a deploy (Flutter's asset names never change).
set -euo pipefail

export PATH=/opt/flutter/bin:$PATH
APP_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET=/var/www/preview.fzonegym.com/app
VERSION=$(date +%Y%m%d%H%M%S)

cd "$APP_DIR"
flutter build web --release --base-href "/b/$VERSION/"

mkdir -p "$TARGET/b"
rsync -a "$APP_DIR/build/web/" "$TARGET/b/$VERSION/"
# rsync -a copies the old mtime of build/web; reset it so the cleanup below does not delete this build.
touch "$TARGET/b/$VERSION"
# Browser push: Firebase registers its service worker at the site root (/firebase-messaging-sw.js),
# outside the versioned build folder, and the worker imports firebase-config.js from the same place.
for f in firebase-messaging-sw.js firebase-config.js; do
  cp "$APP_DIR/build/web/$f" "$TARGET/$f.tmp" && mv "$TARGET/$f.tmp" "$TARGET/$f"
done
# Switch visitors to the new build last, once all its files are in place.
cp "$TARGET/b/$VERSION/index.html" "$TARGET/index.html.tmp" && mv "$TARGET/index.html.tmp" "$TARGET/index.html"

# Keep older builds for a week: browsers may hold an older index.html for a few hours.
find "$TARGET/b" -mindepth 1 -maxdepth 1 -type d -mtime +7 -exec rm -rf {} +
chown -R www-data:www-data "$(dirname "$TARGET")"
echo "Deployed build $VERSION to $TARGET/b/$VERSION"
