#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -eu
cd "$(dirname "$0")"
sdk="${ATEM_SDK:-}"
flags=()
updates=0
if [[ -z "$sdk" && "${ASAPH_BOOTH_LOCAL:-0}" != 1 ]]; then
  bash sparkle.sh
  updates=1
  flags+=(-D ASAPH_UPDATES -F .build/sparkle -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks Updates.swift)
fi
if [[ "${ASAPH_BOOTH_LOCAL:-0}" == 1 ]]; then flags+=(-D BOOTH_LOCAL); fi
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
release="Release-$version"
mkdir -p .build "$release"
stage=$(mktemp -d .build/product.XXXXXXXX)
app="$stage/Asaph.app"
bin="$app/Contents/MacOS"
mkdir -p "$bin" .build
mkdir -p "$app/Contents/Resources"
cp LICENSE "$app/Contents/Resources/LICENSE.txt"
for asset in docs/setup/{00-first-launch.mp4,01-m1-mini.mp4,02-native-displays.mp4,03-rehearsal.mp4,Asaph-Three-Screen-Setup.pdf} THIRD_PARTY.md "Blackmagic SDK Notice.txt" AsaphMark.png Asaph.icns "Asaph Features.pdf" Scripture/{Bible.sqlite,Sources.txt,WEB-source.htm}; do
  [[ -f "$asset" && ! -L "$asset" ]] || { echo "Invalid resource $asset" >&2; exit 1; }
  cp "$asset" "$app/Contents/Resources/"
done
cp Info.plist "$app/Contents/"
if [[ "${ASAPH_BOOTH_LOCAL:-0}" == 1 ]]; then
  plutil -replace CFBundleDisplayName -string "Asaph Booth" "$app/Contents/Info.plist"
fi
for arch in arm64 x86_64; do
  target="$arch-apple-macos14.0"
  if [[ -n "$sdk" ]]; then
    clang++ -std=c++17 -target "$target" -I"$sdk" ATEM.cpp "$sdk/BMDSwitcherAPIDispatch.cpp" -framework CoreFoundation -o "$stage/atem-$arch"
  fi
  clang++ -O2 -std=c++17 -target "$target" -ISDK -c Monitor.cpp -o ".build/tv-$arch.o"
  clang++ -O2 -std=c++17 -target "$target" -ISDK -c SDK/DeckLinkAPIDispatch.cpp -o ".build/dispatch-$arch.o"
  swiftc ${flags[@]+"${flags[@]}"} -swift-version 6 -strict-concurrency=complete -warn-concurrency -warnings-as-errors -import-objc-header Monitor.h -lc++ ".build/tv-$arch.o" ".build/dispatch-$arch.o" TV.swift BoothGuide.swift Setup.swift -sdk "$(bash mac-sdk.sh)" -target "$target" -module-cache-path .build/cache Import.swift Bible.swift BibleXML.swift ScriptureUI.swift Playlists.swift SetUI.swift Studio.swift Desk.swift Layers.swift Service.swift Recovery.swift Transfer.swift Media.swift Asaph.swift -o "$stage/$arch"
done
if [[ -n "$sdk" ]]; then
  lipo -create "$stage/atem-arm64" "$stage/atem-x86_64" -output "$bin/ATEM"
fi
lipo -create "$stage/arm64" "$stage/x86_64" -output "$bin/Asaph"
# Leave all distribution credentials outside the repository.
identity="${ASAPH_SIGN_IDENTITY:--}"
sign=(--force --options runtime --sign "$identity")
if [[ "$identity" != - ]]; then sign+=(--timestamp); fi
if ((updates)); then
  framework="$app/Contents/Frameworks/Sparkle.framework"
  mkdir -p "$app/Contents/Frameworks"
  ditto .build/sparkle/Sparkle.framework "$framework"
  cp .build/sparkle/LICENSE "$app/Contents/Resources/Sparkle-License.txt"
  for component in XPCServices/Downloader.xpc XPCServices/Installer.xpc Autoupdate Updater.app; do
    codesign "${sign[@]}" --preserve-metadata=entitlements "$framework/Versions/B/$component"
  done
  codesign "${sign[@]}" "$framework"
fi
if [[ -f "$bin/ATEM" ]]; then codesign "${sign[@]}" "$bin/ATEM"; fi
codesign "${sign[@]}" --entitlements DeckLink.entitlements "$app"
codesign --verify --deep --strict "$app"
# Preserve the previous build and never sign a directory of stale resources.
if [[ -e "$release/Asaph.app" ]]; then mv "$release/Asaph.app" "$stage/previous.app"; fi
mv "$app" "$release/Asaph.app"
