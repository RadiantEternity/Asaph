# SPDX-License-Identifier: GPL-3.0-only
import plistlib
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

feed, archive = map(Path, sys.argv[1:])
info = plistlib.loads(Path('Info.plist').read_bytes())
ns = '{http://www.andymatuschak.org/xml-namespaces/sparkle}'
version, build = info['CFBundleShortVersionString'], info['CFBundleVersion']
name = f'Asaph-{version}-Alpha-{build}-Mac.zip'
url = f'https://github.com/RadiantEternity/Asaph/releases/download/v{version}-alpha.2/{name}'
channel = ET.parse(feed).find('channel')
item, = channel.findall('item')
asset, = item.findall('enclosure')
if not (channel.findtext(ns+'bundleIdentifier') == info['CFBundleIdentifier']
        and item.findtext(ns+'version') == build
        and item.findtext(ns+'shortVersionString') == version
        and asset.get('url') == url and archive.name == name
        and asset.get('length') == str(archive.stat().st_size)
        and asset.get(ns+'edSignature')):
    sys.exit('Wrong update identity, build, URL, length or missing signature')
