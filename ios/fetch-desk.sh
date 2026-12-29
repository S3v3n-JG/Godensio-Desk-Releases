#!/bin/bash
# Puts the desk (the same files as Godensio Song Mastering for Android) into ios/www.
set -euo pipefail
cd "$(dirname "$0")"
VER="${1:-1.4.3}"
curl -fsSL -o /tmp/smd.apk "https://github.com/S3v3n-JG/Godensio-Desk-Releases/releases/download/mastering-android-$VER/Godensio-Song-Mastering-Android.apk"
rm -rf www /tmp/smd && mkdir -p /tmp/smd && unzip -q /tmp/smd.apk 'assets/www/*' -d /tmp/smd
mv /tmp/smd/assets/www www   # android-bridge.js stays: its Android parts switch themselves off on iPhone
test -f www/mastering/index.html && test -f www/mastering/sep/ort-wasm-simd-threaded.wasm
du -sh www
