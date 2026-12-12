#!/bin/bash
# usage: usb-bundle.sh <version> <folder with the release files> [guide.pdf]
# Makes "Teacher Desk <version> - offline installer" (folder and .zip) to copy onto a USB drive or a shared folder,
# for schools with weak or no internet. Every file is checked against SHA256SUMS.txt.
set -e
SUM="sha256sum"; command -v sha256sum >/dev/null || SUM="shasum -a 256"   # Linux or Mac
V=$1; SRC=$2; GUIDE=$3; OUT="Teacher Desk $V - offline installer"
[ -d "$SRC" ] || { echo "folder not found: $SRC"; exit 1; }
rm -rf "$OUT" "$OUT.zip"; mkdir -p "$OUT/Mac" "$OUT/Windows" "$OUT/Android"
cp "$SRC/Teacher-Desk-macOS-Apple-Silicon.zip" "$SRC/Teacher-Desk-macOS-Intel.zip" "$OUT/Mac/"
cp "$SRC/Teacher-Desk-Windows-Setup.exe" "$OUT/Windows/"
cp "$SRC/Teacher-Desk-Android.apk" "$OUT/Android/"
[ -n "$GUIDE" ] && [ -f "$GUIDE" ] && cp "$GUIDE" "$OUT/Teacher Desk User Guide.pdf"
( cd "$OUT" && find . -type f ! -name SHA256SUMS.txt ! -name 'START HERE.html' -print0 | sort -z | xargs -0 $SUM > SHA256SUMS.txt )
cat > "$OUT/START HERE.html" <<HTML
<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Teacher Desk $V · install without internet</title>
<style>body{font:16px/1.55 -apple-system,Segoe UI,Roboto,Arial,sans-serif;max-width:760px;margin:0 auto;padding:28px 18px;color:#1f2933;background:#f4f6f5}h1{margin:0 0 4px}h2{margin:26px 0 6px}.c{background:#fff;border:1px solid #dde3e0;border-radius:16px;padding:14px 18px;margin:12px 0}code{background:#eef2f1;padding:1px 6px;border-radius:6px}small{color:#6b7280}</style></head><body>
<h1>Teacher Desk $V</h1><p>Install it on computers and tablets without internet. Copy this whole folder to a USB drive or a shared folder. Updates come by themselves later, whenever the device is online.</p>
<div class="c"><h2>🪟 Windows 10 and 11</h2><ol><li>Open the <b>Windows</b> folder and double-click <code>Teacher-Desk-Windows-Setup.exe</code>.</li><li>If Windows says “Windows protected your PC”, click <b>More info → Run anyway</b>.</li></ol></div>
<div class="c"><h2>🍎 Mac</h2><ol><li>Open the <b>Mac</b> folder. Apple M1–M4: <code>Teacher-Desk-macOS-Apple-Silicon.zip</code>. Older Intel Macs: <code>Teacher-Desk-macOS-Intel.zip</code>.</li><li>Double-click the zip, then drag <b>Teacher Desk</b> into <b>Applications</b>.</li><li>The first time, right-click Teacher Desk → <b>Open</b> → <b>Open</b>.</li></ol></div>
<div class="c"><h2>🤖 Android phones and tablets</h2><ol><li>Copy <code>Android/Teacher-Desk-Android.apk</code> to the tablet (USB cable, OTG drive, or Bluetooth).</li><li>Tap it in the Files app and allow <b>Install unknown apps</b> for Files when asked.</li><li>Already have Teacher Desk on a phone? Open <b>Settings → Install on another device → Send Teacher Desk</b> to send it by Nearby Share or Bluetooth, no internet needed.</li></ol></div>
<div class="c"><h2>Move a teacher’s classes</h2><p>On the old device: <b>Settings → Back up now</b>. Copy the backup file over, then on the new device: <b>Settings → Import → Backup</b>.</p></div>
<p><small>Every file is listed in SHA256SUMS.txt so the school’s IT person can check nothing was changed. Made by Godensio.</small></p></body></html>
HTML
zip -qry "$OUT.zip" "$OUT"; ls -la "$OUT.zip"
