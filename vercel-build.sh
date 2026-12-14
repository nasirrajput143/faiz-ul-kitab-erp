#!/usr/bin/env bash
# Vercel build for Faiz-ul-Kitab web.
# Restores binary assets missing from GitHub (Amiri fonts, icon),
# installs Flutter stable, and builds the web release.
set -euo pipefail

mkdir -p assets/fonts assets/icon
for font in Amiri-Regular.ttf Amiri-Bold.ttf; do
  if [ ! -f "assets/fonts/$font" ]; then
    echo "Downloading $font (SIL OFL 1.1) from google/fonts"
    curl -fsSL -o "assets/fonts/$font" \
      "https://raw.githubusercontent.com/google/fonts/main/ofl/amiri/$font"
  fi
done
if [ ! -f assets/icon/app_icon_512.png ]; then
  cp web/icons/Icon-512.png assets/icon/app_icon_512.png
fi

if [ ! -d /tmp/flutter ]; then
  git clone --depth 1 -b stable https://github.com/flutter/flutter.git /tmp/flutter
fi
export PATH="/tmp/flutter/bin:$PATH"
git config --global --add safe.directory /tmp/flutter || true
flutter config --enable-web --no-analytics
flutter pub get
flutter build web --release
