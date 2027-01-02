#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
cd "$(dirname "$0")"
v=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
app="Release-$v/Asaph.app"
case "${1:---public}" in
  --preview) archive="Asaph-$v-Preview-Mac.zip"; public=0 ;;
  --public) archive="Asaph-$v-Mac.zip"; public=1 ;;
  *) echo "Usage: bash package.sh [--public|--preview]" >&2; exit 2 ;;
esac

verify() {
  local bundle="$1" binary="$1/Contents/MacOS/Asaph" details
  codesign --verify --deep --strict "$bundle"
  cmp Info.plist "$bundle/Contents/Info.plist"
  local archs arch
  archs=" $(lipo -archs "$binary") "
  [[ "$archs" == *" arm64 "* && "$archs" == *" x86_64 "* ]] || exit 1
  for arch in arm64 x86_64; do
    details=$(codesign -d --arch "$arch" --verbose=4 "$bundle" 2>&1)
    [[ "$details" == *"runtime)"* || "$details" == *"runtime,"* ]] || { echo "Missing hardened runtime" >&2; exit 1; }
    local entitlements
    entitlements=$(mktemp "${TMPDIR:-/tmp}/asaph-entitlements.XXXXXXXX")
    if ! codesign -d --arch "$arch" --entitlements - --xml "$bundle" > "$entitlements" ||
       [[ "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.cs.disable-library-validation' "$entitlements" 2>/dev/null)" != true ]]; then
      rm -f "$entitlements"
      echo "Missing DeckLink library validation exception for $arch" >&2
      exit 1
    fi
    rm -f "$entitlements"
  done
  if ((public)); then
    if [[ "$details" != *"Authority=Developer ID Application:"* ]]; then
      echo "Public package blocked. Developer ID Application signing required." >&2
      exit 1
    fi
    [[ "${ASAPH_TEAM_ID:-}" =~ ^[A-Z0-9]{10}$ ]] || { echo "Set ASAPH_TEAM_ID for Radiant Eternity" >&2; exit 1; }
    codesign --verify --strict -R="identifier \"org.radianteternity.asaph\" and anchor apple generic and certificate leaf[subject.OU] = \"$ASAPH_TEAM_ID\" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists" "$bundle"
    xcrun stapler validate "$bundle"
    syspolicy_check distribution "$bundle"
  fi
}

verify "$app"
mkdir -p .build
stage=$(mktemp -d .build/package.XXXXXXXX)
ditto -c -k --keepParent "$app" "$stage/package.zip"
for doc in RELEASE.md THIRD_PARTY.md LICENSE 'Asaph Features.pdf' Asaph-Features.png 'Evening Tide.mp4' 'Start Here.md' 'Booth setup.md' 'OnSong to Asaph.md' 'Blackmagic SDK Notice.txt' Scripture/Sources.txt Scripture/WEB-source.htm; do
  [[ -f "$doc" && ! -L "$doc" ]] || exit 1
  /usr/bin/zip -q "$stage/package.zip" "$doc"
done
unzip -tq "$stage/package.zip"
ditto -x -k "$stage/package.zip" "$stage/verify"
verify "$stage/verify/Asaph.app"
mv "$stage/package.zip" "$archive"
shasum -a 256 "$archive"
if ((public)); then
  bash update-feed.sh
fi
