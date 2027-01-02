#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
# Run only from the verified public packaging path. Do not push until the ZIP is public.
set -euo pipefail
cd "$(dirname "$0")"
id=org.radianteternity.asaph
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
build=$(plutil -extract CFBundleVersion raw Info.plist)
tag="v$version-alpha.1"
asset="Asaph-$version-Alpha-$build-Mac.zip"
stage=$(mktemp -d .build/feed.XXXXXXXX)
tools=.build/sparkle/bin
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$build" =~ ^[0-9]+$ ]]
[[ "$("$tools/generate_keys" --account "$id" -p)" == "$(plutil -extract SUPublicEDKey raw Info.plist)" ]]
cp "Asaph-$version-Mac.zip" "$stage/$asset"
ditto -x -k "$stage/$asset" "$stage/contents"
app="$stage/contents/Asaph.app"
cmp Info.plist "$app/Contents/Info.plist"
test -f "$app/Contents/Frameworks/Sparkle.framework/Sparkle"
codesign --verify --strict --deep --check-notarization "$app"
codesign --verify --strict -R='identifier "org.radianteternity.asaph" and anchor apple generic and certificate leaf[subject.OU] = "7674N8TR9H" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app"
xcrun stapler validate "$app"
mkdir "$stage/files"
mv "$stage/$asset" "$stage/files/"
"$tools/generate_appcast" --account "$id" --maximum-deltas 0 \
    --download-url-prefix "https://github.com/RadiantEternity/Asaph/releases/download/$tag/" "$stage/files"
feed="$stage/files/asaph-alpha.xml"
"$tools/sign_update" --account "$id" --verify "$feed"
python3 check-feed.py "$feed" "$stage/files/$asset"
cp "$feed" docs/asaph-alpha.xml
echo "Upload $asset under $tag before pushing docs/asaph-alpha.xml to main."
