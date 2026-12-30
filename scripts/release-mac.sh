#!/usr/bin/env bash
set -euo pipefail

die() {
  printf '%s\n' "$*" >&2
  exit 1
}

action=${1:-}
case "$action" in
  dmg|draft|publish) ;;
  *) die 'Use make release-dmg, make release-draft, or make release.' ;;
esac

repo=${GITHUB_REPO:-psenger/spanning-the-stars}
ref=${RELEASE_REF:-origin/main}
bundle_id=${BUNDLE_ID:-dev.psenger.SpanningTheStars}
app_name="Spanning the Stars"
exec_name="SpanningTheStars"
root=$(git rev-parse --show-toplevel)
cd "$root"

if [[ $action != dmg ]]; then
  git fetch --no-tags origin main
fi

commit=$(git rev-parse --verify --end-of-options "$ref^{commit}")
if [[ $action != dmg ]]; then
  git merge-base --is-ancestor "$commit" origin/main || die "Release commit $commit has not been merged to origin/main."
fi

version=$(git show "$commit:VERSION" | tr -d '[:space:]')
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "Invalid VERSION at $commit."

tag=v$version
asset=SpanningTheStars-$version.dmg
release_dir="$root/build/distribution/$tag/$commit"
dmg="$release_dir/$asset"
receipt="$release_dir/notary-submission.plist"
profile=(--keychain-profile "${NOTARY_PROFILE:-spanning-notary}")
if [[ -n ${NOTARY_KEYCHAIN:-} ]]; then
  profile+=(--keychain "$NOTARY_KEYCHAIN")
fi

remote_tag_commit() {
  git ls-remote --tags origin "refs/tags/$tag" "refs/tags/$tag^{}" | awk -v tag="refs/tags/$tag" '
    $2 == tag { direct = $1 }
    $2 == tag "^{}" { peeled = $1 }
    END { if (peeled != "") print peeled; else if (direct != "") print direct }
  '
}

release_metadata() {
  gh api --paginate "repos/$repo/releases?per_page=100" \
    --jq ".[] | select(.tag_name == \"$tag\") | [.draft, .target_commitish, .html_url] | @tsv"
}

verify_dmg() {
  codesign --verify --verbose=2 "$1"
  xcrun stapler validate "$1"
  spctl --assess --type open --context context:primary-signature --verbose "$1"
}

download_asset() {
  local output=$1
  gh release download "$tag" --repo "$repo" --pattern "$asset" --output "$output"
  verify_dmg "$output"
  if [[ -f $dmg ]]; then
    cmp -s "$dmg" "$output" || die "GitHub's $asset differs from the local release artifact."
  fi
}

check_remote_release() {
  local current_tag_commit draft target url
  current_tag_commit=$(remote_tag_commit)
  [[ -z $current_tag_commit || $current_tag_commit == "$commit" ]] || die "$tag already points to $current_tag_commit."

  existing=$(release_metadata)
  if [[ -n $existing ]]; then
    IFS=$'\t' read -r draft target url <<< "$existing"
    if [[ $draft == false ]]; then
      [[ $current_tag_commit == "$commit" ]] || die "The published release tag does not resolve to $commit."
      download_asset "$scratch/published.dmg"
      printf '%s is already published and verified.\n%s\n' "$tag" "$url"
      exit 0
    fi
    [[ $target == "$commit" || $current_tag_commit == "$commit" ]] || \
      die "The $tag draft targets $target. To resume it, use RELEASE_REF=$target."
  fi
}

