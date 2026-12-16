# Asaph 1.1.1 · Build 112

Free, open-source presentation software for macOS 14 and later. Developed by [Radiant Eternity](https://www.radianteternity.org/).

## Download

Choose **Asaph-1.1.1-Mac.zip** for Apple silicon or Intel. Extract the ZIP, drag **Asaph.app** to **Applications**, then open the sample playlist with outputs off. The application is signed by Radiant Eternity and notarized by Apple.

The archive includes a volunteer guide, sample motion background, OnSong instructions and license notices. **Asaph-1.1.1-Source.zip** contains the corresponding source and build instructions.

## First rehearsal

- Prepare a playlist from OnSong charts, PDF pages or supported ProPresenter 7 slide text. Check imported words and order before presenting. SongSelect import uses authorized lyric files or pasted text.
- Cue lyrics privately, press Space to present and press Escape to clear. Try a looping background and an offline Bible passage.
- Assign Audience, Stage and Stream separately. Stream supplies lower thirds for a switcher or streaming software. Start the online broadcast separately.

## Improvements

- The app and tests now compile in Swift 6 mode with complete concurrency checking and warnings treated as errors. Operator controls, playback state and timers run on the main actor. The video queue handles output frames separately.
- Presentation imports run in the background. You can keep presenting and switch playlists while a PDF converts. Imported decks go to the original playlist if it still exists.
- Photo, text, chart and PDF imports check file size before loading and enforce read limits. Use unlocked PDFs up to 128 MB and 150 pages. Converted image data is capped at 256 MB per document.
- Export with media includes the catalog, indexed media, referenced slide assets and available posters. Unrelated files in the media folder are skipped. Missing referenced files stop the export. Keep an independent copy before upgrading.
- Clean builds use an explicit resource list and hardened runtime. Public packaging checks Apple signing and notarization. The shared workflow runs with read-only repository permission.

## Before a service

Back up the Asaph Community library and quit older builds before updating. The standard build uses the existing library. Keep macOS security protections enabled.

Intel hardware and physical Monitor 3G output have not been verified for this build. Rehearse on the actual booth Mac. Verify Stream lower thirds and TV output before going live. The standard app has no ATEM network helper. Use HDMI for Stream and the installed Desktop Video driver for Monitor 3G.

See the [guide](Start%20Here.md) and [third-party notices](THIRD_PARTY.md). Original code is licensed under GPL-3.0-only.
