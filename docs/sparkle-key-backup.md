# Backing up the Sparkle Ed25519 signing key in Strongbox

This guide explains how to back up the Sparkle 2 Ed25519 private signing key from macOS Keychain into Strongbox, verify the backup, and restore it on a new Mac.

Never commit private keys, exported key files, vault files, or screenshots containing secrets to Git.

## Why this matters

Sparkle verifies every in-app update using an Ed25519 signature matched against `SUPublicEDKey` in the app's `Info.plist`. If the private key is lost, existing installations cannot verify future automatic updates and players must reinstall manually.

## Prerequisites

- macOS with Keychain Access (or the `security` CLI).
- The Sparkle SwiftPM package resolved locally (provides `generate_keys` under `.build/artifacts/sparkle/Sparkle/bin/`).
- Strongbox installed and unlocked.

## 1. Export the private key temporarily

Use the exact Keychain account name used when the key was created (referred to below as `<keychain-account>`). Export to a temporary file with owner-only permissions:

```bash
umask 077
tmp_key="$(mktemp -t sparkle-ed25519.XXXXXX)"
.build/artifacts/sparkle/Sparkle/bin/generate_keys \
  --account "<keychain-account>" \
  -x "$tmp_key"
```

- When prompted by macOS Keychain, allow access for `generate_keys`.
- Do not print the key file contents into a shared terminal log, chat session, or CI log.
- You can inspect only the public key safely with:

```bash
.build/artifacts/sparkle/Sparkle/bin/generate_keys \
  --account "<keychain-account>" \
  -p
```

## 2. Save the entry in Strongbox

1. Open Strongbox and unlock your database.
2. Create a new entry in an appropriate group (for example **Signing Keys** or **Development**).
3. Fill in the fields:
   - **Title:** `<App Name> — Sparkle Ed25519 Signing Key`
   - **Username:** `<keychain-account>`
   - **Password:** paste the contents of `$tmp_key` (for example, copy it directly without displaying it using `pbcopy < "$tmp_key"`).
   - **URL:** `https://github.com/<owner>/<repo>`
   - **Notes:** record the matching `SUPublicEDKey` value (safe to store), the Keychain account name, and the date the backup was verified.
4. Optional: attach `$tmp_key` as a file attachment only if your Strongbox sync and backup policy covers encrypted attachments.
5. Save the Strongbox database and clear the clipboard:

```bash
printf '' | pbcopy
```

## 3. Securely delete the temporary file

Remove the temporary export immediately after verifying the Strongbox entry exists and is saved:

```bash
rm -f "$tmp_key"
unset tmp_key
```

## 4. Verify the backup (recommended)

Without modifying your existing Keychain entry, confirm the stored Strongbox value matches the key by verifying the public key round-trip on a temporary file, or simply re-checking the `Notes` field against `SUPublicEDKey` in `scripts/bundle.sh`.

```bash
umask 077
verify_key="$(mktemp -t sparkle-verify.XXXXXX)"
pbpaste > "$verify_key"
.build/artifacts/sparkle/Sparkle/bin/generate_keys \
  -f "$verify_key" \
  -p
rm -f "$verify_key"
unset verify_key
printf '' | pbcopy
```

Confirm the printed public key matches `SUPublicEDKey` in the app's `Info.plist`.

## 5. Restore on a new Mac

1. Unlock Strongbox and copy the saved Ed25519 private key from the entry's **Password** field.
2. Write it to a restricted temporary file and import it into macOS Keychain:

```bash
umask 077
restore_key="$(mktemp -t sparkle-restore.XXXXXX)"
pbpaste > "$restore_key"
.build/artifacts/sparkle/Sparkle/bin/generate_keys \
  --account "<keychain-account>" \
  -f "$restore_key"
rm -f "$restore_key"
unset restore_key
printf '' | pbcopy
```

3. Verify the restored public key matches `SUPublicEDKey`:

```bash
.build/artifacts/sparkle/Sparkle/bin/generate_keys \
  --account "<keychain-account>" \
  -p
```

## 6. Using the key in CI (optional)

If you later automate signed appcast generation in GitHub Actions:

1. Store the private key value from Strongbox as an encrypted repository or environment secret named `SPARKLE_ED_PRIVATE_KEY` (never in workflow YAML or committed files).
2. Restrict the environment to protected release branches or tags.
3. Pass the key to `generate_appcast` via a short-lived temp file inside the runner's temp directory with `chmod 600`.
