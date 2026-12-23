#!/usr/bin/env bash
# scripts/release_ios.sh
# Automated local iOS build and TestFlight deployment via App Store Connect API
# Usage: ./scripts/release_ios.sh [prod|uat] [--build-only] [--validate-only] [--build-number <num>]
# Example: ./scripts/release_ios.sh prod --build-only

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

if [[ "$OSTYPE" != "darwin"* ]]; then
  echo "❌ Error: iOS release builds must be run on macOS with Xcode installed."
  exit 1
fi

TARGET_ENV="prod"
BUILD_ONLY=false
VALIDATE_ONLY=false
SKIP_PREFLIGHT=false
BUILD_NUMBER_OVERRIDE="${BUILD_NUMBER:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    uat)
      TARGET_ENV="uat"
      shift
      ;;
    prod)
      TARGET_ENV="prod"
      shift
      ;;
    --build-only)
      BUILD_ONLY=true
      shift
      ;;
    --validate-only)
      VALIDATE_ONLY=true
      shift
      ;;
    --skip-preflight)
      SKIP_PREFLIGHT=true
      shift
      ;;
    --build-number)
      BUILD_NUMBER_OVERRIDE="$2"
      shift 2
      ;;
    -h|--help)
      echo "🍎 iOS Release & TestFlight Publisher"
      echo "------------------------------------------------------------"
      echo "Usage: ./scripts/release_ios.sh [prod|uat] [--build-only] [--validate-only] [--build-number <num>] [--skip-preflight]"
      echo ""
      echo "Options:"
      echo "  prod                  Build using .env.prod (default)"
      echo "  uat                   Build using .env.uat"
      echo "  --build-only          Compile IPA and prepare release artifact without uploading"
      echo "  --validate-only       Validate IPA with App Store Connect without uploading"
      echo "  --skip-preflight      Bypass fast-fail preflight readiness checks"
      echo "  --build-number <num>  Override build number (auto-syncs pubspec, HEAD tag & ASC when omitted)"
      exit 0
      ;;
    *)
      shift
      ;;
  esac
done

APP_NAME=$(grep '^name:' "$ROOT_DIR/pubspec.yaml" 2>/dev/null | awk '{print $2}' | tr -d '[:space:]' || true)
APP_SLUG=$(grep -E "defaultAppSlug[[:space:]]*=" "$ROOT_DIR/lib/config/app.config.dart" 2>/dev/null \
  | head -n 1 | sed -E "s/.*['\"]([^'\"]+)['\"].*/\1/" | tr -d '[:space:]' || true)
if [ -z "$APP_SLUG" ]; then
  APP_SLUG="${APP_NAME%_mobile}"
  APP_SLUG="${APP_SLUG%-mobile}"
fi

DEFAULT_APP_BASE=$(grep -E "defaultAppName[[:space:]]*=" "$ROOT_DIR/lib/config/app.config.dart" 2>/dev/null \
  | head -n 1 | sed -E "s/.*['\"]([^'\"]+)['\"].*/\1/" || true)
if [ -z "$DEFAULT_APP_BASE" ]; then
  DEFAULT_APP_BASE=$(grep '^description:' "$ROOT_DIR/pubspec.yaml" 2>/dev/null \
    | sed 's/^description:[[:space:]]*//' | cut -d'#' -f1 | xargs || true)
fi
[ -z "$DEFAULT_APP_BASE" ] && DEFAULT_APP_BASE="${APP_SLUG}"

PACKAGE_BASE=$(grep -E 'namespace[[:space:]]*=' "$ROOT_DIR/android/app/build.gradle.kts" 2>/dev/null \
  | head -n 1 | sed -E 's/.*namespace[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/' | tr -d '[:space:]' || true)

APP_DISPLAY_NAME="$DEFAULT_APP_BASE"
PACKAGE_NAME="$PACKAGE_BASE"
if [ "$TARGET_ENV" = "uat" ]; then
  PACKAGE_NAME="${PACKAGE_BASE}.uat"
  APP_DISPLAY_NAME="${DEFAULT_APP_BASE} UAT"
