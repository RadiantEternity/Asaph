#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -eu
cd "$(dirname "$0")"
mkdir -p .build
"${PYTHON:-python3}" FeatureList.py icon
mkdir -p .build/Asaph.iconset
swift -module-cache-path .build/cache Icon.swift
cp .build/Asaph.iconset/icon_128x128@2x.png AsaphMark.png
cp .build/Asaph.iconset/icon_512x512@2x.png Asaph-Icon.png
iconutil -c icns .build/Asaph.iconset -o Asaph.icns
