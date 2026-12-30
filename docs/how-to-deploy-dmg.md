---
type: how-to
title: "Publish Spanning the Stars for macOS"
author: "Philip A Senger"
category: "Software Development"
tags: [macos, swift, code-signing, notarization, github-releases]
description: "Build, sign, notarize, and publish the Spanning the Stars disk image."
summary: >
  Package the Apple silicon app built by this repository's SwiftPM bundle
  script. Sign the app and disk image with Developer ID Application and attach
  the notarized DMG to a GitHub release.
status: published
version: "1.0.0"
date_created: 2026-12-01
date_updated: 2026-12-01
---

# Publish Spanning the Stars for macOS

Use an Apple silicon Mac running macOS 26 or later, Xcode with Swift 6.2 or later, an Apple Developer Program membership, and GitHub CLI (`gh`) with write access to `psenger/spanning-the-stars`. The DMG follows the Apple silicon build described in the [README](../README.md#quick-start).

## 1. Check your signing identity

Use a **Developer ID Application** certificate with its private key in your login Keychain. If you need a certificate, the Apple Developer Program Account Holder can create one from **Xcode → Settings → Accounts → Manage Certificates → + → Developer ID Application**. [Apple’s certificate instructions](https://developer.apple.com/help/account/certificates/create-developer-id-certificates)

Run this command and copy the fingerprint next to the **Developer ID Application** entry for your team.

```bash
security find-identity -v -p codesigning
```

## 2. Store notarization credentials

Generate an app-specific password for your Apple Account. Replace the email address and Team ID below, then enter the app-specific password at the prompt. This saves the credentials in Keychain under `spanning-notary`. If you already have a working notarization profile for the team, use its name in the later commands. [Apple’s app-specific password instructions](https://support.apple.com/en-us/102654)

```bash
xcrun notarytool store-credentials "spanning-notary" \
  --apple-id "you@example.com" \
  --team-id "YOUR_TEAM_ID"
```

## 3. Build and sign the app and DMG

1. In [`scripts/bundle.sh`](../scripts/bundle.sh), set `CFBundleShortVersionString` to the release version and increment `CFBundleVersion`. Include the change in the commit you intend to release.
2. From the repository root, check `git status --short` and build from a clean checkout of that commit. Confirm the commit is on GitHub.
3. Replace `X.Y.Z` with the release version and paste your signing fingerprint into `identity`. Run the following block and keep the same terminal session for the remaining sections.

```bash
version="X.Y.Z"
identity="PASTE_DEVELOPER_ID_APPLICATION_FINGERPRINT"
notary_profile="spanning-notary"
repo="psenger/spanning-the-stars"
release_commit="$(git rev-parse HEAD)"
dmg="build/distribution/Spanning-the-Stars-$version.dmg"

(
  set -e
  scripts/bundle.sh

  built_app="build/Spanning the Stars.app"
  bundle_version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
    "$built_app/Contents/Info.plist")"
  if [ "$bundle_version" != "$version" ]; then
    printf 'Bundle version %s does not match release version %s\n' \
      "$bundle_version" "$version" >&2
    exit 1
  fi

  mkdir -p build/distribution
  staging="$(mktemp -d build/distribution/staging.XXXXXX)"
  trap 'rm -rf -- "$staging"' EXIT
  app="$staging/Spanning the Stars.app"
  ditto "$built_app" "$app"

  xcrun lipo "$app/Contents/MacOS/SpanningTheStars" -verify_arch arm64
  codesign --force --options runtime --timestamp --sign "$identity" "$app"
  codesign --verify --deep --strict --verbose=2 "$app"

  ln -s /Applications "$staging/Applications"
  hdiutil create -volname "Spanning the Stars" -srcfolder "$staging" \
    -format UDZO -ov "$dmg"
  codesign --timestamp --sign "$identity" \
    --identifier local.spanningthestars.dmg "$dmg"
  codesign --verify --verbose=2 "$dmg"
)
```

The bundle script compiles the Swift package in release mode and assembles an ad hoc signed app with its SwiftPM resources. The commands above replace that signature on the staged copy with Developer ID signing, hardened runtime, and a secure timestamp. Continue after all commands succeed. [Apple’s packaging guide](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution)

## 4. Notarize and verify the DMG

Submit the signed DMG to Apple and wait for **Accepted**.

```bash
xcrun notarytool submit "$dmg" --keychain-profile "$notary_profile" --wait
```

Use the submission ID to check the notarization log. If Apple rejected the image, fix the reported issues and submit the rebuilt and signed DMG. [Apple’s notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)

```bash
xcrun notarytool log SUBMISSION_ID --keychain-profile "$notary_profile"
```

Attach the notarization ticket to the accepted DMG, validate it, and ask Gatekeeper to assess the image. [Apple’s Gatekeeper check for disk images](https://developer.apple.com/library/archive/technotes/tn2206/)

```bash
xcrun stapler staple "$dmg" &&
  xcrun stapler validate "$dmg" &&
  spctl --assess --type open --context context:primary-signature --verbose "$dmg"
```

## 5. Publish the GitHub release

1. Run `gh auth status`. Run `gh auth login` if needed.
2. Use the commands below to confirm GitHub has the release commit and check the remote tag.

   ```bash
   gh api "repos/$repo/commits/$release_commit" --jq .sha
   git ls-remote "https://github.com/$repo.git" "refs/tags/v$version" "refs/tags/v$version^{}"
   ```

3. If the tag exists, continue only if it points to `release_commit`. For an annotated tag, compare the hash on the line ending in `^{}`. If the tag is missing, GitHub will use `--target` to tag the release commit.
4. Create a draft release with the notarized DMG attached. [GitHub CLI release instructions](https://cli.github.com/manual/gh_release_create)

   ```bash
   gh release create "v$version" "$dmg" \
     --repo "$repo" \
     --target "$release_commit" \
     --title "Spanning the Stars $version" \
     --generate-notes --draft
   ```

5. Open the draft, check the notes and attached DMG, then click **Publish release**. [Spanning the Stars releases](https://github.com/psenger/spanning-the-stars/releases)
6. Download the published DMG on an Apple silicon Mac running macOS 26 or later. Open it, drag **Spanning the Stars** into **Applications**, and launch the installed copy.

## References

| Resource | Link |
| --- | --- |
| Build requirements | [Spanning the Stars README](../README.md#quick-start) |
| Distribution signing | [Apple’s notarization requirements](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) |
| Release history | [Spanning the Stars CHANGELOG](../CHANGELOG.md) |

> [!abstract]
> The release is ready when the versioned DMG is published and the downloaded app opens from Applications.
