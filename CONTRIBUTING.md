# Contributing to Asaph

Start with a small, reproducible change. For a new workflow, explain what the booth operator needs to accomplish during a service. Be patient with volunteers, respect different traditions and avoid personal criticism.

## Build on a Mac

Use macOS 14 or later and a recent Xcode or Command Line Tools installation with Swift, clang and a compatible macOS SDK. The application builds offline. The default build needs no switcher SDK or connected device.

```bash
bash test.sh
bash build.sh
```

Open Release-1.1.4/Asaph.app. This is a local ad hoc build. If SwiftUI macro loading fails, use a full Xcode installation or set ASAPH_SDK to a compatible SDK directory. The standalone tools on the development Mac use SDK 26.5.

By default, each operator chooses their own routes. The optional `ASAPH_BOOTH_LOCAL=1 bash build.sh` preset targets the [example booth](Booth%20setup.md). Use a standard build for packaging. After a standard build on Apple silicon, `bash routing-test.sh` lists compatible devices without opening a feed. Use `ASAPH_TEST_CLIP="Evening Tide.mp4" bash media-test.sh` to include the sample clip.

For a local ATEM status build, set ATEM_SDK to the directory containing BMDSwitcherAPIDispatch.cpp and BMDSwitcherAPI.h before building. Keep vendor installers outside the repository. Close outputs and move the previous build aside before switching variants.

On Apple silicon, after building, run these sequentially in a logged-in graphical session. They use temporary libraries and offscreen windows.

```bash
bash booth-test.sh
bash media-test.sh
bash bible-view-test.sh
```

For guide changes, install ReportLab, Pillow and Poppler, then run bash features.sh. Use bash make-icon.sh for the icon. The database is included. To rebuild, save the [WEB verse archive](https://ebible.org/Scriptures/engwebp_vpl.zip) to .build/bibles/engwebp.zip and run python3 prepare-bibles.py. The input used here has SHA-256 ffb3e9cfce107c8f4bda16cb9bdd8e384251ba6b9f705eedfe90a9ae80e1c6ff.

## Submit work

Fork the project, create a branch, run the relevant tests and open a pull request. Describe old and new behavior, including what reaches each output. Use sample content for screenshots. Submit only work you have permission to contribute under GPL-3.0-only. Keep vendor notices intact. Report security issues privately.

## 1.1.4 verification

Use a Swift 6 toolchain. All app and test builds enforce complete strict concurrency with warnings as errors. CI builds from the checked-out source without connected hardware. Run the GUI tests locally before a release.

- Run `bash package.sh --preview` for a local test ZIP. Plain `bash package.sh` requires public signing and notarization.
- Run `bash sandbox-check.sh` after a standard build to make a separate, locally signed sandbox test app under .build. It uses a different bundle identifier and storage container. The script verifies the sandbox entitlement. Test with sample content only, including file selection, OnSong ZIP import, media, PDF export and output hardware. Existing libraries will not appear in its container.
- The primary build uses hardened runtime. App Sandbox is experimental because managed file access, app data migration and driver behavior need separate verification. See [Apple’s sandbox file guidance](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox).
- See the [release checklist](.github/RELEASING.md) for signing and distribution.
