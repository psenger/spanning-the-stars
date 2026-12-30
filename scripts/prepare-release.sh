#!/usr/bin/env bash
set -euo pipefail

REPO_URL="${GITHUB_REPO_URL:-https://github.com/psenger/spanning-the-stars}"

current_version=$(tr -d '[:space:]' < VERSION)
if [[ ! $current_version =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  printf 'Invalid current VERSION file: %s\n' "$current_version" >&2
  exit 1
fi
cur_major=${BASH_REMATCH[1]}
cur_minor=${BASH_REMATCH[2]}
cur_patch=${BASH_REMATCH[3]}

bump=${RELEASE_BUMP:-}
requested=${RELEASE_VERSION:-}

if [[ -z $bump && ( $requested == patch || $requested == minor || $requested == major ) ]]; then
  bump=$requested
  requested=''
fi

if [[ -n $bump && -n $requested ]]; then
  printf '%s\n' 'Set either RELEASE_BUMP (patch|minor|major) or RELEASE_VERSION (x.y.z), not both.' >&2
  exit 1
fi

if [[ -n $bump ]]; then
  case "$bump" in
    major) version="$((cur_major + 1)).0.0" ;;
    minor) version="${cur_major}.$((cur_minor + 1)).0" ;;
    patch) version="${cur_major}.${cur_minor}.$((cur_patch + 1))" ;;
    *)
      printf 'Invalid RELEASE_BUMP "%s". Use patch, minor, or major.\n' "$bump" >&2
      exit 1
      ;;
  esac
else
  version=$requested
fi

if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  printf '%s\n' 'Set a version with make release-prepare RELEASE_BUMP=patch|minor|major or RELEASE_VERSION=x.y.z.' >&2
  exit 1
fi

release_date=$(date +%Y-%m-%d)

scratch=$(mktemp -d)
restore=false
cleanup() {
  if $restore; then
    cp "$scratch/VERSION" VERSION
    cp "$scratch/CHANGELOG.md" CHANGELOG.md
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Backup files that will be updated.
cp VERSION "$scratch/VERSION"
cp CHANGELOG.md "$scratch/CHANGELOG.md"

# Idempotency: if VERSION and CHANGELOG.md already contain this exact version, exit cleanly.
if grep -Fq "## [$version]" CHANGELOG.md; then
  if [[ "$current_version" == "$version" ]]; then
    printf 'VERSION and CHANGELOG.md already contain %s.\n' "$version"
    exit 0
  fi
  printf 'CHANGELOG.md already has a section for %s.\n' "$version" >&2
  exit 1
fi

# Determine whether ## [Unreleased] already contains manual bullet entries.
has_unreleased_entries=false
if awk '
  /^## \[Unreleased\]$/ { unreleased = 1; next }
  /^## / { unreleased = 0 }
  unreleased && /^[[:space:]]*[-*] / { found = 1 }
  END { exit(found ? 0 : 1) }
' CHANGELOG.md; then
  has_unreleased_entries=true
fi

# Compute previous version for compare links (prefer latest v* tag, fall back to current VERSION).
prev_tag=$(git describe --tags --abbrev=0 --match 'v[0-9]*' 2>/dev/null || true)
if [[ -z $prev_tag ]]; then
  prev_tag="v${current_version}"
fi

if $has_unreleased_entries; then
  awk -v version="$version" -v rdate="$release_date" -v prev_tag="$prev_tag" -v repo_url="$REPO_URL" '
    /^## \[Unreleased\]$/ {
      if (++sections > 1) exit 2
      print
      print ""
      print "## [" version "] - " rdate
      next
    }
    /^\[Unreleased\]: / {
      links++
      print "[Unreleased]: " repo_url "/compare/v" version "...HEAD"
      print "[" version "]: " repo_url "/compare/" prev_tag "...v" version
      next
    }
    { print }
    END { if (sections != 1 || links != 1) exit 2 }
  ' CHANGELOG.md > "$scratch/next-changelog" || {
    printf '%s\n' 'CHANGELOG.md must contain exactly one ## [Unreleased] heading and one [Unreleased]: compare link.' >&2
    exit 1
  }
else
  if git rev-parse --verify --quiet "refs/tags/${prev_tag}" >/dev/null; then
    log_range="${prev_tag}..HEAD"
  else
    log_range="HEAD"
  fi

  git log "$log_range" --no-merges --pretty=format:'- %s' \
    | grep -vE '^- (chore\(release\): prepare |Prepare release |first commit$)' \
    > "$scratch/auto-notes.txt" || true

  if [[ ! -s "$scratch/auto-notes.txt" ]]; then
    printf '%s\n' 'No commits found to generate changelog notes. Add at least one entry under ## [Unreleased] in CHANGELOG.md.' >&2
    exit 1
  fi

  awk -v version="$version" -v rdate="$release_date" -v notes_file="$scratch/auto-notes.txt" -v prev_tag="$prev_tag" -v repo_url="$REPO_URL" '
    /^## \[Unreleased\]$/ {
      if (++sections > 1) exit 2
      print
      print ""
      print "## [" version "] - " rdate
      print ""
      while ((getline line < notes_file) > 0) {
        print line
      }
      close(notes_file)
      next
    }
    /^\[Unreleased\]: / {
      links++
      print "[Unreleased]: " repo_url "/compare/v" version "...HEAD"
      print "[" version "]: " repo_url "/compare/" prev_tag "...v" version
      next
    }
    { print }
    END { if (sections != 1 || links != 1) exit 2 }
  ' CHANGELOG.md > "$scratch/next-changelog" || {
    printf '%s\n' 'CHANGELOG.md must contain exactly one ## [Unreleased] heading and one [Unreleased]: compare link.' >&2
    exit 1
  }
fi

restore=true
printf '%s\n' "$version" > VERSION
cp "$scratch/next-changelog" CHANGELOG.md
restore=false

if $has_unreleased_entries; then
  printf 'Prepared %s in VERSION and CHANGELOG.md (from Unreleased entries).\n' "$version"
else
  printf 'Prepared %s in VERSION and auto-generated CHANGELOG.md entries from git log since %s.\n' "$version" "$prev_tag"
fi
