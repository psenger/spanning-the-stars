# Contributing to Spanning the Stars

Thanks for your interest. Bug reports, rules corrections, interface improvements, and new features are welcome. This guide applies to both human contributors and AI coding agents.

Before starting, review [README.md](README.md) for the project overview, [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) for community expectations, [SECURITY.md](SECURITY.md) for vulnerability reporting, and [CHANGELOG.md](CHANGELOG.md) for recent changes. Contributions are licensed under the [MIT License](LICENSE). This repository does not currently have an `AGENTS.md`.

## Raising issues and logging bugs

Use the GitHub issue templates when opening a new issue:

- **Bug reports:** use [.github/ISSUE_TEMPLATE/bug_report.yml](.github/ISSUE_TEMPLATE/bug_report.yml) (labeled `bug`). Include what happened, what you expected, steps to reproduce, where it happened, macOS/toolchain versions, and the commit hash or branch. For a game issue, include the House setup, bot levels, whether Frontier Hazards was on, and the turn or screen where it occurred.
- **Replay logs for game bugs:** turn on **Diagnostic logging** in Settings before starting, loading, or continuing a game. After reproducing the issue, use **Show logs in Finder** to find the replay file. Review it before sharing because it can contain game state.
- **Feature requests:** use [.github/ISSUE_TEMPLATE/feature_request.yml](.github/ISSUE_TEMPLATE/feature_request.yml) (labeled `enhancement`). Include the problem, proposed change, affected area, whether it changes the rules, and any alternatives or workarounds.
- **Security vulnerabilities:** follow [SECURITY.md](SECURITY.md). Do not open public issues for security-sensitive reports; use private GitHub Security Advisories instead.

## Feature and bug workflow

All changes land on `main` through a pull request. No `.github/CODEOWNERS` file is configured yet, so the repository owner reviews pull requests under the `default-branch-protection` ruleset.

- **New feature:** open a feature request issue → align on behavior and whether rules change → cut a branch from `main` → implement with tests, rules, and docs updates → run verification → open a PR linking the issue → review → merge.
- **Bug fix:** open a bug report issue (with a replay log if it is a game bug) → reproduce with a focused failing test when applicable → cut a branch from `main` → fix → verify → open a PR linking the issue → review → merge.

```mermaid
flowchart LR
  I[Issue or bug report] --> T[Owner feedback / scope]
  T --> B[Branch from main]
  B --> W[Implement + tests + docs]
  W --> V[Local test & ladder]
  V --> PR[Open PR to main]
  PR --> R[Review + CI]
  R --> M[Merge to main]
```

## Branching strategy, cutting branches, and commit conventions

This repository uses **GitHub Flow** with a single long-lived default branch: `main`. Short-lived branches are created from `main` for features, fixes, chores, and releases, then merged back via pull request.

### Cutting a branch

Sync `main` and create a descriptive branch including the issue number when one exists (for example `chore/6-repo-cleanup`, `feat/12-short-name`, `fix/14-short-name`, or `release/v1.2.0`):

```bash
git switch main
git pull origin main
git switch -c feat/<issue-number>-short-description
```

### Pull request and merge rules

The live GitHub ruleset `default-branch-protection` (active on `main`) enforces:

- No direct deletion or non-fast-forward (force) pushes to `main`.
- Pull requests are required before merging, with `1` approving review required and stale reviews dismissed on push.
- Extra approval is required for unattributed changes.
- Merge commits, squash merges, and rebase merges are all enabled in both repository settings and the ruleset; recent pull requests use merge commits.
- Automatic branch deletion on merge (`deleteBranchOnMerge`) is **enabled**, so merged PR branches are deleted automatically.
- The GitHub Actions `test` status check from [CI](.github/workflows/ci.yml) (running `swift test`) is **required** before merging into `main`.
- The repository owner has bypass permission on the ruleset.

### Commit conventions

- Describe the change clearly in the commit subject; recent history commonly uses Conventional Commit prefixes such as `feat:`, `fix:`, `build:`, `docs:`, `ci:`, and `chore(release):`.
- For work tied to an AI milestone, include its marker, as in `M6: improve Commander endgame scoring`.

## Getting started with development

### Prerequisites

- macOS 26 or later (defined in [Package.swift](Package.swift)).
- Swift 6.2 or later toolchain (Xcode or command line tools), building in Swift 6 language mode.
- No third-party Swift packages are required.

### Setup and common commands

