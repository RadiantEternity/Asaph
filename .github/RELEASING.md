# Asaph release checklist

## Source

1. Review the tree, including third-party licenses. Keep user libraries, backups, vendor installers, signing keys and credentials out of Git. Use sample content for screenshots.
2. Enable private vulnerability reporting, require review of workflow changes and require the Mac checks job on the release commit. The CI job has read-only repository access and no signing secrets.
3. Build from a fresh checkout of the reviewed commit. Run all checks in CONTRIBUTING.md. Record the OS, hardware and driver used in a complete service rehearsal, including a mid-service display change. Verify the intended team and account before signing.

## Local preview

Run bash build.sh and bash package.sh --preview. This verifies the ad hoc signature, hardened runtime, version and both architectures, then rechecks the extracted ZIP. The preview has no Apple distribution approval. Keep it separate from public installers.

## Direct distribution

Use a trusted release Mac with a Radiant Eternity Developer ID Application certificate, its private key, and a previously configured notarytool Keychain profile. Set ASAPH_SIGN_IDENTITY to that identity, ASAPH_TEAM_ID to the organization's ten-character team ID and ASAPH_NOTARY_PROFILE to the Keychain profile name. Do not put credentials in the repository. Check [Apple's notarization instructions](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) before submission.

After approval to submit the finished app to Apple, run these commands from the project root.

```bash
set -euo pipefail
: "${ASAPH_SIGN_IDENTITY:?}" "${ASAPH_TEAM_ID:?}" "${ASAPH_NOTARY_PROFILE:?}"
unset ATEM_SDK ASAPH_BOOTH_LOCAL
bash build.sh
v=$(plutil -extract CFBundleShortVersionString raw Info.plist)
app="Release-$v/Asaph.app"
stage=$(mktemp -d .build/notary.XXXXXXXX)
ditto -c -k --keepParent "$app" "$stage/Asaph.zip"
xcrun notarytool submit "$stage/Asaph.zip" --keychain-profile "$ASAPH_NOTARY_PROFILE" --wait
xcrun stapler staple "$app"
bash package.sh --public
```

Public packaging checks Developer ID, bundle ID, team, hardened runtime, stapled ticket and macOS distribution preflight before and after compression. Rebuilding replaces the signature and requires another notarization. Test the final download on a separate Mac, including a real Monitor 3G. Review the [DeckLink exception](../SECURITY.md) before shipping. Verify that both architectures have only the expected entitlement and that a trusted Desktop Video installation loads. Recheck saved routes with Program clear.

Create the version tag on the tested commit. Publish the matching source archive, license, build instructions, release notes and checksums alongside the signed Mac ZIP. Never substitute the preview ZIP if public checks fail.