fi

BUILD_BANNER=$(echo "$APP_DISPLAY_NAME iOS Release & TestFlight Deployer" | tr '[:lower:]' '[:upper:]')
echo "============================================================"
echo "🍎  $BUILD_BANNER"
echo "============================================================"
echo "🎯 Target Environment: $TARGET_ENV"
echo "📦 Build Only:         $BUILD_ONLY"
echo "🔍 Validate Only:      $VALIDATE_ONLY"

# 1. Read app version from pubspec.yaml and sync with any Android CI tag on HEAD
RAW_VERSION=$(grep '^version:' pubspec.yaml | sed 's/version: //' | tr -d '[:space:]')
VERSION_NAME=$(echo "$RAW_VERSION" | cut -d'+' -f1)
BASE_BUILD=$(echo "$RAW_VERSION" | cut -d'+' -f2)
if ! [[ "$BASE_BUILD" =~ ^[0-9]+$ ]] || [ "$BASE_BUILD" -lt 1 ]; then
  BASE_BUILD=1
fi

if [ "$TARGET_ENV" = "uat" ]; then
  TAG_PREFIX="v${VERSION_NAME}-uat+"
else
  TAG_PREFIX="v${VERSION_NAME}+"
fi

TARGET_CANDIDATE="$BASE_BUILD"
if [ -n "$BUILD_NUMBER_OVERRIDE" ]; then
  BUILD_NUMBER="$BUILD_NUMBER_OVERRIDE"
  echo "🔢 Build Number Override: $BUILD_NUMBER"
