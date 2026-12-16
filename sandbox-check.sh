#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
# Isolated local test artifact only. Leave the release signature and data alone.
set -euo pipefail
cd "$(dirname "$0")"
v=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
src="Release-$v/Asaph.app"
codesign --verify --strict --deep "$src"
if [[ -e "$src/Contents/MacOS/ATEM" ]]; then
  echo "Sandbox checks require the standard build without the ATEM network helper." >&2
  exit 1
fi
folder=$(mktemp -d .build/sandbox.XXXXXXXX)
app="$folder/Asaph Sandbox Test.app"
ditto "$src" "$app"
plutil -replace CFBundleIdentifier -string org.radianteternity.asaph.sandboxtest "$app/Contents/Info.plist"
plutil -replace CFBundleDisplayName -string 'Asaph Sandbox Test' "$app/Contents/Info.plist"
codesign --force --sign - --options runtime --entitlements Sandbox.entitlements "$app"
codesign --verify --deep --strict "$app"
codesign -d --xml --entitlements - "$app" > "$folder/verified.plist"
[[ "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.app-sandbox' "$folder/verified.plist")" == true ]]
echo "Local sandbox test build: $app"
