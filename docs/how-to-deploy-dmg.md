---
type: how-to
title: "Publish Spanning the Stars for macOS"
author: "Philip A Senger"
category: "Software Development"
tags: [macos, swift, code-signing, notarization, github-releases]
description: "Prepare, build, sign, notarize, and publish the Spanning the Stars universal disk image."
summary: >
  Use the VERSION-file and Makefile-driven SemVer workflow to cut a release,
  build a universal macOS app from a clean git archive of origin/main, sign
  and notarize the DMG with Developer ID Application, and publish it to GitHub
  Releases with byte-for-byte verification.
status: published
version: "2.0.0"
date_created: 2026-12-01
date_updated: 2026-12-30
---

# Publish Spanning the Stars for macOS

Use a Mac running macOS 26 or later, Xcode with Swift 6.2 or later, an Apple Developer Program membership, and GitHub CLI (`gh`) with write access to `psenger/spanning-the-stars`.

Releases use [`VERSION`](../VERSION) (plain `X.Y.Z`, no `v` prefix) as the single source of truth across [`Makefile`](../Makefile), [`CHANGELOG.md`](../CHANGELOG.md), [`scripts/bundle.sh`](../scripts/bundle.sh), [`scripts/release-mac.sh`](../scripts/release-mac.sh), and GitHub Releases.

## 1. One-time setup

### Check your signing identity

Install a **Developer ID Application** certificate with its private key in your login Keychain. Confirm it is visible:

```bash
security find-identity -v -p codesigning
```

If more than one Developer ID Application identity is installed, pass its 40-character SHA-1 fingerprint via `SIGNING_IDENTITY`.

### Store notarization credentials

Generate an app-specific password for your Apple Account, then store the credentials in Keychain under `spanning-notary` (the default `NOTARY_PROFILE` in [`Makefile`](../Makefile)):

```bash
xcrun notarytool store-credentials "spanning-notary" \
  --apple-id "you@example.com" \
  --team-id "YOUR_TEAM_ID"
```

You can override `NOTARY_PROFILE`, `NOTARY_KEYCHAIN`, and `SIGNING_IDENTITY` via environment variables or Make arguments.

### Verify GitHub CLI authentication

```bash
gh auth status
```

## 2. Local ad-hoc test DMG

To build a universal (`arm64` + `x86_64`) ad-hoc signed disk image without notarization or publishing:

```bash
make dmg
```

This writes `build/SpanningTheStars-<version>.dmg`.

## 3. Repeatable release workflow

1. Cut a release branch from an up-to-date `main`:

   ```bash
   git switch main
   git pull origin main
   git switch -c release/prepare-next
   ```

2. Bump `VERSION` and cut `CHANGELOG.md` (with automatic backup/rollback on failure):

   ```bash
   make release-prepare RELEASE_BUMP=patch
   ```

   Use `RELEASE_BUMP=minor` or `RELEASE_BUMP=major` for larger releases, or `RELEASE_VERSION=x.y.z` for an explicit SemVer version. If `## [Unreleased]` has manual bullets, they are preserved under the new heading; otherwise bullets are auto-generated from `git log` since the previous `v*` tag. Compare links at the bottom of [`CHANGELOG.md`](../CHANGELOG.md) are updated automatically.

3. Review `git diff`, run verification, commit, push, and merge the pull request to `main`:

   ```bash
   make test
   make ladder
   ```

4. After the PR is merged, sync `main` and create the verified GitHub release draft (builds from a clean `git archive` of `origin/main`, signs inside-out without `--deep`, notarizes, staples, verifies with `codesign` / `stapler` / `spctl`, uploads to a draft release, and re-downloads to verify byte-for-byte with `cmp -s`):

   ```bash
   git switch main
   git pull origin main
   make release-draft
   ```

5. Review the draft release on [GitHub Releases](https://github.com/psenger/spanning-the-stars/releases), then publish the verified draft and tag:

   ```bash
   make release
   ```

6. Download the published DMG on macOS 26 or later, drag **Spanning the Stars** into **Applications**, and launch the installed copy to smoke-test.

## 4. Retries and troubleshooting

All release artifacts and receipts live deterministically under `build/distribution/v<version>/<commit>/`.

- **Interrupted notarization:** re-run `make release-draft` (or `make release-dmg`). If `notary-submission.plist` exists and matches the DMG SHA-256, `scripts/release-mac.sh` resumes waiting for the existing submission instead of re-submitting.
- **Notarization rejected:** inspect `build/distribution/v<version>/<commit>/notary-log.json`, fix the issue on a new commit, merge to `main`, and re-run `make release-draft`.
- **Resume an existing draft for an older commit:** pass `RELEASE_REF=<commit-sha>` to `make release-draft` or `make release`.
- **Bundle-only release build check:** run `make release-dmg` to build, sign, notarize, staple, and verify the DMG without touching GitHub Releases.
- **Stale lock directory:** if a previous run was hard-killed (`SIGKILL`), remove `build/distribution/v<version>/<commit>/.lock` once you confirm no release process is running.

## References

| Resource | Link |
| --- | --- |
| Build requirements | [Spanning the Stars README](../README.md#quick-start) |
| Release history | [Spanning the Stars CHANGELOG](../CHANGELOG.md) |
| Distribution signing | [Apple notarization requirements](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) |
| Bundle ID | `dev.psenger.SpanningTheStars` (help book: `dev.psenger.SpanningTheStars.help`) |
