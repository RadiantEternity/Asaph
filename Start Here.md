# Asaph 1.1.7 Alpha for Mac

## Update Asaph

Install the first updater-enabled release manually in Applications. Standard builds check GitHub quietly when first eligible each launch and about once a day while running. Turn off **Asaph → Check for Updates Automatically** for an offline booth. An internet connection is only needed for checking and downloading updates.

Between services, back up your library. Leave Volunteer mode, clear Program, stop audio and timers, close outputs and panels, and finish any imports or edits. Resolve save errors. Click **Update available…** in the footer or **Asaph → Check for Updates…**. Choose whether to install and relaunch, or dismiss the offer. After updating, verify the build in About Asaph and rehearse before going live.

If a check fails, keep using the installed version. Retry later or download the official Mac ZIP from GitHub. Never override a signature warning.

**Alpha testing only.** Rehearse off air with a copy of your library. Keep a working backup presentation system ready. This build has not been verified on Intel hardware or with a physical Monitor 3G.

[Report a bug](https://github.com/RadiantEternity/Asaph/issues/new?template=bug.yml) · [Browse known issues](https://github.com/RadiantEternity/Asaph/issues) · [Report a security issue privately](https://github.com/RadiantEternity/Asaph/security/advisories/new)

Choose **Help → Report a Bug on GitHub…** or use **About Asaph**. Sign in to GitHub, describe what happened and submit the form. Reports are public. Use sample slides and omit personal details, licensed lyrics and private files. Asaph sends no logs automatically.

## Getting started on macOS 14 or later

Quit older builds and back up `~/Library/Application Support/Asaph Community`. Unzip the Mac download, drag **Asaph.app** into **Applications**, open it and verify the build number in **About Asaph**. The earlier Build 114 download lacks saved routes, session recovery, Theme and standalone Stream video. Keep **Evening Tide.mp4** for the motion background exercise.

A new library starts with sample content. Existing Asaph Community libraries reopen automatically. Saved routes can reopen at launch. See the [booth guide](Booth%20setup.md). Keep a backup presentation system available during rehearsal.

Choose View → Appearance for Dark, Light or System. Changing the console appearance keeps your slides in their original colors. Choose Asaph → About Asaph for the version, website and license.

## Service readiness and live controls

- **Check → Service readiness** shows playlist files, routing issues, hidden layers and timers. Confirm the actual picture, sound and backup in the room. The manual checklist resets when closed.
- **Program** shows a status button for the selected feed. Click it for all destinations. **Check outputs** flags a problem even when another feed is selected. A visible Mac window or a driver receipt cannot verify a physical screen.
- **Outputs** explains what blocks recovery. Reconnect devices off air, restore missing feeds and verify the labeled bars. Review the exact additions and removals before replacing saved routes. If a route changes during review, review it again.
- **Live now** marks actions that bypass Cue first. The Previous arrow goes live immediately. Use the left arrow key in Cue first mode to cue privately.
- **Volunteer mode** keeps presentation controls available and makes routing read-only. Exit it for setup, recovery or closing output windows. Clear all screens is still available.
- **?** in the console opens the booth guide for presenting, black screens and recovery. **Check → Library recovery** holds snapshots, restore and export. Console checkpoints remain under File.

## Move to another Mac

1. On the original Mac, choose **File → Transfer Library → Export library and media**. Build 119 users can use **Check → Library recovery → Export with media**. Resolve missing files first.
2. Copy the entire dated folder to the new Mac. Wait for cloud downloads to finish. Keep the folder private because it may contain licensed material. Leave enough space for incoming media and a backup of the destination.
3. On the destination running Build 120 or later, go off air. Clear Program, stop audio and timers, close outputs and leave Volunteer mode. Choose **File → Transfer Library → Import library** and select the folder itself. You can also open **Check → Transfer library**.
4. Review the counts and service name. **Back up and replace** saves a copy of this Mac’s existing library and replaces its presentations, playlists, looks and media catalog. The two libraries stay separate. Keep Asaph open until it reports success. To undo, choose **Show previous libraries** and import the appropriate dated folder.
5. Review **Check → Service readiness**, verify the service order and play a sample clip. Assign displays on this Mac, test each actual screen and confirm audio before going live.

New folders include checksums for the saved library, catalog, referenced files and posters. Older exports lack these checksums. Use trusted folders only. An unreadable library, missing media or a failed backup can block replacement. Repair the local library first. Original XML Bibles, separate service music, console checkpoints, prior snapshots and Mac settings including output routes stay on the original Mac. Bring the original XML and music files separately. Saved Scripture slides travel with the service.

## Output Memory

- Open **Outputs** to see the saved destinations. Build 117 startup routes carry over.
- After changing active routes, choose **Done** to save them or select **This session only**. Replacing a setup saves only active devices.
- If a device was disconnected at startup, reconnect it and choose **Restore saved outputs** off air. Clear Program, stop timers and tests, and exit Volunteer mode first. Matching feeds stay open. If assignments conflict, **Close all outputs** stops every feed before you restore.
- **Forget saved outputs** asks for confirmation. It leaves current feeds running and disables automatic startup.

## First launch · Build 121

Asaph starts **Output setup** for a fresh library. Choose **Set up later** for private rehearsal. Existing operators can press Esc to clear Program, leave Volunteer mode and open **Help → Output Setup Assistant**. Stay off air. Assignments take effect immediately. Check each name over the test bars, correct any swapped feeds, then confirm and save. Open **Help → Setup videos and guide** for offline training.

## The console

Choose Help → Asaph Features for the illustrated overview and feature list. The left pane selects a service item. The middle pane shows its slides. The right pane shows Program and what comes next. Switch between Audience, Stream and Stage to check each feed privately. Media opens the bottom drawer. The layout menu beside Edit switches between large slides, small slides and a text list.

By default, clicking a slide puts it into Program. Turn on Cue first to preview a slide in amber before committing. Clicking a slide or using the arrow keys then changes the cue. Choose Take slide or press Space to send it. Without a pending cue, Space advances normally. A change of presentation cancels the cue. The Previous button changes Program directly. The cue setting applies to the slide wall. Media Live now, Bible Add & show, countdowns and announcement loops still start immediately.

## Before your first service

1. Quit older Asaph builds. Verify your version in About Asaph. Keep an independent copy of ~/Library/Application Support/Asaph Community before changing versions. Older versions may discard newer settings.
2. Click Check → Library recovery → Export with media. Choose a folder outside Asaph’s data directory, ideally on another drive. This copies library.json, the media catalog, indexed media, linked assets and available posters. Unlisted files are skipped. Resolve missing media before exporting. It excludes previous snapshots, separate music tracks loaded in Service controls and Mac settings. Check for both `library.json` and the `Media` folder. On the new Mac, use File → Transfer Library and select the whole backup folder.
3. Use Check to inspect the active playlist for missing files. It checks file availability, not cable connections, codecs or sound levels. Verify each output and clip in rehearsal. Enable Volunteer mode after setup to restrict library changes. This toggle prevents accidental edits and has no password. Bible → Show passage allows temporary slides without changing the service.
4. For a guest presentation, export PowerPoint or Keynote to PDF, then use Import. Each page becomes a still slide. Import runs in the background and targets the playlist selected at the start. Use unlocked PDFs up to 128 MB and 150 pages, with at most 256 MB of converted images. Animations and embedded sound are omitted. Use a multi-page PDF for an announcement loop.
5. Practice a countdown, loop, worship lyrics, Scripture, a PDF and a video. Right-click a standalone video in the bin and choose Live now · Play once with sound for immediate audio. Rehearse the music path, the emergency clear, and switching back to ProPresenter off air. Keep the booth Mac on power with sleep disabled for the service.

## Resume a service

The previous session reopens with a slide cued and Program clear. Review the slide before pressing Space. **File → Save State** (⌘S) stores a separate checkpoint. With Program clear and timers stopped, choose **File → Restore Saved State** to recall it. Keep a separate backup of the library and media.

## Recovery

Changes to the library save atomically. Asaph keeps up to 15 different rolling snapshots in ~/Library/Application Support/Asaph Community/Backups, captured on open and before an edit after a 15-minute interval. Check → Library recovery → Save snapshot creates an additional checkpoint when the saved contents have changed. Snapshots reference the local media files. They cannot recover deleted media. Use Export with media for an independent copy.

If the library cannot be read, saving is blocked to preserve the original. Close external outputs, clear all screens, disable Volunteer mode, then use Check → Library recovery → Restore. The existing file is kept separately before replacement. Validate the result before using it live.

## Service controls

In the top bar, open Service controls. Enter a duration in seconds. Live now · Countdown replaces the program with a countdown on the main screens and blacks the lower thirds. It holds at zero until stopped or another slide is taken. Live now · Stage timer shows the remaining time on stage while the operator advances slides normally.

For announcements, prepare one presentation with multiple slides, select it, set the interval, and press Live now · Loop. It starts on slide one. A manual slide take cancels the automatic loop. Stop timer / loop holds the last announcement. Only one timed mode runs at once.

Load an MP3, WAV, AIFF or M4A track. Play, pause, seek, adjust level, stop or repeat independently of slides. Standalone videos start muted and looping. While one is playing, Service controls provides Clip sound, Loop and volume. Motion backgrounds stay muted. Test the Mac’s selected audio output before service. Asaph does not send embedded audio to the Monitor 3G. Escape or Clear all screens stops the timer, loop, video and music.

## Live layers and transitions

Click Layers above the program preview. Changes apply immediately. Text controls Audience and Stream lyrics together. Stream can also be blanked separately. The background layer also controls standalone clips on both feeds. Audience graphics controls captions and logos. Stage can be blanked independently. Hidden layers remain hidden as you advance slides. The orange hidden count is a reminder. Show all layers resets to full output and cuts.

Choose a preset for worship, prayer, lyrics or sermon, or save your own. Each launch starts with all layers visible and Program clear. Clear all screens takes the program to black. Layer settings remain until reset. Slide fades are available for Audience and Stream windows and static Monitor 3G slides. Monitor 3G video changes and stage cues cut directly.

## Design a slide

Open Edit → Design slide. Choose a layer and drag its outline or resize it with the corner handle. Select the font, color, alignment and size. Primary typography and position apply across the presentation. Additional captions and images apply to the current slide. Logo places one image across the presentation. The stage and lower-third layouts keep their own typography. Scripture keeps its automatic text layout.

Save style stores the primary text settings, theme and logo for reuse in this library. It saves immediately. Apply to draft, then Save in the editor to commit your slides. Undo and Redo work within the design window. A photo or motion background takes precedence over a theme color.

## Bring your own Bible

Open **Bible → Manage Bibles → Import XML** outside Volunteer mode. Choose one or more UTF-8 XMLBIBLE files, up to 32 MB each, with numbered BIBLEBOOK, CHAPTER and plain VERS elements in standard 66-book order. The importer accepts partial books. Binary EWB files, other XML dialects, DTDs, comments, CDATA and embedded verse markup are unsupported.

Review the counts and warnings. Identical files are skipped. Conflicting texts at the same reference are withheld. Blank verses and invalid chapter ranges may be missing. For single-chapter books, positive chapter numbers are treated as chapter one. Use the filename to distinguish editions. Language detection is an estimate. Check references, credits and text against your authorized source before use.

Choose **Use** beside an edition. Search with English book names or words from your translation. **Compare** adds a second column on Audience and Stream. Stage follows the primary text. If one side has fewer pages, its last page stays visible. A missing comparison blocks that passage until you change your selection.

Your indexes stay in `~/Library/Application Support/Asaph Community/Bibles`. Use the trash icon to remove an index. Keep the original XML for reimport on a new Mac. Library exports can include selected verse text in slides. Do not share private libraries, backups, or translations without permission.

## Scripture on Sunday

Choose Bible or press ⌘B. All 66 books of the World English Bible work offline.

- Search a chapter (Psalm 23), passage (John 3:16–18), abbreviated reference (1 Cor 13:4–7), or range across chapters (John 3:36–4:2).
- Search keywords in any order, or type "good shepherd" with quotation marks for consecutive words. Click a match to select that verse. Broad searches display the first 150 matches.
- Preview Audience and Stream separately. Arrows step through slides privately. References include the translation. Longer verses split across numbered slides. Missing verse text is flagged and skipped.
- Add to playlist prepares the whole reference range or one keyword result without changing the current program. Live now · Add & show first slide immediately sends the first slide to enabled outputs. An identical item already in the service is selected again.
- Once in the playlist, use the normal slide controls. To apply motion, select the Scripture presentation and set a background from Media. Verify projected text and references before use, especially after manual edits.

The bundled texts are from eBible.org. See Scripture Sources.txt for the edition links and display formatting details.

## Quick themes

Choose Theme beside Edit for visual theme swatches, media backgrounds and dimming. Apply saves the presentation for its next take. Current Program stays unchanged.

## Looping backgrounds behind lyrics

1. Quit the previous version of Asaph. Open this build, select a worship song, then open Media. Import the included Evening Tide.mp4 or your own clip.
2. Select the video thumbnail and choose Set motion background. This saves the background to that presentation across all playlists. The current program stays unchanged until you take a slide. Live now plays a standalone clip and replaces lyrics.
3. Click the first lyric slide. Advance through the song. The muted video loops across slide changes. Pause freezes the video while you continue to advance lyrics. Resume starts it again. Clear stops the loop. Selecting a different background changes playback.
4. Edit → Motion lets you adjust dimming from 0 to 90 percent. The initial value is 45 percent. Remove motion restores the previous photo or theme. Save and take a slide to see changes.
5. The audience and Monitor 3G receive the video cropped to fill the screen with centered lyrics. The Stream lower third receives text over black. Stage retains its current and next display. Rehearse on the booth Mac with external outputs before use. Try 1080p H.264 at 30 fps for best results.

## Media bin

Click Media or press ⌘⇧M to show or collapse the bottom bin. Drop files from Finder onto it or choose Import media. Asaph copies local JPG, PNG, TIFF, HEIC, MOV, MP4 and M4V files. Codec support depends on macOS. Try H.264 video if an import fails.

- Select a thumbnail, then Preview to check it privately. Live now immediately replaces the current program with that image or muted looping video. Use Pause or Resume under Program. Clear all screens stops playback. Taking a lyric slide replaces standalone playback.
- Live now sends standalone media to audience outputs and the Monitor 3G. Standalone videos also fill the Stream frame. Bypass the switcher luma key and take that input full screen for video. Video playback is capped at 30 frames per second. Test clips on your actual TVs before use. Standalone clip audio can be enabled in Service controls.
- Add to playlist puts an item at the end of the current service. Set as background applies a still image to the currently selected presentation across playlists. Take a slide to show the result. Use Edit → Remove photo to revert to a theme.
- Star favorites. Click + beside Media bin to make collections such as Sunday or Announcements. Import directly into a selected collection or right-click a thumbnail to change membership. Removing from the bin keeps the stored file so playlist entries continue to work.
- Use **File → Transfer Library** for a move. The application ZIP does not contain your personal media.

## Weekly playlists


Use the + beside Playlists to create, rename or duplicate a service. Give each week a unique name. The dropdown switches between saved weeks. A duplicate has its own order and shares presentations with the library. Editing a presentation affects all playlists that use it. Removing a row affects that occurrence only. Click + beside a library entry each time you need it, including repeats.

For OnSong, see the included OnSong to Asaph guide. The booth operator reviews incoming files or titles locally. No cloud or account connection is required.

## First rehearsal

1. Select Amazing Grace, then click a slide. Check Program on the right. Space or right arrow advances, left arrow goes back, and Escape clears the program. Click outside search before using shortcuts. At the end of a presentation choose the next item and click Start.
2. Choose Import → Presentation or PDF (⌘I) to choose one or several .pro, UTF-8 .txt or .rtf files under 32 MB each. Import makes a separate copy of the slide text. Review every slide against the original. ProPresenter 7 import reads presentation text, section names and selected group order where available. Image-only files, bundled presentations, themes, linked media, notes, builds, actions, timers, special formatting and automated credits are unsupported. Some slides can be blank or incomplete. Use a plain text export if needed.
3. Choose Import → SongSelect lyrics, open the website, sign in there, and download a lyric text file or paste lyrics you have permission to use. Review song credits, license information and reporting separately. Asaph has no direct catalog API or automatic reporting. For text import use blank lines for slide breaks and [Section name] for section labels. Long blocks split every four lines.
4. Use Edit (⌘E) to adjust slides or select a background. A photo under 8 MB can be used for a whole presentation. Edit and save before taking a slide again. The service menu beside each title moves or removes it. Library retains removed items. Each saved playlist has its own service order. Local data is in ~/Library/Application Support/Asaph Community/library.json. Quit before copying it for backup.

[Watch the setup videos and choose a wiring plan for your Mac](https://github.com/RadiantEternity/Asaph/tree/main/docs/setup) · [Printable booth checklist](https://github.com/RadiantEternity/Asaph/blob/main/docs/setup/Asaph-Three-Screen-Setup.pdf)

## M1 Mac mini booth wiring

| Connection | Destination | Asaph setup |
| --- | --- | --- |
| Built-in HDMI | Booth operator monitor | Set as primary desktop, leave Asaph here |
| USB-C to HDMI | Blackmagic ATEM switcher | Extend desktop, choose Stream · Text + video in Outputs |
| Thunderbolt | UltraStudio Monitor 3G → main TVs | Choose Audience beside Monitor 3G |

In **Outputs**, choose the feed beside each device. Use the pencil to name it after its destination. Routes start off unless you have saved them with Save for launch. Labels are reminders only. Verify the actual signal after moving cables. The OS can report an adapter as DisplayPort or External even when its final plug is HDMI.

Keep the switcher off air. Clear the program before assigning outputs. For Blackmagic, install Desktop Video and close other playback apps. Asaph checks playback modes on connected devices. It supports one Blackmagic playback route at a time and uses the saved video mode for automatic startup. If the TV stays blank, set that route to Off, then choose a compatible frame rate under Advanced. The playback card can report its capabilities even if the downstream TV is disconnected. HDMI and SDI connectors on a single playback channel share a feed. Audio uses the Mac’s selected output.

Test a sample slide, clear it and verify black on both outputs. Switch away from a live input before closing it. The Mac desktop can appear when its route is turned Off.

## Screens and stream output

Keep the operator window on the Mac’s main display. Use extended desktops with mirroring off. Clear the program first. Open Outputs and choose a feed for each connected screen. Multiple screens may show the same feed. Audience shows full slides. Stage shows current and next text within a presentation. Stream shows white lower thirds over black for songs and full-frame video for standalone clips. It supplies a display feed for a switcher or streaming software. Start the online broadcast separately. Each independent feed needs its own display output. Test at 1920 × 1080 with a matching switcher frame rate. Verify long lines and text size from the back of the room.

For a Blackmagic ATEM Mini Pro, connect Mac HDMI to a spare switcher input. Keep it off air during setup. Use ATEM Software Control to configure luma keying for the lower third and verify it in preview. In builds compiled with the optional ATEM SDK, the Check status button reads the model and available program and preview input IDs through the installed Blackmagic ATEM Switchers software. It does not configure keyers, change program or send video over Ethernet. The dedicated TV output above uses the DeckLink API separately from ATEM control.

Clear all screens sends black. ⌘⇧K closes output windows and can expose the desktop. Switch away first. Mac display changes close Mac output windows. Blackmagic playback is separate. Check screens again before going live.

## Build and test

See CONTRIBUTING.md in the source archive for local build and test instructions.
