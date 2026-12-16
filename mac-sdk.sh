#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -eu
default=$(xcrun --sdk macosx --show-sdk-path)
# Some standalone command line tool installs lack the newest SwiftUI macro plugin.
fallback="$(dirname "$default")/MacOSX26.5.sdk"
if [[ "$default" == /Library/Developer/CommandLineTools/* && -d "$fallback" ]]; then
  default="$fallback"
fi
printf '%s\n' "${ASAPH_SDK:-$default}"