Clone the repository and run `make help` from the repository root to list all targets defined in [Makefile](Makefile):

```bash
git clone git@github.com:psenger/spanning-the-stars.git
cd spanning-the-stars
make help
```

| Command | What it does |
| --- | --- |
| `make run` | Runs the macOS app from source (`swift run SpanningTheStars`) |
| `make build` | Compiles a release build under `.build/` (`swift build -c release`) |
| `make bundle` | Builds an ad-hoc signed `build/Spanning the Stars.app` via [scripts/bundle.sh](scripts/bundle.sh) |
| `make clean` | Removes `.build/`, `build/`, and project Xcode `DerivedData` |
| `make test` | Runs the Swift test suite (`swift test`) |
| `make ladder` | Runs the short AI difficulty ladder ([scripts/ladder.sh](scripts/ladder.sh)) |
| `make bench` | Runs a headless seeded tournament (`BENCH_ARGS` defaults to `--a 4 --b 3 --games 200 --players 2 --seed 42`) |

To work in Xcode, open [Package.swift](Package.swift). To launch the bundled app, run `open "build/Spanning the Stars.app"` after `make bundle`. If you change `Sources/SpanningTheStars/Resources/AppIcon.svg`, refresh the README icon with `scripts/make-icon.sh --readme`.

### Opening a pull request

Keep each pull request focused on one change. Describe what changed, why, and how you verified it. Link the originating issue (for example `Closes #12`). Include a macOS screenshot when the change affects the interface, and report benchmark commands, seeds, game counts, and outcomes when tuning the AI.

## Agentic SDLC

This repository does not currently contain an `AGENTS.md`, `CLAUDE.md`, or `.agent-os/` configuration. Local agent state under `.claude/`, `.agents/`, and `.superpowers/` is gitignored (see [.gitignore](.gitignore)).

AI coding agents participating in this repository should follow the same workflow and constraints as human contributors:

- **Plan:** read the linked issue, [docs/RULES.md](docs/RULES.md) for any gameplay changes, and [docs/ai-opponents-handoff.md](docs/ai-opponents-handoff.md) / [docs/ai-results.md](docs/ai-results.md) for AI work.
- **Implement:** keep changes scoped to the issue, keep game rules inside `Sources/StarsCore/`, and ensure bots only read `PlayerView`.
- **Verify:** run `make test` (and `make ladder` for AI changes) before handing off a pull request.
- **Escalate / require human sign-off:** do not merge pull requests, alter GitHub rulesets, cut releases, sign or notarize DMGs, or change gameplay rules without explicit human approval.

## Specs and artifacts

- **Authoritative rules:** [docs/RULES.md](docs/RULES.md) is the source of truth for game rules, mirrored in [Sources/SpanningTheStars/Resources/RULES.md](Sources/SpanningTheStars/Resources/RULES.md). Update both in the same pull request.
- **AI planning and results:** [docs/spanning-the-stars-ai-plan.md](docs/spanning-the-stars-ai-plan.md) stores the planning brief, [docs/ai-opponents-handoff.md](docs/ai-opponents-handoff.md) captures a dated handoff snapshot, and [docs/ai-results.md](docs/ai-results.md) records reproducible tournament results.
- **Release runbook:** [docs/how-to-deploy-dmg.md](docs/how-to-deploy-dmg.md) documents building, signing, notarizing, and publishing macOS releases.
- **Committed vs gitignored:** keep source, tests, SVGs, rules, and verified benchmark docs committed. Build outputs (`.build/`, `build/`, `*.app`), `.swiftpm/`, `.superpowers/`, and local agent scratch state (`.claude/`, `.agents/`) are gitignored in [.gitignore](.gitignore).

No formal RFC/ADR directory or numbered lifecycle tracker is configured yet; record design decisions in the relevant issue, pull request, or `docs/` note.

## Documentation layout and naming conventions

- `README.md` — player-facing overview, quick start, and architecture summary (do not duplicate in `CONTRIBUTING.md`).
- `CODE_OF_CONDUCT.md` — Contributor Covenant 2.1 community standards.
- `SECURITY.md` — supported versions and private vulnerability reporting policy.
- `CHANGELOG.md` — release history following Keep a Changelog and Semantic Versioning.
- `docs/how-to-deploy-dmg.md` — maintainer release runbook for macOS DMG signing, notarization, and publishing.
- `docs/RULES.md` — the Concord Codex (gameplay source of truth).
- `docs/ai-results.md` — reproducible AI benchmark tables.
- `docs/ai-opponents-handoff.md` — dated AI opponents handoff note.
- `docs/spanning-the-stars-ai-plan.md` — AI opponent planning brief.
- `docs/images/` — README icon and screenshot assets.