else
  HEAD_TAG_BUILD=0
  HEAD_TAG_NAME=""
  if command -v git >/dev/null 2>&1 && git rev-parse --git-dir >/dev/null 2>&1; then
    GIT_TERMINAL_PROMPT=0 git fetch --tags --quiet 2>/dev/null || true
    HEAD_TAGS="$(git tag --points-at HEAD "${TAG_PREFIX}*" 2>/dev/null || true)"
    if [ -n "$HEAD_TAGS" ]; then
      while IFS= read -r tag; do
        [ -z "$tag" ] && continue
        suffix="${tag#"$TAG_PREFIX"}"
        if [[ "$suffix" =~ ^[0-9]+$ ]]; then
          tag_num=$((10#$suffix))
          if [ "$tag_num" -gt "$HEAD_TAG_BUILD" ]; then
            HEAD_TAG_BUILD="$tag_num"
            HEAD_TAG_NAME="$tag"
          fi
        fi
      done <<EOF
$HEAD_TAGS
EOF
    fi
  fi

  if [ "$HEAD_TAG_BUILD" -gt "$TARGET_CANDIDATE" ]; then
    TARGET_CANDIDATE="$HEAD_TAG_BUILD"
    echo "🔗 Synced candidate build from Android HEAD tag (${HEAD_TAG_NAME}): Build ${TARGET_CANDIDATE} [pubspec: ${BASE_BUILD}]"
  fi
  BUILD_NUMBER="$TARGET_CANDIDATE"
fi

echo "🏷️ App Version:        v${VERSION_NAME} (Build ${BUILD_NUMBER})"
echo "📦 Target Package:     $PACKAGE_NAME"
echo "📱 App Display Name:   $APP_DISPLAY_NAME"
echo "------------------------------------------------------------"

# 1.1 Fast-fail pre-flight readiness verification
if [ "$SKIP_PREFLIGHT" = false ] && [ -x "$SCRIPT_DIR/preflight_check.sh" ]; then
  PREFLIGHT_ARGS=("$TARGET_ENV")
  [ "$BUILD_ONLY" = true ] && PREFLIGHT_ARGS+=("--build-only")
  if ! "$SCRIPT_DIR/preflight_check.sh" ios "${PREFLIGHT_ARGS[@]}"; then
    echo "❌ iOS Release aborted: Pre-flight readiness checks failed."
    echo "💡 Fix the reported issues above or pass --skip-preflight to force compilation."
    exit 1
  fi
fi

# 2. Check environment file
ENV_FILE=".env.${TARGET_ENV}"
if [ ! -f "$ENV_FILE" ]; then
  echo "⚠️ Warning: $ENV_FILE not found! Creating from .env.example..."
  if [ -f ".env.example" ]; then
    cp .env.example "$ENV_FILE"
  else
    touch "$ENV_FILE"
  fi
fi

# 3. Check App Store Connect credentials if uploading or validating
if [ "$BUILD_ONLY" = false ]; then
  CREDS_FILE="$HOME/.appstoreconnect/credentials"
  if [ -f "$CREDS_FILE" ]; then
    # shellcheck disable=SC1090
    source "$CREDS_FILE"
  elif [ -f "$ROOT_DIR/.env.appstore" ]; then
    # shellcheck disable=SC1091
    source "$ROOT_DIR/.env.appstore"
  fi

  APP_STORE_KEY_ID="${APP_STORE_KEY_ID:-}"
  APP_STORE_ISSUER_ID="${APP_STORE_ISSUER_ID:-}"

  # Auto-discover Key ID from private_keys directory if not set
  if [ -z "$APP_STORE_KEY_ID" ]; then
    KEY_PATH=$(find "$HOME/.appstoreconnect/private_keys" "$HOME/.private_keys" -name "AuthKey_*.p8" 2>/dev/null | head -n 1 || true)
    if [ -n "$KEY_PATH" ]; then
      APP_STORE_KEY_ID=$(basename "$KEY_PATH" | sed -E 's/AuthKey_(.*)\.p8/\1/')
      echo "🔑 Auto-detected App Store Connect Key ID: $APP_STORE_KEY_ID"
    fi
  fi

  if [ -z "$APP_STORE_KEY_ID" ] || [ -z "$APP_STORE_ISSUER_ID" ]; then
    echo "⚠️ App Store Connect API Credentials missing."
    echo "   Provide them as environment variables, or save them in ~/.appstoreconnect/credentials:"
    echo "     export APP_STORE_KEY_ID=\"XXXXXXXXXX\""
    echo "     export APP_STORE_ISSUER_ID=\"xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx\""
    echo ""
    [ -z "$APP_STORE_KEY_ID" ] && read -r -p "Enter App Store Connect Key ID (10 chars): " APP_STORE_KEY_ID
    [ -z "$APP_STORE_ISSUER_ID" ] && read -r -p "Enter App Store Connect Issuer ID (UUID): " APP_STORE_ISSUER_ID

    if [ -n "$APP_STORE_KEY_ID" ] && [ -n "$APP_STORE_ISSUER_ID" ]; then
      read -r -p "Save to ~/.appstoreconnect/credentials for future builds? (y/N): " SAVE_CREDS
      if [[ "$SAVE_CREDS" =~ ^[Yy]$ ]]; then
        mkdir -p "$HOME/.appstoreconnect"
        cat <<EOF > "$CREDS_FILE"
export APP_STORE_KEY_ID="$APP_STORE_KEY_ID"
export APP_STORE_ISSUER_ID="$APP_STORE_ISSUER_ID"
EOF
        chmod 600 "$CREDS_FILE"
        echo "✅ Saved to $CREDS_FILE (strictly local, chmod 600)."
      fi
    fi
  fi

  if [ -z "$APP_STORE_KEY_ID" ] || [ -z "$APP_STORE_ISSUER_ID" ]; then
    echo "❌ Missing credentials. Run with '--build-only' to skip TestFlight upload."
    exit 1
  fi

  # Verify private key file in standard locations
  KEY_FILE="$HOME/.appstoreconnect/private_keys/AuthKey_${APP_STORE_KEY_ID}.p8"
  ALT_KEY_FILE="$HOME/.private_keys/AuthKey_${APP_STORE_KEY_ID}.p8"

  if [ ! -f "$KEY_FILE" ] && [ ! -f "$ALT_KEY_FILE" ]; then
    echo "❌ Error: Private key file AuthKey_${APP_STORE_KEY_ID}.p8 not found!"
    echo "   Please place your downloaded .p8 key file at:"
    echo "     $KEY_FILE"
    echo "   or"
    echo "     $ALT_KEY_FILE"
    exit 1
  fi

  ACTIVE_KEY_FILE="$KEY_FILE"
  [ -f "$ACTIVE_KEY_FILE" ] || ACTIVE_KEY_FILE="$ALT_KEY_FILE"

  if [ -z "$BUILD_NUMBER_OVERRIDE" ]; then
    echo "🔍 Querying App Store Connect for next available build number for v${VERSION_NAME}..."
    ASC_RC=0
    NEXT_ASC_CODE=$(python3 "$SCRIPT_DIR/query_app_store_build.py" \
      --key-path "$ACTIVE_KEY_FILE" \
      --key-id "$APP_STORE_KEY_ID" \
      --issuer-id "$APP_STORE_ISSUER_ID" \
      --bundle-id "$PACKAGE_NAME" \
      --next-for-version "$VERSION_NAME" 2>/dev/null) || ASC_RC=$?

    if [ "$ASC_RC" -eq 0 ] && [[ "$NEXT_ASC_CODE" =~ ^[0-9]+$ ]] && [ "$NEXT_ASC_CODE" -ge 1 ]; then
      LATEST_REMOTE=$((10#$NEXT_ASC_CODE - 1))
      if [ "$NEXT_ASC_CODE" -gt "$TARGET_CANDIDATE" ]; then
        BUILD_NUMBER="$NEXT_ASC_CODE"
        echo "🔢 Auto-resolved next App Store Connect build number: v${VERSION_NAME} (Build ${BUILD_NUMBER}) [candidate: ${TARGET_CANDIDATE}, latest uploaded: ${LATEST_REMOTE}]"
        echo "⚠️ Warning: Target build (${TARGET_CANDIDATE}) is behind App Store Connect (${NEXT_ASC_CODE})."
        echo "💡 Run './scripts/update_app_version.sh --build' (or './scripts/update_app_version.sh <next_version>') to keep Android and iOS build numbers synced in pubspec.yaml."
      elif [ "$LATEST_REMOTE" -gt 0 ]; then
        BUILD_NUMBER="$TARGET_CANDIDATE"
        echo "🔢 Build number v${VERSION_NAME} (Build ${BUILD_NUMBER}) is ahead of latest uploaded (${LATEST_REMOTE})."
      else
        BUILD_NUMBER="$TARGET_CANDIDATE"
        echo "🔢 No prior App Store Connect builds found for v${VERSION_NAME}; using Build ${BUILD_NUMBER}."
      fi
    else
      echo "⚠️ Could not query App Store Connect for latest build number; using Build ${BUILD_NUMBER}."
    fi
  fi
fi

# 4. Clean & prepare Flutter dependencies
echo "📦 Resolving Flutter dependencies..."
flutter pub get

# 5. Build iOS Archive & IPA
echo "🔨 Building iOS Release IPA (Apple Silicon Native)..."
START_TIME=$(date +%s)

flutter build ipa --release \
  --build-name="${VERSION_NAME}" \
  --build-number="${BUILD_NUMBER}" \
  --dart-define="APP_ENV=$ENV_FILE" \
  --dart-define="TARGET_ENV=$TARGET_ENV"

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))
echo "------------------------------------------------------------"
echo "✅ iOS Build completed in ${DURATION}s!"

# 6. Locate generated IPA & organize to build/release-artifacts
RAW_IPA_PATH=$(find "$ROOT_DIR/build/ios/ipa" -name "*.ipa" 2>/dev/null | head -n 1 || true)
if [ -z "$RAW_IPA_PATH" ] && [ -d "$ROOT_DIR/build.nosync/ios/ipa" ]; then
  RAW_IPA_PATH=$(find "$ROOT_DIR/build.nosync/ios/ipa" -name "*.ipa" 2>/dev/null | head -n 1 || true)
fi

if [ -z "$RAW_IPA_PATH" ] || [ ! -f "$RAW_IPA_PATH" ]; then
  echo "❌ Error: Could not locate built .ipa in build/ios/ipa/"
  exit 1
fi

DEST_DIR="$ROOT_DIR/build/release-artifacts"
mkdir -p "$DEST_DIR"

IPA_NAME="${APP_SLUG}-${TARGET_ENV}-v${VERSION_NAME}-b${BUILD_NUMBER}.ipa"
FINAL_IPA_PATH="$DEST_DIR/$IPA_NAME"
cp "$RAW_IPA_PATH" "$FINAL_IPA_PATH"

IPA_SIZE=$(du -h "$FINAL_IPA_PATH" | cut -f1)

echo "============================================================"
echo "🎉 RELEASE ARTIFACT READY:"
echo "============================================================"
echo "📦 Apple IPA:       $FINAL_IPA_PATH ($IPA_SIZE)"
echo "   App:             $APP_DISPLAY_NAME ($PACKAGE_NAME)"
echo "   Version:         v${VERSION_NAME} (Build ${BUILD_NUMBER})"
echo "------------------------------------------------------------"

# Copy artifact path to clipboard on macOS
if command -v pbcopy &> /dev/null; then
  echo "$FINAL_IPA_PATH" | pbcopy
  echo "📋 Artifact path copied to clipboard!"
fi

# Reveal in Finder on macOS
if command -v open &> /dev/null; then
  open -R "$FINAL_IPA_PATH" 2>/dev/null || true
  echo "📂 Opened artifact folder in Finder for inspection."
fi

cleanup_release_intermediates() {
  echo "🧹 Cleaning intermediate iOS archive files (keeping DerivedData warm)..."
  rm -rf "$ROOT_DIR/build/ios/archive" "$ROOT_DIR/build/ios/ipa" \
         "$ROOT_DIR/build.nosync/ios/archive" "$ROOT_DIR/build.nosync/ios/ipa"
  if [ -d "$DEST_DIR" ]; then
    ls -1t "$DEST_DIR"/*.ipa 2>/dev/null | tail -n +3 | while IFS= read -r old_ipa; do
      rm -f "$old_ipa"
    done
  fi
}

# 7. Check if build-only
if [ "$BUILD_ONLY" = true ]; then
  cleanup_release_intermediates
  echo "============================================================"
  echo "🎉 Build finished successfully (--build-only specified). Skipped TestFlight upload."
  echo "============================================================"
  exit 0
fi

# 8. Pre-validate with App Store Connect
echo "============================================================"
echo "🔍 Validating IPA with App Store Connect..."
echo "============================================================"
xcrun altool --validate-app \
  --type ios \
  --file "$FINAL_IPA_PATH" \
  --apiKey "$APP_STORE_KEY_ID" \
  --apiIssuer "$APP_STORE_ISSUER_ID"

echo "✅ App Store Connect validation successful!"

if [ "$VALIDATE_ONLY" = true ]; then
  cleanup_release_intermediates
  echo "🎉 Validation finished successfully (--validate-only specified)."
  exit 0
fi

# 9. Upload to TestFlight
echo "============================================================"
echo "🚀 Uploading to TestFlight via App Store Connect API..."
echo "============================================================"
echo "   Key ID:    $APP_STORE_KEY_ID"
echo "   Issuer ID: $APP_STORE_ISSUER_ID"

xcrun altool --upload-app \
  --type ios \
  --file "$FINAL_IPA_PATH" \
  --apiKey "$APP_STORE_KEY_ID" \
  --apiIssuer "$APP_STORE_ISSUER_ID"

cleanup_release_intermediates

echo "============================================================"
echo "🎉 SUCCESS: Uploaded v${VERSION_NAME} (Build ${BUILD_NUMBER}) to TestFlight!"
echo "👉 Check processing status at: https://appstoreconnect.apple.com/apps"
echo "============================================================"
