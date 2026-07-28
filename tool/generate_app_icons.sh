#!/bin/zsh

set -euo pipefail

MASTER="assets/branding/app_icon_master.png"
IOS="ios/Runner/Assets.xcassets/AppIcon.appiconset"
MACOS="macos/Runner/Assets.xcassets/AppIcon.appiconset"

resize() {
  local size="$1"
  local output="$2"
  rtk proxy sips -z "$size" "$size" "$MASTER" --out "$output"
}

# In-app branding.
resize 192 "assets/branding/shiguang_logo.png"

# Android launcher icons.
resize 48 "android/app/src/main/res/mipmap-mdpi/ic_launcher.png"
resize 72 "android/app/src/main/res/mipmap-hdpi/ic_launcher.png"
resize 96 "android/app/src/main/res/mipmap-xhdpi/ic_launcher.png"
resize 144 "android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png"
resize 192 "android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png"

# iOS and iPadOS app icons.
resize 20 "$IOS/Icon-App-20x20@1x.png"
resize 40 "$IOS/Icon-App-20x20@2x.png"
resize 60 "$IOS/Icon-App-20x20@3x.png"
resize 29 "$IOS/Icon-App-29x29@1x.png"
resize 58 "$IOS/Icon-App-29x29@2x.png"
resize 87 "$IOS/Icon-App-29x29@3x.png"
resize 40 "$IOS/Icon-App-40x40@1x.png"
resize 80 "$IOS/Icon-App-40x40@2x.png"
resize 120 "$IOS/Icon-App-40x40@3x.png"
resize 120 "$IOS/Icon-App-60x60@2x.png"
resize 180 "$IOS/Icon-App-60x60@3x.png"
resize 76 "$IOS/Icon-App-76x76@1x.png"
resize 152 "$IOS/Icon-App-76x76@2x.png"
resize 167 "$IOS/Icon-App-83.5x83.5@2x.png"
resize 1024 "$IOS/Icon-App-1024x1024@1x.png"

# macOS app icons.
resize 16 "$MACOS/app_icon_16.png"
resize 32 "$MACOS/app_icon_32.png"
resize 64 "$MACOS/app_icon_64.png"
resize 128 "$MACOS/app_icon_128.png"
resize 256 "$MACOS/app_icon_256.png"
resize 512 "$MACOS/app_icon_512.png"
resize 1024 "$MACOS/app_icon_1024.png"

# Windows icon resource.
resize 256 "/tmp/shiguang_icon_256.png"
rtk proxy sips -s format ico "/tmp/shiguang_icon_256.png" \
  --out "windows/runner/resources/app_icon.ico"

# Browser tab and installable web app icons.
resize 32 "web/favicon.png"
resize 192 "web/icons/Icon-192.png"
resize 512 "web/icons/Icon-512.png"
resize 192 "web/icons/Icon-maskable-192.png"
resize 512 "web/icons/Icon-maskable-512.png"
