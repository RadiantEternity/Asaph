# Set up three screens with Asaph

For Asaph on macOS 14 or later. **Rehearse off air.** Back up your library and keep a fallback available. [Download Build 120](https://github.com/RadiantEternity/Asaph/releases/tag/v1.1.6-alpha.1) and confirm the build under **About Asaph**.

This guide counts the booth console, the room TVs and the switcher input as **three destinations**. The console stays private. Expect **Outputs • 2** in Asaph. Several TVs sharing the same picture through a distribution system count as one feed.

## Build 120 rehearsal

Moving a library? [Follow the Mac transfer guide](../../Start%20Here.md#move-to-another-mac) before setting up displays.

Use **Check → Service readiness** before handing over to a volunteer. Open the **?** guide for troubleshooting. Existing videos show earlier labels. In Build 119, immediate actions are marked **Live now** and backup tools are under **Check → Library recovery**.

## Output Memory

- Open **Outputs** to see the saved destinations. Build 117 startup routes carry over.
- After changing active routes, choose **Done** to save them or select **This session only**. Replacing a setup saves only active devices.
- If a device was disconnected at startup, reconnect it and choose **Restore saved outputs** off air. Clear Program, stop timers and tests, and exit Volunteer mode first. Matching feeds stay open. If assignments conflict, **Close all outputs** stops every feed before you restore.
- **Forget saved outputs** asks for confirmation. It leaves current feeds running and disables automatic startup.

## First launch in 1.1.3 Alpha · Build 117

Builds 117–120 include guided setup. Build 116 users can follow the wiring plans and manual controls below.

Connect your hardware and set up extended displays before opening Asaph. New libraries open the assistant once. **Set up later** lets you rehearse privately. When upgrading or returning later, clear Program with Esc, stop any timer, leave Volunteer mode and open **Help → Output Setup Assistant** or **Outputs → Setup Assistant**. Opening the assistant does not take a slide.

1. **Layout.** The assistant checks your Mac chip and counts usable destinations, excluding the console and mirrored displays. One available Blackmagic playback route counts once. Choose Two screens for Audience only, Three screens for Audience and Stream, or Four screens to include Stage. Custom allows a different combination. Refresh after plugging in a display.
2. **Assign.** Select the feed beside each device. Changes take effect immediately with Program clear. For Monitor 3G choose a supported rate under Advanced before assigning the feed. Turn unused routes off. **Exit setup** keeps current routes active for this session without overwriting the saved layout.
3. **Test & save.** Choose **Identify & test all outputs** while off air. Check the feed and display labels over the color bars for ten seconds. If they are swapped, go Back, correct the assignments and retest. Confirm the labels only after checking the actual destinations. Stop the test or wait for it to finish. **Save for launch & finish** replaces the previous saved assignments.

Under **Help → Setup videos and guide**, open the bundled MP4s and printable PDF offline. If no display is connected, choose **Set up later**. To disable automatic routes in future, use **Outputs → Forget saved outputs**.

### Watch the setup videos

Each MP4 uses on-screen instructions without audio. The assistant video shows Build 117. The other videos show the manual controls in Build 116. Device examples are simulated. Your hardware names may differ.

- [First-launch assistant · Build 117 · 1 min 09 sec](00-first-launch.mp4)
- [M1 mini with UltraStudio Monitor 3G · 1 min 13 sec](01-m1-mini.mp4)
- [M4 mini or compatible MacBook Pro · 1 min 13 sec](02-native-displays.mp4)
- [Test, save and rehearse · 1 min 14 sec](03-rehearsal.mp4)

[Print the two-page booth guide](Asaph-Three-Screen-Setup.pdf) · [Read the full operator guide](https://github.com/RadiantEternity/Asaph/blob/v1.1.6-alpha.1/Start%20Here.md)

## 1. Identify your Mac

Open **Apple menu → About This Mac**. Read the exact chip name. A MacBook Pro with an M3 and a MacBook Pro with an M3 Pro have different limits. The table assumes ordinary 1080p modes, with the laptop lid open. Check Apple's linked specifications for maximum resolutions and refresh rates.

| Mac and chip | Native external displays, up to | How to get Console + Audience + Stream |
| --- | ---: | --- |
| [Mac mini M1](https://support.apple.com/en-us/111894) or [M2](https://support.apple.com/en-us/111837) | 2 | Use plan A with dedicated playback |
| [Mac mini M2 Pro](https://support.apple.com/en-us/111837), [M4 or M4 Pro](https://support.apple.com/en-us/121555) | 3 | Plan B |
| MacBook Air [M1](https://support.apple.com/en-us/111883) or [M2](https://support.apple.com/en-us/111867), [13-inch MacBook Pro M1 or M2](https://support.apple.com/en-us/109523) | 1 | Plan A with the built-in screen for Console |
| [MacBook Air or Pro with base M3](https://support.apple.com/en-us/117373) | 1 open, 2 closed | Plan A. Closing the lid gives up the built-in console |
| [MacBook Air M4](https://support.apple.com/en-us/122212) or [MacBook Pro M4 or M4 Pro](https://support.apple.com/en-us/149474) | 2 | Plan C. Air needs two video adapters for HDMI destinations |
| MacBook Pro with [M1 Pro](https://support.apple.com/en-us/111902), [M2 Pro or M3 Pro](https://support.apple.com/en-us/101571) | 2 | Plan C |
| MacBook Pro with [M1 Max](https://support.apple.com/en-us/111902) or [M2, M3 or M4 Max](https://support.apple.com/en-us/101571) | 4 | Plan C with capacity for Stage |

Base M3 dual external mode requires a closed lid, power, external keyboard and mouse or trackpad, and macOS Sonoma 14.3 or newer on Air or 14.6 or newer on Pro. A conventional hub does not raise the Mac's native limit. An HDMI splitter repeats one picture.

**Need Stage too?** Console + Audience + Stream + Stage requires four independent destinations. On an M4 mini or two-external-display laptop, use the three native screens for Console, Stream and Stage and a Monitor 3G for Audience. On a Max laptop, use the built-in console and three external displays. On an M1 mini with its two native displays and one Monitor 3G already in use, choose between Stream and Stage or move one job to another system. Asaph supports one Blackmagic playback device at a time.

## 2. Connect everything before launching

### Plan A · M1 or M2 mini and a playback device

| Connection | Destination | Assignment |
| --- | --- | --- |
| Mac HDMI | Booth monitor | Main display, Console |
| One Thunderbolt port → USB-C to HDMI adapter | Switcher HDMI input | Extended display, Stream · Text + video |
| Other Thunderbolt port → Thunderbolt cable → UltraStudio Monitor 3G | HDMI or SDI to the room TV system | Blackmagic Video, Audience |

On a base M1, M2 or M3 laptop, keep the lid open for Console. Connect your switcher over built-in HDMI if available or use a USB-C video adapter. Keep a Thunderbolt port available for the Monitor 3G and plan for laptop power.

Use the [UltraStudio Monitor 3G playback device](https://www.blackmagicdesign.com/products/ultrastudio/techspecs), not a Recorder. Use a Thunderbolt data cable. Install [Blackmagic Desktop Video](https://www.blackmagicdesign.com/support/family/capture-and-playback), follow the installer prompts and check the device in Desktop Video Setup. Quit other playback apps. The Monitor 3G appears in Asaph under Blackmagic Video. It does not extend the Mac desktop. Its HDMI and SDI sockets share one feed. Asaph sends audio through the Mac's selected audio output.

### Plan B · M4, M4 Pro or M2 Pro mini

Connect the operator monitor to HDMI. Use two separate rear Thunderbolt ports with suitable video cables or adapters for the TVs and the switcher. On the M4 mini, use the rear ports for video. Assign both external feeds under Mac Displays. No dedicated playback hardware is required for this layout.

### Plan C · Compatible MacBook Pro or Air

Keep the lid open. Use the built-in screen for Console, HDMI for the switcher and a Thunderbolt video adapter for the TVs. If there is no HDMI port, use a separate video adapter for each external display. Connect power and turn off mirroring.

## 3. Route the picture

1. Keep the switcher off air. Open **System Settings → Displays**. Set the operator screen as the main display. Select **Extended display** for each other desktop. A switcher may appear as BMD HDMI, DisplayPort or the adapter's name.
2. Match each output to its receiver. The example booth used **1920 × 1080 at 30 Hz** for the switcher and **1080p30** on the Monitor 3G. Confirm the exact supported rates. 29.97 and 30 are separate modes. The console may keep its usual resolution.
3. Open Asaph on the main display. Press **Esc** to clear Program and stop playback. Open **Outputs**. Assign **Stream · Text + video** to the switcher. Assign **Audience** to the TVs, using **Blackmagic Video** for plan A or **Mac Displays** for B and C. To change the Monitor 3G rate, set it to **Off**, choose the rate in **Advanced**, then select Audience. Changes go live immediately.
4. With Program clear and timers stopped, choose **Test all outputs**. Check the physical TVs and the correct switcher input for ten seconds of bars. Then choose **Save for launch → Done**. The Program preview tabs only change the console view.
5. Select a lyric slide. If **Cue first** is on, press Space once to take it. Expect a full slide on the TVs and white words on black in the switcher preview. Set up a luma key on the switcher to overlay lyrics. Asaph does not start a broadcast.
6. In **Media**, preview a clip privately. **Live now** sends it to Audience and Stream. Bypass the switcher key and check full-color video in preview. Clips start muted and looping. Check sound separately. Switch to camera before taking lyrics and re-enabling the key.
7. Press **Esc** to clear. Reopen Asaph off air and confirm both routes. The last slide can be cued while Program remains clear. **Forget saved outputs** disables automatic startup. **Close all outputs** can expose your desktop.

## If a screen stays black

| What you see | Check next |
| --- | --- |
| Bars on both, no words | Wait for bars to stop. Take a slide. Check Program, Cue first and Layers. Black is expected when Program is clear. |
| No switcher picture | Check the selected input in multiview, bypass keying, check extended mode, HDMI cable, adapter and format. |
| No room picture | Confirm the TV input, distribution equipment and mode. For plan A, check Thunderbolt, Desktop Video Setup, playback availability and the selected rate. |
| Fewer than two active outputs after launch | Check the console is on the main display. With Program clear, refresh Outputs, assign each missing feed and save again. |
| Both screens show the same thing | Check mirroring and feed assignments. A splitter duplicates one signal. |

A driver receipt confirms software delivery only. The example booth reported both destinations working at 1080p30 on Build 115. The Build 116 walkthrough uses simulated devices. Verify your hardware off air. [Report a bug](https://github.com/RadiantEternity/Asaph/issues/new?template=bug.yml) with the build, chip, adapters, rates and results for each destination. Omit private materials.
