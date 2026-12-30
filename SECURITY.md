# Security policy

Thank you for helping keep Spanning the Stars and its players safe.

## Supported versions

Security fixes are released for the latest published version of Spanning the Stars. Earlier releases are not patched.

| Version | Supported |
| --- | --- |
| 1.1.x | Yes |
| < 1.1.0 | No |

## Reporting a vulnerability

Do not open a public GitHub issue for security vulnerabilities.

Instead, report vulnerabilities privately through [GitHub Security Advisories](https://github.com/psenger/spanning-the-stars/security/advisories/new). Include:

- A clear description of the issue and its potential impact.
- Steps to reproduce the issue, plus the macOS version and app version or commit hash.
- Any relevant logs, crash reports, or screenshots (review diagnostic replay logs before sharing, because they can contain game state).

If you cannot use GitHub Security Advisories, contact the repository owner privately via GitHub (`@psenger`).

## What to expect

Because this is a small, maintainer-run project, response times are best-effort. You can generally expect:

- An initial acknowledgment when the report is reviewed.
- A follow-up assessment covering whether the issue is in scope and how it will be fixed or mitigated.
- Credit in the release notes or advisory if you would like it, once a fix is published.

## Scope

Spanning the Stars is an offline native macOS app with no server backend, user accounts, or third-party Swift dependencies. Reports are most relevant when they involve:

- The bundled macOS app, signing, notarization, or release artifacts.
- Local file handling for saved games, autosaves, or diagnostic replay logs.
- Unsafe parsing or handling of repo scripts, resources, or bundled help/codex assets.
- Supply-chain or CI/CD configuration issues in this repository.