mkdir -p "$release_dir"
lock="$release_dir/.lock"
mkdir "$lock" || die "A release task is already using $release_dir."
scratch=''
cleanup() {
  if [[ -n $scratch ]]; then rm -rf "$scratch"; fi
  rmdir "$lock"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
scratch=$(mktemp -d "$release_dir/work.XXXXXX")

existing=''
if [[ $action != dmg ]]; then
  remote_commit=$(gh api "repos/$repo/commits/$commit" --jq .sha)
  [[ $commit == "$remote_commit" ]] || die "GitHub does not have release commit $commit."
  check_remote_release
fi

if [[ ! -f $dmg ]]; then
  if ! xcrun notarytool history "${profile[@]}" --output-format plist >/dev/null; then
    die 'Set up the Apple notarization profile first. See docs/how-to-deploy-dmg.md.'
  fi
  identity_list=$(security find-identity -v -p codesigning)
  identities=$(awk '/"Developer ID Application:/ { print $2 }' <<< "$identity_list")
  identity=${SIGNING_IDENTITY:-$identities}
  [[ $identity =~ ^[[:xdigit:]]{40}$ ]] && grep -Fxiq "$identity" <<< "$identities" || \
    die 'Install a Developer ID Application identity. If there are several, set SIGNING_IDENTITY to its fingerprint.'

  source_dir="$scratch/source"
  package_dir="$scratch/package"
  mkdir "$source_dir" "$package_dir"
  git archive "$commit" | tar -xf - -C "$source_dir"
  (
    cd "$source_dir"
    APP_VERSION="$version" \
    BUNDLE_ID="$bundle_id" \
    UNIVERSAL=1 \
    SKIP_SIGNING=1 \
    OUTPUT_DIR="$package_dir" \
      /bin/bash scripts/bundle.sh release
  )
  app="$package_dir/$app_name.app"
  plist="$app/Contents/Info.plist"
  [[ $(plutil -extract CFBundleShortVersionString raw "$plist") == "$version" ]] || die 'Built app version does not match VERSION.'
  [[ $(plutil -extract CFBundleIdentifier raw "$plist") == "$bundle_id" ]] || die 'Built app has an unexpected bundle ID.'
  [[ $(plutil -extract CFBundleDisplayName raw "$plist") == "$app_name" ]] || die 'Built app display name does not match expected app name.'
  [[ -f "$app/Contents/PkgInfo" ]] || die 'Built app is missing Contents/PkgInfo.'
  lipo "$app/Contents/MacOS/$exec_name" -verify_arch arm64
  lipo "$app/Contents/MacOS/$exec_name" -verify_arch x86_64
  if [[ -d "$app/Contents/Frameworks" ]]; then
    find "$app/Contents/Frameworks" -depth \( -name "*.framework" -o -name "*.dylib" -o -name "*.xpc" -o -name "*.app" \) -print0 | \
      while IFS= read -r -d '' nested; do
        codesign --force --options runtime --timestamp --sign "$identity" "$nested"
      done
  fi
  codesign --force --options runtime --timestamp --sign "$identity" "$app"
  codesign --verify --deep --strict --verbose=2 "$app"
  ln -s /Applications "$package_dir/Applications"
  hdiutil create -volname "$app_name" -srcfolder "$package_dir" -ov -format UDZO "$scratch/$asset"
  codesign --timestamp --sign "$identity" --identifier "$bundle_id.dmg" "$scratch/$asset"
  mv "$scratch/$asset" "$dmg"
fi

codesign --verify --verbose=2 "$dmg"
if ! xcrun stapler validate "$dmg" >/dev/null 2>&1; then
  digest=$(shasum -a 256 "$dmg" | awk '{print $1}')
  if [[ ! -f $receipt ]]; then
    printf 'Submitting %s to Apple.\n' "$asset"
    xcrun notarytool submit "$dmg" "${profile[@]}" --output-format plist > "$scratch/notary-submission.plist"
    plutil -insert sha256 -string "$digest" "$scratch/notary-submission.plist"
    mv "$scratch/notary-submission.plist" "$receipt"
  fi
  [[ $(plutil -extract sha256 raw -o - "$receipt") == "$digest" ]] || die 'The signed DMG changed after it was submitted to Apple.'
  submission_id=$(plutil -extract id raw -o - "$receipt")
  printf 'Waiting for Apple notarization %s.\n' "$submission_id"
  xcrun notarytool wait "$submission_id" "${profile[@]}" --timeout 15m --output-format plist > "$scratch/notary-result.plist"
  status=$(plutil -extract status raw -o - "$scratch/notary-result.plist")
  if [[ $status != Accepted ]]; then
    xcrun notarytool log "$submission_id" "${profile[@]}" "$release_dir/notary-log.json"
    die "Apple returned $status. See $release_dir/notary-log.json."
  fi
  xcrun stapler staple "$dmg"
fi
verify_dmg "$dmg"
printf 'Verified DMG from %s\n' "$commit"
shasum -a 256 "$dmg"
if [[ $action == dmg ]]; then exit 0; fi

notes="$scratch/notes.md"
notes_option=(--generate-notes)
if git cat-file -e "$commit:CHANGELOG.md" 2>/dev/null; then
  git show "$commit:CHANGELOG.md" | awk -v heading="## [$version]" '
    index($0, heading) == 1 { active = 1; next }
    active && /^## / { exit }
    active { print }
  ' > "$notes"
  grep -q '[^[:space:]]' "$notes" || die "Add a [$version] section with release notes to CHANGELOG.md."
  notes_option=(--notes-file "$notes")
fi

check_remote_release
if [[ -z $existing ]]; then
  gh release create "$tag" --repo "$repo" --target "$commit" --title "$app_name $version" --draft "${notes_option[@]}"
elif [[ -s $notes ]]; then
  gh release edit "$tag" --repo "$repo" --notes-file "$notes"
fi

uploaded=$(gh release view "$tag" --repo "$repo" --json assets \
  --jq ".assets[] | select(.name == \"$asset\") | .name")
if [[ -z $uploaded ]]; then
  gh release upload "$tag" "$dmg" --repo "$repo"
fi
download_asset "$scratch/draft.dmg"
if [[ $action == publish ]]; then
  check_remote_release
  [[ -n $existing ]] || die "$tag no longer has a GitHub draft."
  gh release edit "$tag" --repo "$repo" --target "$commit" --draft=false
  [[ $(remote_tag_commit) == "$commit" ]] || die "GitHub has not resolved $tag to $commit."
  published=$(gh release view "$tag" --repo "$repo" --json isDraft --jq .isDraft)
  [[ $published == false ]] || die "$tag is still a draft."
  download_asset "$scratch/published.dmg"
fi
gh release view "$tag" --repo "$repo" --json url --jq .url
