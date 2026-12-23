#!/usr/bin/env bash
# scripts/update_app_version.sh
# Synchronized Cross-Platform (Android <-> iOS) Version & Build Number Bumper
#
# Computes a unified global monotonic build floor across:
#   - Google Play Developer API (Prod + UAT) when a local Play Store key exists
#   - App Store Connect API (Prod + UAT) when local ASC credentials exist
#   - Local and remote Git release tags matching v*+*
#   - Current +N build number in pubspec.yaml
#
# Usage:
#   ./scripts/update_app_version.sh 1.0.1             # Bump semver + auto-sync build number
#   ./scripts/update_app_version.sh --build           # Keep semver + bump synced build number
#   ./scripts/update_app_version.sh 1.0.1+46          # Explicit build (validated >= floor)
#   ./scripts/update_app_version.sh --dry-run 1.0.1   # Preview calculation without modifying pubspec.yaml
#   ./scripts/update_app_version.sh --force 1.0.1+5   # Override floor validation for explicit build

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

usage() {
  cat <<'EOF'
Synchronized Cross-Platform Version & Build Bumper (Android <-> iOS)
--------------------------------------------------------------------
Usage:
  ./scripts/update_app_version.sh <X.Y.Z> [--dry-run]
  ./scripts/update_app_version.sh --build [--dry-run]
  ./scripts/update_app_version.sh <X.Y.Z+N> [--force] [--dry-run]

Options:
  --build      Keep current semver in pubspec.yaml and bump to the next synced build number
  --dry-run    Calculate and display the floor breakdown without modifying pubspec.yaml
  --force      Allow an explicit +N build number below the computed synchronized floor
  -h, --help   Show this usage guide

Examples:
  ./scripts/update_app_version.sh 1.0.1
  ./scripts/update_app_version.sh --build
  ./scripts/update_app_version.sh 1.0.1+46
  ./scripts/update_app_version.sh --dry-run 1.0.1
EOF
}

BUMP_BUILD_ONLY=false
DRY_RUN=false
FORCE=false
VERSION_ARG=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --build)
      BUMP_BUILD_ONLY=true
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --force)
      FORCE=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      echo "Error: Unknown option '$1'." >&2
      echo "" >&2
      usage >&2
      exit 1
      ;;
    *)
      if [ -n "$VERSION_ARG" ]; then
        echo "Error: Unexpected extra argument '$1'." >&2
        echo "" >&2
        usage >&2
        exit 1
      fi
      VERSION_ARG="$1"
      shift
      ;;
  esac
done

if [ "$BUMP_BUILD_ONLY" = true ] && [ -n "$VERSION_ARG" ]; then
  echo "Error: Cannot combine --build with an explicit version argument ('$VERSION_ARG')." >&2
  exit 1
fi

if [ "$BUMP_BUILD_ONLY" = false ] && [ -z "$VERSION_ARG" ]; then
  usage >&2
  exit 1
fi

if [ ! -f "$ROOT_DIR/pubspec.yaml" ]; then
  echo "Error: pubspec.yaml not found in $ROOT_DIR." >&2
  exit 1
fi

sedi() {
  if [[ "$OSTYPE" == "darwin"* ]]; then
    sed -i '' "$@"
  else
    sed -i "$@"
  fi
}

# ------------------------------------------------------------------------------
# 1. App & Package Metadata Discovery
# ------------------------------------------------------------------------------
APP_NAME=$(grep '^name:' "$ROOT_DIR/pubspec.yaml" 2>/dev/null | awk '{print $2}' | tr -d '[:space:]' || true)
APP_SLUG=$(grep -E "defaultAppSlug[[:space:]]*=" "$ROOT_DIR/lib/config/app.config.dart" 2>/dev/null \
  | head -n 1 | sed -E "s/.*['\"]([^'\"]+)['\"].*/\1/" | tr -d '[:space:]' || true)
if [ -z "$APP_SLUG" ]; then
  APP_SLUG="${APP_NAME%_mobile}"
  APP_SLUG="${APP_SLUG%-mobile}"
fi

PACKAGE_BASE=$(grep -E 'namespace[[:space:]]*=' "$ROOT_DIR/android/app/build.gradle.kts" 2>/dev/null \
  | head -n 1 | sed -E 's/.*namespace[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/' | tr -d '[:space:]' || true)

