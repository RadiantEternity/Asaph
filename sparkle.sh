#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build/sparkle
cd .build/sparkle
version=2.11.2
digest=5bf1bedbee125ed4de7fa2499969976ba5bd8e2a5bd0c2e3a6ad8757178ac528
if [[ ! -f lib.tar.xz ]]; then
  tmp=$(mktemp download.XXXXXXXX)
  curl -fLsS --proto '=https' --retry 2 "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz" -o "$tmp"
  echo "$digest  $tmp" | shasum -a 256 -c -
  mv "$tmp" lib.tar.xz
fi
echo "$digest  lib.tar.xz" | shasum -a 256 -c -
tar xf lib.tar.xz
