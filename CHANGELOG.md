# Changelog

This file records notable changes to Spanning the Stars. It follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.2.0] - 2026-12-30

### Added

- In-app auto-updates powered by Sparkle 2 (`2.11.1`), with automatic download and install enabled by default, a non-modal update banner when automatic installation is off, a **Check for Updates…** menu command, and an **Updates** section in Settings. ([#8](https://github.com/psenger/spanning-the-stars/issues/8))
- `VERSION`-file and `Makefile`-driven SemVer release workflow (`make dmg`, `make release-prepare`, `make release-dmg`, `make release-draft`, `make release`) with universal (`arm64` + `x86_64`) builds, inside-out Developer ID signing, resumable notarization, and EdDSA-signed `appcast.xml` generation. ([#10](https://github.com/psenger/spanning-the-stars/issues/10))
- `make clean` target to remove `.build/`, `build/`, and project Xcode `DerivedData`.
- `SECURITY.md` with supported versions and private vulnerability reporting instructions. ([#11](https://github.com/psenger/spanning-the-stars/issues/11))
- Hero banner SVG and 1280×640 GitHub social preview assets under `docs/assets/`, plus `docs/sparkle-key-backup.md`. ([#16](https://github.com/psenger/spanning-the-stars/issues/16))

### Changed

- Aligned the macOS bundle identifier to `dev.psenger.SpanningTheStars` (help book `dev.psenger.SpanningTheStars.help`), added standard `Info.plist` keys and `Contents/PkgInfo`, and switched `CFBundleVersion` to the monotonic commit count.
- Moved `how-to-deploy-dmg.md` to `docs/how-to-deploy-dmg.md` and updated it for the new release workflow. ([#9](https://github.com/psenger/spanning-the-stars/issues/9))
- Updated `CONTRIBUTING.md` to cover all SDLC sections and kept CI fast by running `swift test` on pull requests and pushes to `main`. ([#11](https://github.com/psenger/spanning-the-stars/issues/11))

## [1.1.1] - 2026-12-05

### Added

- Added a maintainer guide for signing, notarizing, and publishing a macOS disk image on GitHub.

### Fixed

- Set the macOS app category to Games. ([#4](https://github.com/psenger/spanning-the-stars/issues/4))

## [1.1.0] - 2026-11-29

### Added

- Victory announcements and confetti for human and AI winners, including ties. Confetti respects Reduce Motion.
- Hover highlights for both systems named in a held contract, tooltips for game controls and symbols, and audio cues for clicks and selections.
- Native macOS Help with an illustrated card and House status reference. macOS Help and the in-game Codex both include a first-game walkthrough with a worked lane example.

### Changed

- The background star chart is more visible through the board.

These changes are covered by [#1](https://github.com/psenger/spanning-the-stars/issues/1).

## [1.0.0] - 2026-11-26

### Added

- Native macOS play for two to five Houses on one Mac. Claim hyperspace lanes, fulfill Concord Contracts, and compete for the Great Span Award.
- Five offline AI difficulty levels, from Cadet to Admiral. Choose a human or computer opponent for each House.
- The optional Frontier Hazards variant adds Spectrum Lanes and Gravity Well Lanes.
- The in-game Concord Codex, turn-by-turn privacy for local players, and distinct resource symbols.
- Autosave, five named save slots, and optional replay logs for diagnosing game issues.
- A seeded tournament runner for comparing AI difficulty levels.

[Unreleased]: https://github.com/psenger/spanning-the-stars/compare/v1.2.0...HEAD
[1.2.0]: https://github.com/psenger/spanning-the-stars/compare/v1.1.1...v1.2.0
[1.1.1]: https://github.com/psenger/spanning-the-stars/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/psenger/spanning-the-stars/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/psenger/spanning-the-stars/releases/tag/v1.0.0
