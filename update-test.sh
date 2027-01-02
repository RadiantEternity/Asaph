#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
# Isolated signing rehearsal. Never read release credentials or publish this feed.
set -euo pipefail
cd "$(dirname "$0")"
dir=$(mktemp -d .build/checkfeed.XXXXXXXX)
mkdir "$dir/files"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
build=$(plutil -extract CFBundleVersion raw Info.plist)
tools=.build/sparkle/bin
cat > "$dir/key.swift" <<'SWIFT'
import CryptoKit
import Foundation
let key = Curve25519.Signing.PrivateKey()
print(key.publicKey.rawRepresentation.base64EncodedString())
try Data(key.rawRepresentation.base64EncodedString().utf8).write(to: URL(fileURLWithPath:CommandLine.arguments[1]))
SWIFT
pub=$(swift -module-cache-path .build/cache "$dir/key.swift" "$dir/test-key")
ditto "Release-$version/Asaph.app" "$dir/Asaph.app"
plutil -replace SUPublicEDKey -string "$pub" "$dir/Asaph.app/Contents/Info.plist"
codesign --force --sign - "$dir/Asaph.app"
asset="$dir/files/Asaph-$version-Alpha-$build-Mac.zip"
ditto -c -k --keepParent "$dir/Asaph.app" "$asset"
"$tools/generate_appcast" --ed-key-file "$dir/test-key" --maximum-deltas 0 --download-url-prefix "https://github.com/RadiantEternity/Asaph/releases/download/v$version-alpha.2/" "$dir/files"
feed="$dir/files/asaph-alpha.xml"
"$tools/sign_update" --ed-key-file "$dir/test-key" --verify "$feed"
python3 check-feed.py "$feed" "$asset"
signature=$(python3 -c 'import xml.etree.ElementTree as E,sys;print(E.parse(sys.argv[1]).find(".//enclosure").attrib["{http://www.andymatuschak.org/xml-namespaces/sparkle}edSignature"])' "$feed")
"$tools/sign_update" --ed-key-file "$dir/test-key" --verify "$asset" "$signature"
sed 's|github.com|example.com|' "$feed" > "$dir/changed.xml"
if "$tools/sign_update" --ed-key-file "$dir/test-key" --verify "$dir/changed.xml" 2>/dev/null; then exit 1; fi
printf x >> "$asset"
if "$tools/sign_update" --ed-key-file "$dir/test-key" --verify "$asset" "$signature" 2>/dev/null; then exit 1; fi
echo 'Signed feed and archive verified. Modified feed and archive rejected.'
