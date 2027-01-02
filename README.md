<p align="center"><img src="AsaphMark.png" width="96" alt="Asaph"></p>
<h1 align="center">Asaph Alpha</h1>
<p align="center"><strong>Free, open-source presentation software for churches by Radiant Eternity.</strong><br>
macOS 14+ · Apple silicon and Intel · 1.1.8 Alpha · Build 122</p>

**[Download Asaph 1.1.8 Alpha for Mac · Build 122](https://github.com/RadiantEternity/Asaph/releases/download/v1.1.8-alpha.1/Asaph-1.1.8-Alpha-122-Mac.zip)** · [Pre-release notes, source and checksums](https://github.com/RadiantEternity/Asaph/releases/tag/v1.1.8-alpha.1)

**New in Build 122** · Mac display routes now recheck their destinations when switching Spaces. From Build 121, update using the Asaph menu. Earlier builds need a manual installation. Standard builds check for signed alpha updates when the booth is off air. Use **Asaph → Check for Updates…** to review and install between services. Disable background checks in the same menu. [Update guide](Start%20Here.md#update-asaph)

**Alpha testing only.** Rehearse off air with a copy of your library. Keep a working backup presentation system ready. This build has not been verified on Intel hardware or with a physical Monitor 3G.

[Report a bug](https://github.com/RadiantEternity/Asaph/issues/new?template=bug.yml) · [Browse known issues](https://github.com/RadiantEternity/Asaph/issues) · [Report a security issue privately](https://github.com/RadiantEternity/Asaph/security/advisories/new)

Choose **Help → Report a Bug on GitHub…** or use **About Asaph**. Sign in to GitHub, describe what happened and submit the form. Reports are public. Use sample slides and omit personal details, licensed lyrics and private files. Asaph sends no logs automatically.

<p align="center"><a href="Start%20Here.md">Get started</a> · <a href="Asaph%20Features.pdf">Feature guide</a> · <a href="CONTRIBUTING.md">Build and contribute</a> · <a href="RELEASE.md">Release notes</a></p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Asaph-Console.png">
  <img src="Asaph-Light.png" alt="Asaph showing the service playlist, six slides, a Program preview and the next cued lyric">
</picture>

Build a Sunday playlist, cue the next lyric and keep a motion background running across verses. Send full slides to the room, current and next lines to the stage, and lower thirds to your stream. One Mac can run the console without any external displays connected.

## Move to another Mac

Choose **File → Transfer Library** to export playlists, presentations, themes and media. Copy the entire dated folder. On the new Mac, import it off air and review the counts. **Back up and replace** saves the old library before replacing it. It does not merge libraries. Bring original XML Bibles and music tracks separately and configure outputs on the new Mac. [Transfer and recovery instructions](Start%20Here.md#move-to-another-mac)

## Service readiness and output recovery

Open **Check → Service readiness** before a service. Check the picture at each destination, rehearse the sound path and review any missing routes. Choose **?** for the booth guide. [See Build 122 changes](RELEASE.md).

## Output Memory

- Open **Outputs** to see the saved destinations. Build 117 startup routes carry over.
- After changing active routes, choose **Done** to save them or select **This session only**. Replacing a setup saves only active devices.
- If a device was disconnected at startup, reconnect it and choose **Restore saved outputs** off air. Clear Program, stop timers and tests, and exit Volunteer mode first. Matching feeds stay open. If assignments conflict, **Close all outputs** stops every feed before you restore.
- **Forget saved outputs** asks for confirmation. It leaves current feeds running and disables automatic startup.

## First launch in 1.1.8 Alpha

Build 122 opens the Output Setup Assistant for a new library. Choose **Set up later** to rehearse privately.

1. Choose **Three screens** for the console, room TVs and stream. Choose **Four screens** to add Stage. Two-screen and custom setups are also available.
2. Assign the connected displays and optional Blackmagic output while off air.
3. Check the feed labels on the physical screens, then save the routes for launch.

With an existing library, open **Help → Output Setup Assistant** after clearing Program. [Watch the assistant walkthrough](docs/setup/00-first-launch.mp4) or [choose your wiring plan](docs/setup/README.md).

## Upgrading from Build 116

Upgrading from [Build 116](https://github.com/RadiantEternity/Asaph/releases/tag/v1.1.2-alpha.2)? Back up your library and rehearse saved routes before going live.

- **Save your setup.** Assign displays once and choose **Save for launch**. Check each feed with a 10-second color-bar test before service.
- **Pick up where you left off.** Asaph reopens with the last slide cued for review and Program clear. Press ⌘S to save a separate checkpoint.
- **Show a video on both feeds.** Preview privately, then send a standalone clip to Audience and Stream. Motion behind lyrics stays on Audience.
- **Change a background.** Open **Theme**, choose a color, photo or motion clip and adjust dimming. The current slide stays live until the next take.

Read the [booth guide](Booth%20setup.md) for the 1080p30 example, Blackmagic driver requirements and manual fallback if startup times out.

## Try the alpha

Import your own XMLBIBLE translations, compare verses and choose a feed for each connected screen. See [Start Here](Start%20Here.md) for setup and limitations.

Unzip the Mac download, drag **Asaph.app** into **Applications** and check **About Asaph** for build 122. Developers can [build from source](CONTRIBUTING.md).

Back up `~/Library/Application Support/Asaph Community` before opening a new build. There are no paid features or subscriptions.

[Watch the setup videos and choose a wiring plan for your Mac](docs/setup/README.md) · [Printable booth checklist](docs/setup/Asaph-Three-Screen-Setup.pdf)

## Rehearse in a minute

1. Select **Amazing Grace** in the sample playlist and turn on **Cue first**.
2. Choose a verse to preview it. Press **Space** to take it to Program.
3. Press **Esc** to clear the screens. Open **Outputs** to assign your displays while the switcher is off air.

Choose **View → Appearance** to use Dark, Light or System. Compare [dark](Asaph-Console.png) and [light](Asaph-Light.png) consoles. Changing the console appearance keeps the slide artwork intact.

## Plan and present

| Task | Tools |
| --- | --- |
| Prepare a service | Weekly playlists, slide editing, [OnSong and ChordPro exports](OnSong%20to%20Asaph.md), supported ProPresenter slide text and PDF pages |
| Find a passage | Offline World English Bible, keyword search and verse ranges |
| Present a song | Manually import authorized SongSelect lyrics, cue slides and loop video behind the words |
| Control displays | Audience slides, stage cues, HDMI lower thirds and supported DeckLink hardware |
| Rehearse | Volunteer controls, countdowns, media checks and library backups |

**Stream** sends standalone video and lyric lower thirds to an extended display for a switcher or streaming software. It does not start an online broadcast. The optional Blackmagic ATEM status check requires a separate SDK. Rehearse on your equipment before a live service.

## Contribute

We welcome reproducible bug reports, documentation, accessibility improvements and code. Start with [Contributing](CONTRIBUTING.md). Use sample content in screenshots and follow [Security](SECURITY.md) for sensitive reports.

Asaph’s original code is licensed under [GPL-3.0-only](LICENSE). See [third-party credits](THIRD_PARTY.md) for bundled materials.

---

Developed by [Radiant Eternity](https://www.radianteternity.org/), a 501(c)(3) nonprofit.