Use kebab-case for new docs under `docs/` (with `RULES.md` kept uppercase as a historical convention). Use sentence-case headings and write each paragraph or list item on a single source line. Describe gameplay using the game's own terms from the Concord Codex, and keep shell examples runnable from the repository root without leading `$` prompts.

## Code layout

- `Sources/StarsCore/` holds the rules engine, scoring, map, saves, and AI. Keep rules in the engine and let the app and bots use its legal actions.
- `Sources/SpanningTheStars/` holds the SwiftUI app and its resources. Keep player-facing text aligned with [docs/RULES.md](docs/RULES.md).
- `Sources/Tournament/` holds the command-line entry point for seeded bot matches and the ladder.
- Bots make decisions from `PlayerView`, which contains only the information available to their seat. Keep tournament behavior reproducible and app decisions off the main actor.
- Match surrounding Swift 6 code and keep concurrency boundaries explicit.

## Testing, quality gates, and Definition of Done

Both test targets use Swift Testing: engine, save, map, fuzz, and AI tests live in `Tests/StarsCoreTests/`, and screen and flow tests live in `Tests/SpanningTheStarsTests/`. Add a focused regression test when changing behavior, and use seeded games where randomness matters.

### Local and CI verification

GitHub Actions ([.github/workflows/ci.yml](.github/workflows/ci.yml)) runs `swift test` on `macos-26` for pushes to `main` and every `pull_request`:

```bash
make test
```

For AI or engine changes, run the difficulty ladder locally before opening a pull request (it is not run in CI because it builds in release mode and plays hundreds of seeded games):

```bash
make ladder
```

For AI tuning, run release-mode tournaments with `make bench` and compare against [docs/ai-results.md](docs/ai-results.md):

```bash
make bench BENCH_ARGS='--a 4 --b 3 --games 2000 --players 2 --seed 42'
```

Record the command, seed, game count, and outcome for changes that affect bot strength. For changes to a screen, also verify the affected flow in the running macOS app.

### Definition of Done

- [ ] All tests pass (`make test`) and, for AI or engine changes, `make ladder` passes.
- [ ] New or changed behavior includes focused tests (with fixed seeds where randomness applies).
- [ ] Rules changes update both [docs/RULES.md](docs/RULES.md) and [Sources/SpanningTheStars/Resources/RULES.md](Sources/SpanningTheStars/Resources/RULES.md).
- [ ] Documentation (`README.md`, `CHANGELOG.md`, `docs/ai-results.md`, or this guide) is updated where behavior or commands changed.
- [ ] UI changes were checked in the running macOS app and include a screenshot in the PR.
- [ ] Changes are surgical, strictly scoped to the linked issue, and leave unrelated files untouched.

## Deployment, artifact storage, and distribution

Releases follow Semantic Versioning (`vX.Y.Z` tags), tracked in [VERSION](VERSION) and [CHANGELOG.md](CHANGELOG.md). Use `make release-prepare RELEASE_BUMP=patch|minor|major` (or `RELEASE_VERSION=x.y.z`) to bump [VERSION](VERSION) and cut [CHANGELOG.md](CHANGELOG.md) with compare links.

Built artifacts are universal (`arm64` + `x86_64`) macOS disk images (`SpanningTheStars-<version>.dmg`) built from a clean `git archive` of `origin/main`, signed with a Developer ID Application certificate (without `--deep`), notarized with Apple (`xcrun notarytool`), stapled, and attached to [GitHub Releases](https://github.com/psenger/spanning-the-stars/releases). Users download the DMG from GitHub Releases, drag **Spanning the Stars** into **Applications**, and launch it.

Publishing uses the `Makefile` release targets (`make release-prepare`, `make release-dmg`, `make release-draft`, `make release`). There is no automated release workflow yet; follow the full runbook in [docs/how-to-deploy-dmg.md](docs/how-to-deploy-dmg.md).

## License and artwork

By contributing, you agree to release your contribution under the [MIT License](LICENSE). Include third-party material only when you have permission to redistribute it, and record the source, license, and required attribution. Keep reference images with unverified permissions in your local workspace.
