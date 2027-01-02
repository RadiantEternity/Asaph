# Security

Please report issues against 1.1.6 Alpha, 1.1.5 Alpha, 1.1.4 Alpha, 1.1.3 Alpha or 1.1.2 Alpha, including the build number. Include whether you used the signed Mac release or built from source.

Use [Report a vulnerability](https://github.com/RadiantEternity/Asaph/security/advisories/new) for private reports. If it is unavailable, request a private contact from a maintainer without disclosing sensitive details in public. Include the exact version, macOS version and expected behavior. Avoid real service files, credentials and personal information. Do not test against a live service or someone else’s equipment.

Asaph stores files locally without app-level encryption. Keep backups private. Volunteer mode simplifies controls and provides no access control.

## Builds 116–120

The app keeps hardened runtime enabled and sets `com.apple.security.cs.disable-library-validation` so it can load the separately signed Blackmagic DeckLink framework. This relaxes library validation for the whole process, including when no output is connected. Install Desktop Video from Blackmagic Design and avoid untrusted frameworks. The experimental sandbox test has a different entitlement set.

Session checkpoints include local search terms and selection identifiers. Keep state files and preference exports out of public bug reports.

## Mac update checks

Standard builds starting with 121 request the RadiantEternity/Asaph alpha feed from GitHub over HTTPS. GitHub receives normal connection information. No service content, library data or system profile is attached. Disable background checks in the Asaph menu. The app requires a signed feed with its bundle identifier and verifies the signed archive before extraction. The update signing key is separate from Developer ID and stays outside the repository. Keep both keys private and report suspected compromise through the private reporting channel above.
