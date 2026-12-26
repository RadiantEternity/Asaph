# Asaph booth guide · Build 119

Quit other copies before opening Asaph. Back up your library and media first.

[Watch the setup videos and choose a wiring plan for your Mac](https://github.com/RadiantEternity/Asaph/tree/main/docs/setup) · [Printable booth checklist](https://github.com/RadiantEternity/Asaph/blob/main/docs/setup/Asaph-Three-Screen-Setup.pdf)

## Sending a video to both feeds

1. In **Media**, select the clip. **Preview** plays it privately. **Show** sends it to both outputs. Taking a standalone video slide does the same. Clips start muted and loop by default.
2. On the other Mac, check the Asaph input in ATEM multiview. For a full-color video, bypass the lyrics luma key and take the Asaph input as the full picture when ready. Using a luma key on video can make dark areas transparent.
3. Before returning to lyrics, switch back to the camera, take a lyric slide and re-enable the lyrics key. Asaph leaves the switcher controls to the operator.

**Stream · Text + video** replaces the old Stream label. Existing saved routes still work. Standalone videos fit the full frame without cropping. A different aspect ratio can leave black bars. The Stream layer controls both lyrics and standalone video. Hiding the background and standalone video layer also hides clips on both feeds. Motion behind lyrics remains Audience-only. Still images and PDFs retain their previous behavior. Audio routing is unchanged.

## Changing the background

Select a song or text presentation and click **Theme** beside **Edit**. Choose Dusk, Ocean, Ember or Black, or select a photo or movie from the media thumbnails. **Import** adds files to the media bin. Use **Dim** to improve contrast. The preview uses a still frame for motion.

Choose **Apply** to save the presentation across playlists. The current Program picture holds until you take a slide. **Cancel** discards the draft. Standalone media, PDF slides and Volunteer mode have no Theme button.

## Opening the console

Connect both devices before opening Asaph. Standard builds start with Program clear and no routes until you save them. Choose **Outputs**, assign each screen and select **Save for launch**. If startup times out, reconnect the devices and try **Restore saved outputs**. Rehearse off air and confirm every feed before going live.

With Program clear and timers stopped, choose **Test all outputs**. Color bars go to every active output for 10 seconds. Check the actual screens and switcher input. A driver receipt only confirms the handoff to the driver.

This example uses the optional local preset for an M1 Mac mini.

| Device | Feed | Video mode |
| --- | --- | --- |
| BMD HDMI on the USB-C adapter | Stream · Text + video | Extended display, 1920 × 1080 at 30 Hz |
| UltraStudio Monitor 3G | Audience | 1080p30 |

Check **Outputs** for two active feeds. Asaph checks the Mac display mode before opening the window. If macOS changes it, select BMD HDMI in System Settings → Displays, restore 1920 × 1080 at 30 Hz, then reopen the route. Changing this mode previously dropped the HDMI connection until the adapter was reconnected. The ATEM luma key remains on the other Mac.

**Save for launch** replaces any previous assignments with the active routes and records hardware identifiers when available. **Forget saved outputs** disables automatic startup. **Close all outputs** only affects the current session. After changing routes, choose **Done** and either save the new setup or select **This session only** to keep the previous startup routes. If a device is missing, avoid replacing the saved setup.

**Restore saved outputs** retries missing feeds without interrupting matching routes. Stay off air, clear Program, stop timers and tests, and exit Volunteer mode. Reconnect devices and check their video modes. If current assignments conflict with the saved ones, use **Close all outputs** first. This stops all active feeds. If a device is still busy or ambiguous, check it manually. Verify each destination with color bars before service.

## Service readiness and live controls

- **Check → Service readiness** shows playlist files, routing issues, hidden layers and timers. Confirm the actual picture, sound and backup in the room. The manual checklist resets when closed.
- **Program** shows a status button for the selected feed. Click it for all destinations. **Check outputs** flags a problem even when another feed is selected. A visible Mac window or a driver receipt cannot verify a physical screen.
- **Outputs** explains what blocks recovery. Reconnect devices off air, restore missing feeds and verify the labeled bars. Review the exact additions and removals before replacing saved routes. If a route changes during review, review it again.
- **Live now** marks actions that bypass Cue first. The Previous arrow goes live immediately. Use the left arrow key in Cue first mode to cue privately.
- **Volunteer mode** keeps presentation controls available and makes routing read-only. Exit it for setup, recovery or closing output windows. Clear all screens is still available.
- **?** in the console opens the booth guide for presenting, black screens and recovery. **Check → Library recovery** holds snapshots, restore and export. Console checkpoints remain under File.

## Recovering a service

The console automatically saves your place every half second when it changes and again when the console closes. On reopening, the last queued or selected Program slide is cued for review. Check the title, then press Space to take it. Media playback, timers and live Program stay stopped.

Choose **File → Save State** (⌘S) to keep a separate checkpoint. **File → Restore Saved State** recalls it when Program is clear. This saves playlist and deck selection, slide position, Cue First, preview, library browsing and media panel selections and searches. It references the current library. It cannot recover deleted content, unsaved edits or an exact video playhead. Use **Check** for library backups.

## Rebuilding

From the source directory run `ASAPH_BOOTH_LOCAL=1 bash build.sh`. The new bundle is Release-1.1.2/Asaph.app. A standard build without this flag uses only explicitly saved routes. The DeckLink entitlement applies to both builds and permits loading third-party libraries in the Asaph process. Hardened runtime stays enabled. Use only trusted frameworks. The package script verifies both architectures. Public distribution still requires the maintainer’s Developer ID and notarization.
