#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -eu
cd "$(dirname "$0")"
mkdir -p .build
py="${PYTHON:-python3}"
"$py" FeatureList.py
pdftoppm -png -singlefile -scale-to 2400 "Asaph Features.pdf" "Asaph-Features"
pdftoppm -png -scale-to 900 "Asaph Features.pdf" .build/feature
