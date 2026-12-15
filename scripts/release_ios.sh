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
      echo "  --build-number <num>  Override build number (e.g. 15)"
      exit 0
      ;;
    *)
      shift
      ;;
  esac
done

APP_SLUG="rexone"
PACKAGE_BASE="com.rex9.rexone"
DEFAULT_APP_BASE="RexOne"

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

# 1. Read app version from pubspec.yaml
RAW_VERSION=$(grep '^version:' pubspec.yaml | sed 's/version: //' | tr -d '[:space:]')
VERSION_NAME=$(echo "$RAW_VERSION" | cut -d'+' -f1)
BUILD_NUMBER=$(echo "$RAW_VERSION" | cut -d'+' -f2)
if [ -n "$BUILD_NUMBER_OVERRIDE" ]; then
  BUILD_NUMBER="$BUILD_NUMBER_OVERRIDE"
  echo "🔢 Build Number Override: $BUILD_NUMBER"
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

  resolve_next_appstore_build_number() {
    python3 - "$1" "$2" "$3" "$4" "$5" "$6" <<'PY'
import base64
import json
import subprocess
import sys
import time
import urllib.parse
import urllib.request

key_path, key_id, issuer_id, bundle_id, version_name, local_build_str = sys.argv[1:7]
local_build = int(local_build_str) if local_build_str.isdigit() else 1

def b64u(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")

def der_sig_to_raw(der: bytes) -> bytes:
    if len(der) < 8 or der[0] != 0x30:
        raise ValueError("Invalid DER signature")
    idx = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    if der[idx] != 0x02:
        raise ValueError("Invalid DER integer for r")
    r_len = der[idx + 1]
    r_start = idx + 2
    r_bytes = der[r_start:r_start + r_len].lstrip(b"\x00")
    s_idx = r_start + r_len
    if der[s_idx] != 0x02:
        raise ValueError("Invalid DER integer for s")
    s_len = der[s_idx + 1]
    s_start = s_idx + 2
    s_bytes = der[s_start:s_start + s_len].lstrip(b"\x00")
    return r_bytes.rjust(32, b"\x00")[-32:] + s_bytes.rjust(32, b"\x00")[-32:]

now = int(time.time())
header = b64u(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}, separators=(",", ":")).encode())
payload = b64u(json.dumps({"iss": issuer_id, "iat": now, "exp": now + 300, "aud": "appstoreconnect-v1"}, separators=(",", ":")).encode())
signing_input = f"{header}.{payload}".encode("ascii")
sig_der = subprocess.run(
    ["openssl", "dgst", "-sha256", "-sign", key_path],
    input=signing_input,
    capture_output=True,
    check=True,
).stdout
jwt_token = f"{header}.{payload}.{b64u(der_sig_to_raw(sig_der))}"

def asc_get(url: str) -> dict:
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {jwt_token}"})
    with urllib.request.urlopen(req, timeout=15) as resp:
        return json.loads(resp.read().decode("utf-8"))

app_query = urllib.parse.urlencode({"filter[bundleId]": bundle_id, "fields[apps]": "bundleId"})
apps = asc_get(f"https://api.appstoreconnect.apple.com/v1/apps?{app_query}").get("data", [])
if not apps:
    print(f"{local_build} 0")
    sys.exit(0)

app_id = apps[0]["id"]
builds_query = urllib.parse.urlencode({
    "filter[app]": app_id,
    "filter[preReleaseVersion.version]": version_name,
    "fields[builds]": "version",
    "limit": "200",
})
next_url = f"https://api.appstoreconnect.apple.com/v1/builds?{builds_query}"
numeric_versions = []
pages = 0
while next_url and pages < 5:
    data = asc_get(next_url)
    for item in data.get("data", []):
        ver = str(item.get("attributes", {}).get("version", "")).strip()
        if ver.isdigit():
            numeric_versions.append(int(ver))
    next_url = data.get("links", {}).get("next")
    pages += 1

if not numeric_versions:
    print(f"{local_build} 0")
else:
    latest = max(numeric_versions)
    print(f"{max(latest + 1, local_build)} {latest}")
PY
  }

  if [ -z "$BUILD_NUMBER_OVERRIDE" ]; then
    if ASC_RESULT=$(resolve_next_appstore_build_number "$ACTIVE_KEY_FILE" "$APP_STORE_KEY_ID" "$APP_STORE_ISSUER_ID" "$PACKAGE_NAME" "$VERSION_NAME" "$BUILD_NUMBER" 2>/dev/null); then
      RESOLVED_BUILD=$(echo "$ASC_RESULT" | awk '{print $1}')
      LATEST_REMOTE=$(echo "$ASC_RESULT" | awk '{print $2}')
      if [ -n "$RESOLVED_BUILD" ] && [ "$RESOLVED_BUILD" != "$BUILD_NUMBER" ]; then
        BUILD_NUMBER="$RESOLVED_BUILD"
        echo "🔢 Auto-resolved next App Store Connect build number: v${VERSION_NAME} (Build ${BUILD_NUMBER}) [latest uploaded: ${LATEST_REMOTE}]"
      elif [ "${LATEST_REMOTE:-0}" -gt 0 ] 2>/dev/null; then
        echo "🔢 Build number v${VERSION_NAME} (Build ${BUILD_NUMBER}) is ahead of latest uploaded (${LATEST_REMOTE})."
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