# ------------------------------------------------------------------------------
# 2. Parse Current pubspec.yaml Version & Requested Target
# ------------------------------------------------------------------------------
RAW_CURRENT=$(grep -E '^version:' "$ROOT_DIR/pubspec.yaml" | head -n 1 | sed -E 's/^version:[[:space:]]*//' | tr -d '[:space:]' || true)
CURRENT_VERSION=""
PUBSPEC_BUILD=0

if [[ "$RAW_CURRENT" =~ ^([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)$ ]]; then
  CURRENT_VERSION="${BASH_REMATCH[1]}"
  PUBSPEC_BUILD=$((10#${BASH_REMATCH[2]}))
elif [[ "$RAW_CURRENT" =~ ^([0-9]+\.[0-9]+\.[0-9]+)$ ]]; then
  CURRENT_VERSION="${BASH_REMATCH[1]}"
  PUBSPEC_BUILD=0
fi

TARGET_VERSION=""
EXPLICIT_BUILD=""

if [ "$BUMP_BUILD_ONLY" = true ]; then
  if [ -z "$CURRENT_VERSION" ]; then
    echo "Error: Current pubspec.yaml version ('$RAW_CURRENT') does not contain a valid X.Y.Z semver." >&2
    echo "Pass an explicit version instead, for example: ./scripts/update_app_version.sh 1.0.1" >&2
    exit 1
  fi
  TARGET_VERSION="$CURRENT_VERSION"
elif [[ "$VERSION_ARG" =~ ^([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)$ ]]; then
  TARGET_VERSION="${BASH_REMATCH[1]}"
  EXPLICIT_BUILD=$((10#${BASH_REMATCH[2]}))
  if [ "$EXPLICIT_BUILD" -lt 1 ]; then
    echo "Error: Explicit build number must be >= 1 (received '$VERSION_ARG')." >&2
    exit 1
  fi
elif [[ "$VERSION_ARG" =~ ^([0-9]+\.[0-9]+\.[0-9]+)$ ]]; then
  TARGET_VERSION="${BASH_REMATCH[1]}"
else
  echo "Error: Invalid version format '$VERSION_ARG'." >&2
  echo "Expected X.Y.Z (e.g. 1.0.1) or X.Y.Z+N (e.g. 1.0.1+46)." >&2
  exit 1
fi

# ------------------------------------------------------------------------------
# 3. Compute Unified Global Floor Across Prod + UAT (Play, ASC, Git Tags, pubspec)
# ------------------------------------------------------------------------------
PACKAGES=()
if [ -n "$PACKAGE_BASE" ]; then
  PACKAGES=("$PACKAGE_BASE" "${PACKAGE_BASE}.uat")
fi

# 3a. Google Play Store floor (Prod + UAT)
PLAY_MAX=0
PLAY_KEY_PATH="${PLAY_STORE_JSON_KEY_PATH:-}"
if [ -z "$PLAY_KEY_PATH" ]; then
  for candidate in \
    "$ROOT_DIR/android/keystores/${APP_SLUG}-play-store-key.json" \
    "$ROOT_DIR/android/keystores/play-store-key.json" \
    "$ROOT_DIR/keystores/${APP_SLUG}-play-store-key.json" \
    "$ROOT_DIR/../keystores/${APP_SLUG}-play-store-key.json"; do
    if [ -f "$candidate" ]; then
      PLAY_KEY_PATH="$candidate"
      break
    fi
  done
fi

PLAY_DETAILS=()
PLAY_NOTE="skipped: no local Play Store key"
if [ -n "$PLAY_KEY_PATH" ] && [ -f "$PLAY_KEY_PATH" ]; then
  if command -v ruby >/dev/null 2>&1 && [ -f "$SCRIPT_DIR/upload_play_store.rb" ] && [ "${#PACKAGES[@]}" -gt 0 ]; then
    PLAY_QUERIED=0
    for pkg in "${PACKAGES[@]}"; do
      rc=0
      next_code=$(ruby "$SCRIPT_DIR/upload_play_store.rb" \
        --key "$PLAY_KEY_PATH" \
        --package "$pkg" \
        --next-version-code 2>/dev/null) || rc=$?
      if [ "$rc" -eq 0 ] && [[ "$next_code" =~ ^[0-9]+$ ]] && [ "$next_code" -ge 1 ]; then
        pkg_max=$((10#$next_code - 1))
        PLAY_QUERIED=$((PLAY_QUERIED + 1))
        PLAY_DETAILS+=("${pkg}=${pkg_max}")
        if [ "$pkg_max" -gt "$PLAY_MAX" ]; then
          PLAY_MAX="$pkg_max"
        fi
      else
        PLAY_DETAILS+=("${pkg}=unavailable")
      fi
    done
    if [ "$PLAY_QUERIED" -gt 0 ]; then
      PLAY_NOTE="${PLAY_DETAILS[*]}"
    else
      PLAY_NOTE="skipped: Play Store query unavailable (${PLAY_DETAILS[*]})"
    fi
  else
    PLAY_NOTE="skipped: ruby or upload_play_store.rb unavailable"
  fi
fi

# 3b. App Store Connect floor (Prod + UAT)
ASC_MAX=0
ASC_DETAILS=()
ASC_NOTE="skipped: no local App Store Connect credentials"
if command -v python3 >/dev/null 2>&1 && [ -f "$SCRIPT_DIR/query_app_store_build.py" ] && [ "${#PACKAGES[@]}" -gt 0 ]; then
  ASC_QUERIED=0
  ASC_MISSING_CREDS=false
  for pkg in "${PACKAGES[@]}"; do
    rc=0
    pkg_max=$(python3 "$SCRIPT_DIR/query_app_store_build.py" \
      --bundle-id "$pkg" \
      --max-global 2>/dev/null) || rc=$?
    if [ "$rc" -eq 0 ] && [[ "$pkg_max" =~ ^[0-9]+$ ]]; then
      pkg_num=$((10#$pkg_max))
      ASC_QUERIED=$((ASC_QUERIED + 1))
      ASC_DETAILS+=("${pkg}=${pkg_num}")
      if [ "$pkg_num" -gt "$ASC_MAX" ]; then
        ASC_MAX="$pkg_num"
      fi
    elif [ "$rc" -eq 2 ]; then
      ASC_MISSING_CREDS=true
      break
    else
      ASC_DETAILS+=("${pkg}=unavailable")
    fi
  done

  if [ "$ASC_MISSING_CREDS" = true ]; then
    ASC_NOTE="skipped: no local App Store Connect credentials"
  elif [ "$ASC_QUERIED" -gt 0 ]; then
    ASC_NOTE="${ASC_DETAILS[*]}"
  else
    ASC_NOTE="skipped: App Store Connect query unavailable (${ASC_DETAILS[*]})"
  fi
fi

# 3c. Git tags floor (all local/remote v*+* tags)
TAG_MAX=0
TAG_MAX_NAME=""
TAG_NOTE="skipped: not a git repository"
if command -v git >/dev/null 2>&1 && git rev-parse --git-dir >/dev/null 2>&1; then
  HAS_REMOTE=false
  if git remote 2>/dev/null | grep -q .; then
    HAS_REMOTE=true
  fi

  ALL_TAGS=""
  if [ "$DRY_RUN" = true ]; then
    # Keep dry-run strictly read-only: inspect local tags plus ls-remote without writing refs
    LOCAL_TAGS=$(git tag -l 'v*+*' 2>/dev/null || true)
    REMOTE_TAGS=""
    if [ "$HAS_REMOTE" = true ]; then
      REMOTE_TAGS=$(GIT_TERMINAL_PROMPT=0 git ls-remote --tags --refs origin 'refs/tags/v*+*' 2>/dev/null \
        | awk '{print $2}' | sed 's|^refs/tags/||' || true)
    fi
    ALL_TAGS=$(printf '%s\n%s\n' "$LOCAL_TAGS" "$REMOTE_TAGS")
  else
    if [ "$HAS_REMOTE" = true ]; then
      GIT_TERMINAL_PROMPT=0 git fetch --tags --quiet 2>/dev/null || true
    fi
    ALL_TAGS=$(git tag -l 'v*+*' 2>/dev/null || true)
  fi

  TAG_COUNT=0
  while IFS= read -r tag; do
    [ -z "$tag" ] && continue
    TAG_COUNT=$((TAG_COUNT + 1))
    suffix="${tag##*+}"
    if [[ "$suffix" =~ ^[0-9]+$ ]]; then
      tag_num=$((10#$suffix))
      if [ "$tag_num" -gt "$TAG_MAX" ]; then
        TAG_MAX="$tag_num"
        TAG_MAX_NAME="$tag"
      fi
    fi
  done <<< "$ALL_TAGS"

  if [ -n "$TAG_MAX_NAME" ]; then
    TAG_NOTE="highest tag: ${TAG_MAX_NAME}"
  elif [ "$TAG_COUNT" -eq 0 ]; then
    TAG_NOTE="no v*+* tags found"
  else
    TAG_NOTE="no numeric build suffix tags found"
  fi
fi

# 3d. Unified floor & synced build calculation
FLOOR_MAX="$PUBSPEC_BUILD"
[ "$PLAY_MAX" -gt "$FLOOR_MAX" ] && FLOOR_MAX="$PLAY_MAX"
[ "$ASC_MAX" -gt "$FLOOR_MAX" ] && FLOOR_MAX="$ASC_MAX"
[ "$TAG_MAX" -gt "$FLOOR_MAX" ] && FLOOR_MAX="$TAG_MAX"
SYNCED_BUILD=$((FLOOR_MAX + 1))

# ------------------------------------------------------------------------------
# 4. Print Floor Breakdown & Validate Explicit Build Override
# ------------------------------------------------------------------------------
echo "============================================================"
echo "Cross-Platform Version & Build Sync (${PACKAGE_BASE:-unknown})"
echo "============================================================"
echo "  play_max      : ${PLAY_MAX} (${PLAY_NOTE})"
echo "  asc_max       : ${ASC_MAX} (${ASC_NOTE})"
echo "  tag_max       : ${TAG_MAX} (${TAG_NOTE})"
echo "  pubspec_build : ${PUBSPEC_BUILD} (current pubspec.yaml: ${RAW_CURRENT:-none})"
echo "------------------------------------------------------------"
echo "  synced_build  : max(${PLAY_MAX}, ${ASC_MAX}, ${TAG_MAX}, ${PUBSPEC_BUILD}) + 1 = ${SYNCED_BUILD}"

TARGET_BUILD="$SYNCED_BUILD"
if [ -n "$EXPLICIT_BUILD" ]; then
  if [ "$EXPLICIT_BUILD" -lt "$SYNCED_BUILD" ]; then
    if [ "$FORCE" = true ]; then
      echo "⚠️ Warning: --force set. Explicit build ${EXPLICIT_BUILD} is below synced floor ${SYNCED_BUILD}."
      TARGET_BUILD="$EXPLICIT_BUILD"
    else
      echo "------------------------------------------------------------"
      echo "❌ Error: Explicit build number ${EXPLICIT_BUILD} is below the synchronized floor (${SYNCED_BUILD})." >&2
      echo "   Use a build number >= ${SYNCED_BUILD}, omit '+${EXPLICIT_BUILD}' to auto-compute ${SYNCED_BUILD}, or pass --force." >&2
      exit 1
    fi
  else
    TARGET_BUILD="$EXPLICIT_BUILD"
    echo "  explicit_build: ${TARGET_BUILD} (validated >= floor ${SYNCED_BUILD})"
  fi
fi

NEW_FULL_VERSION="${TARGET_VERSION}+${TARGET_BUILD}"
echo "  target_version: ${NEW_FULL_VERSION}"
echo "============================================================"

if [ "$DRY_RUN" = true ]; then
  echo "🧪 [dry-run] pubspec.yaml was not modified (would write: version: ${NEW_FULL_VERSION})."
  exit 0
fi

if ! grep -q -E '^version:' "$ROOT_DIR/pubspec.yaml"; then
  echo "❌ Error: Could not find a '^version:' line in pubspec.yaml." >&2
  exit 1
fi

sedi -E "s/^version:[[:space:]]*.*/version: ${NEW_FULL_VERSION}/" "$ROOT_DIR/pubspec.yaml"

echo "✅ Version updated in pubspec.yaml: ${RAW_CURRENT:-none} -> ${NEW_FULL_VERSION}"
