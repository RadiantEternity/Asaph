#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -eu
cd "$(dirname "$0")"
mkdir -p .build
swiftc -swift-version 6 -strict-concurrency=complete -warn-concurrency -warnings-as-errors -framework AppKit -module-cache-path .build/cache Import.swift Tests.swift -o .build/test
.build/test
clang++ -std=c++17 -ISDK TVTests.cpp Monitor.cpp SDK/DeckLinkAPIDispatch.cpp -framework CoreFoundation -o .build/tvtest
.build/tvtest
mkdir -p .build/fixtures
printf 'Song One\nWriter\n\nChorus:\n[G]Sing\n' > '.build/fixtures/01 - Song One.onsong'
printf '{title: Gather}\n{start_of_chorus}\nC   G   Am\n[C]Let us [Am]sing\nTogether\n' > '.build/fixtures/02 - Gather.cho'
cp '.build/fixtures/01 - Song One.onsong' '.build/fixtures/10 - Reprise.onsong'
zip -jq .build/set.zip .build/fixtures/*
swiftc -swift-version 6 -strict-concurrency=complete -warn-concurrency -warnings-as-errors -framework AppKit -module-cache-path .build/cache Import.swift Playlists.swift SetTests.swift -o .build/settests
.build/settests "$@"
swiftc -swift-version 6 -strict-concurrency=complete -warn-concurrency -warnings-as-errors -framework AppKit -module-cache-path .build/cache Import.swift Bible.swift BibleXML.swift BibleTests.swift -o .build/bibletest
.build/bibletest Scripture/Bible.sqlite
