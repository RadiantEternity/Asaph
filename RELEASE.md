# Asaph 1.1.3 Alpha · Build 117 · Source preview

- First-launch setup counts the console separately from connected destinations. Existing libraries retain their startup behavior.
- Choose a layout, assign feeds off air and test each screen with labeled color bars before saving.
- Open **Help → Setup videos and guide** for four offline videos and the printable checklist. [Training and wiring diagrams](https://github.com/RadiantEternity/Asaph/tree/main/docs/setup) are also on GitHub.

The published 1.1.2 Alpha Build 116 download does not include this assistant. Test the new build on your physical displays before relying on it.

# Asaph 1.1.2 Alpha · Build 116

Build 116 adds these features for rehearsal on macOS 14 or later.

- Save output routes by device and video mode. Test active destinations with color bars and check whether macOS shows the window or the Blackmagic driver accepts a frame.
- Load the separately signed DeckLink framework with a hardened runtime entitlement. See [Security](SECURITY.md) before building.
- Resume a service with the previous slide cued. Save or restore a separate checkpoint from File.
- Preview clips privately with the native Mac player. Standalone clips play on Audience and Stream. Bypass the switcher luma key for full-color playback.
- Choose a theme, photo or motion background and adjust dimming without changing the current Program frame.

## Field testing

The booth reported working TVs and switcher video at 1080p30 on Build 115. Build 116 still needs physical output and Intel testing. Automatic routing timed out once during booth testing. If needed, reassign the outputs manually with Program clear. See the [booth guide](Booth%20setup.md).

## Earlier in 1.1.2

- Import personal XMLBIBLE translations, search offline and compare matching verses. Only WEB is bundled.
- Name each detected destination and choose Off, Audience, Stage or Stream. macOS display detection and Blackmagic playback discovery run separately.
- Select one compatible Blackmagic output and tune its 1080p rate if needed.

See the [setup guide](Start%20Here.md) for limitations. [Report a bug](https://github.com/RadiantEternity/Asaph/issues/new?template=bug.yml) using sample slides. Do not attach licensed Bible files.
