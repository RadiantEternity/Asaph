#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -eu
cd "$(dirname "$0")"
version=${1:?Supply a semantic version}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
old=$(plutil -extract CFBundleShortVersionString raw Info.plist)
build=$(plutil -extract CFBundleVersion raw Info.plist)
python3 - "$old" "$version" <<'PY'
from pathlib import Path
import sys
for name in ['BibleViewTests.swift','Desk.swift','Recovery.swift','README.md','CONTRIBUTING.md','RELEASE.md','Start Here.md']:
    path=Path(name)
    path.write_text(path.read_text().replace(sys.argv[1],sys.argv[2]))
PY
plutil -replace CFBundleShortVersionString -string "$version" Info.plist
plutil -replace CFBundleVersion -string "$((build+1))" Info.plist
