# Asaph 1.1.2 Alpha · Build 116 source update

Build 114 remains the published Mac pre-release. Build 116 adds these features for rehearsal on macOS 14 or later.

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
