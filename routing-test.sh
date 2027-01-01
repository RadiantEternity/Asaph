#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -eu
cd "$(dirname "$0")"
swiftc -swift-version 6 -strict-concurrency=complete -warn-concurrency -warnings-as-errors -sdk "$(bash mac-sdk.sh)" -target arm64-apple-macos14.0 -module-cache-path .build/cache -import-objc-header Monitor.h -lc++ .build/tv-arm64.o .build/dispatch-arm64.o TV.swift BoothGuide.swift Setup.swift Import.swift Bible.swift BibleXML.swift ScriptureUI.swift Playlists.swift SetUI.swift Studio.swift Desk.swift Layers.swift Service.swift Recovery.swift Transfer.swift Media.swift -D ASAPH_TESTS Asaph.swift RoutingTests.swift -o .build/routingtest
codesign --force --options runtime --sign - --entitlements DeckLink.entitlements .build/routingtest
.build/routingtest
