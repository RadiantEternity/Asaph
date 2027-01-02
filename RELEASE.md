# Asaph 1.1.8 Alpha · Build 122

When switching macOS Spaces with the console full screen, Asaph rechecks Mac display routes and brings valid output windows forward. Routes that no longer match a safe destination close. Blackmagic output uses a separate path.

From Build 121, go off air, clear Program, stop audio and timers, close outputs and panels and leave Volunteer mode. Choose **Asaph → Check for Updates…**. Confirm Build 122 in About Asaph after relaunch. Older builds require the Mac ZIP.

Test before a service. Show a sample Audience slide on an extended display, put the console in full screen, switch desktops and return. Verify the audience picture throughout. Physical multi-display testing remains outstanding.

# Asaph 1.1.7 Alpha · Build 121

Standard Mac builds now check for signed alpha releases while off air. Click **Update available…** or choose **Asaph → Check for Updates…** to review an update and choose when to install. Build 120 and earlier require one manual upgrade.

# Asaph 1.1.6 Alpha · Build 120

## Move to another Mac

1. On the original Mac, choose **File → Transfer Library → Export library and media**. Build 119 users can use **Check → Library recovery → Export with media**. Resolve missing files first.
2. Copy the entire dated folder to the new Mac. Wait for cloud downloads to finish. Keep the folder private because it may contain licensed material. Leave enough space for incoming media and a backup of the destination.
3. On the destination running Build 120, go off air. Clear Program, stop audio and timers, close outputs and leave Volunteer mode. Choose **File → Transfer Library → Import library** and select the folder itself. You can also open **Check → Transfer library**.
4. Review the counts and service name. **Back up and replace** saves a copy of this Mac’s existing library and replaces its presentations, playlists, looks and media catalog. The two libraries stay separate. Keep Asaph open until it reports success. To undo, choose **Show previous libraries** and import the appropriate dated folder.
5. Review **Check → Service readiness**, verify the service order and play a sample clip. Assign displays on this Mac, test each actual screen and confirm audio before going live.

New folders include checksums for the saved library, catalog, referenced files and posters. Older exports lack these checksums. Use trusted folders only. An unreadable library, missing media or a failed backup can block replacement. Repair the local library first. Original XML Bibles, separate service music, console checkpoints, prior snapshots and Mac settings including output routes stay on the original Mac. Bring the original XML and music files separately. Saved Scripture slides travel with the service.

# Asaph 1.1.5 Alpha · Build 119

## Service readiness and live controls

- **Check → Service readiness** shows playlist files, routing issues, hidden layers and timers. Confirm the actual picture, sound and backup in the room. The manual checklist resets when closed.
- **Program** shows a status button for the selected feed. Click it for all destinations. **Check outputs** flags a problem even when another feed is selected. A visible Mac window or a driver receipt cannot verify a physical screen.
- **Outputs** explains what blocks recovery. Reconnect devices off air, restore missing feeds and verify the labeled bars. Review the exact additions and removals before replacing saved routes. If a route changes during review, review it again.
- **Live now** marks actions that bypass Cue first. The Previous arrow goes live immediately. Use the left arrow key in Cue first mode to cue privately.
- **Volunteer mode** keeps presentation controls available and makes routing read-only. Exit it for setup, recovery or closing output windows. Clear all screens is still available.
- **?** in the console opens the booth guide for presenting, black screens and recovery. **Check → Library recovery** holds snapshots, restore and export. Console checkpoints remain under File.

Rehearse off air with a backup. Physical Blackmagic and Intel testing is outstanding.

# Asaph 1.1.4 Alpha · Build 118

## Output Memory

- Open **Outputs** to see the saved destinations. Build 117 startup routes carry over.
- After changing active routes, choose **Done** to save them or select **This session only**. Replacing a setup saves only active devices.
- If a device was disconnected at startup, reconnect it and choose **Restore saved outputs** off air. Clear Program, stop timers and tests, and exit Volunteer mode first. Matching feeds stay open. If assignments conflict, **Close all outputs** stops every feed before you restore.
- **Forget saved outputs** asks for confirmation. It leaves current feeds running and disables automatic startup.

Back up your library, rehearse off air and keep a backup system ready. Physical Blackmagic and Intel testing is still needed.

# Asaph 1.1.3 Alpha · Build 117

- First-launch setup counts the console separately from connected destinations. Existing libraries retain their startup behavior.
- Choose a layout, assign feeds off air and test each screen with labeled color bars before saving.
- Open **Help → Setup videos and guide** for four offline videos and the printable checklist. [Training and wiring diagrams](https://github.com/RadiantEternity/Asaph/tree/main/docs/setup) are also on GitHub.

Signed by Radiant Eternity and notarized by Apple for macOS 14 or later. Back up your library and rehearse off air. Build 117 needs physical Blackmagic and Intel testing.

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
