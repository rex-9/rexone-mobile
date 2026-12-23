#!/usr/bin/env bash
# scripts/rebrand.sh
# Unified Mobile Rebranding Script
# Decouples display names (APP_NAME / BRAND_NAME) from technical slugs (BRAND_SLUG / DEEP_LINK_SCHEME).
# Usage:
#   ./scripts/rebrand.sh "New App Name" "com.company.newapp" [logo_path] [brand_name] [domain] [from_email] [brand_slug] [deep_link_scheme] [previous_brand_name]

set -euo pipefail

APP_NAME="${1:-}"
PACKAGE_NAME="${2:-}"
LOGO_PATH="${3:-}"
BRAND_NAME="${4:-$APP_NAME}"
BRAND_DOMAIN="${5:-rexone.com}"
FROM_EMAIL="${6:-${FROM_EMAIL:-support@${BRAND_DOMAIN}}}"
BRAND_SLUG_RAW="${7:-${BRAND_SLUG:-${BRAND_NAME% Mobile}}}"
DEEP_LINK_SCHEME_RAW="${8:-${APP_DEEP_LINK_SCHEME:-}}"
PREVIOUS_BRAND_NAME="${9:-${PREVIOUS_BRAND_NAME:-}}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

if [ -z "$APP_NAME" ]; then
  echo "📱 Mobile Rebrand Script"
  echo "----------------------------------------"
  echo "💡 TIP: For full cross-platform sync (Core, Web, Mobile), run from Core:"
  echo "   ./scripts/rebrand.sh brand.config.json"
  echo "----------------------------------------"
  echo "Usage: ./scripts/rebrand.sh \"New App Name\" \"com.company.newapp\" [logo.png] [BrandName] [domain] [from_email] [brand_slug] [deep_link_scheme]"
  exit 1
fi

# Derive all technical slug forms strictly from BRAND_SLUG_RAW (never display BRAND_NAME when slug is provided)
BRAND_SLUG_KEBAB=$(echo "$BRAND_SLUG_RAW" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g' | sed -E 's/^-+|-+$//g')
BRAND_SLUG_SNAKE=$(echo "$BRAND_SLUG_RAW" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/_/g' | sed -E 's/^_+|_+$//g')
BRAND_SLUG_FLAT=$(echo "$BRAND_SLUG_RAW" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+//g')
URL_SCHEME="${DEEP_LINK_SCHEME_RAW:-$BRAND_SLUG_FLAT}"
KEYSTORE_SLUG="${BRAND_SLUG_FLAT}"
APP_DISPLAY_BASE="${APP_NAME% Mobile}"

sedi() {
  if [[ "$OSTYPE" == "darwin"* ]]; then
    sed -i '' "$@"
  else
    sed -i "$@"
  fi
}

# Detect current technical identifiers to infer display-only vs full mode when invoked standalone
CURRENT_PUB_NAME=""
if [ -f "$ROOT_DIR/pubspec.yaml" ]; then
  CURRENT_PUB_NAME=$(grep -E "^name: " "$ROOT_DIR/pubspec.yaml" | head -n 1 | awk '{print $2}' || true)
fi
CURRENT_PACKAGE_NAME=""
CURRENT_SCHEME=""
if [ -f "$ROOT_DIR/android/app/build.gradle.kts" ]; then
  CURRENT_PACKAGE_NAME=$(sed -nE 's/^[[:space:]]*namespace = "([^"]+)".*/\1/p' "$ROOT_DIR/android/app/build.gradle.kts" | head -n 1 || true)
  CURRENT_SCHEME=$(sed -nE 's/.*manifestPlaceholders\["deepLinkScheme"\][[:space:]]*=[[:space:]]*if \(isUat\) "[^"]+" else "([^"]+)".*/\1/p' "$ROOT_DIR/android/app/build.gradle.kts" | head -n 1 || true)
fi

if [ -z "${REBRAND_MODE:-}" ]; then
  if [ "$CURRENT_PUB_NAME" = "${BRAND_SLUG_SNAKE}_mobile" ] \
    && { [ -z "$PACKAGE_NAME" ] || [ "$PACKAGE_NAME" = "$CURRENT_PACKAGE_NAME" ]; } \
    && { [ -z "$CURRENT_SCHEME" ] || [ "$URL_SCHEME" = "$CURRENT_SCHEME" ]; }; then
    REBRAND_MODE="display-only"
  else
    REBRAND_MODE="full"
  fi
fi

echo "🚀 Starting Mobile Rebranding for: $APP_NAME"
echo "   - Rebrand Mode:    $REBRAND_MODE"
echo "   - Display Name:    $BRAND_NAME ($APP_DISPLAY_BASE)"
echo "   - Technical Slug:  kebab=$BRAND_SLUG_KEBAB | snake=$BRAND_SLUG_SNAKE | flat=$BRAND_SLUG_FLAT"
echo "   - Deep-Link Scheme: $URL_SCHEME"
if [ -n "$PACKAGE_NAME" ]; then
  echo "   - Package/Bundle:  $PACKAGE_NAME"
fi

# ------------------------------------------------------------
# A. Display-Name Surfaces (Both display-only and full modes)
# ------------------------------------------------------------

# 1. Update App Display Name across Android, iOS, pubspec metadata, AppConfig.appName, and scripts
"$SCRIPT_DIR/update_app_name.sh" "$APP_NAME"

# 2. Update Logo / Launcher Icon only when a different logo file is provided
if [ -n "$LOGO_PATH" ] && [ -f "$LOGO_PATH" ]; then
  if [ -f "$ROOT_DIR/assets/brand/logo.png" ] && cmp -s "$LOGO_PATH" "$ROOT_DIR/assets/brand/logo.png"; then
    echo "  ℹ️  Logo unchanged at assets/brand/logo.png (skipping icon regeneration)"
  else
    echo "🖼️ Updating App Launcher Icon from: $LOGO_PATH..."
    mkdir -p "$ROOT_DIR/assets/brand"
    cp "$LOGO_PATH" "$ROOT_DIR/assets/brand/logo.png"
    "$SCRIPT_DIR/update_app_icon.sh"
  fi
fi

# 3. Synchronize user-facing brand display name in translations
if [ -n "$BRAND_NAME" ] && [ -f "$ROOT_DIR/lib/locales/app_translations.dart" ]; then
  TARGET_FILE="$ROOT_DIR/lib/locales/app_translations.dart" \
  NEW_BRAND="$BRAND_NAME" \
  OLD_BRAND="$PREVIOUS_BRAND_NAME" \
  python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
new_brand = os.environ["NEW_BRAND"]
old_brand = os.environ.get("OLD_BRAND", "").strip()

with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

# Dynamic 2-Constant SSOT translations already read AppConfig.appName via $appName.
if "AppConfig.appName" in content and "$appName" in content:
    print("  ℹ️  lib/locales/app_translations.dart: Already uses dynamic $appName from AppConfig.appName")
    raise SystemExit(0)

updated = content
escaped_brand = new_brand.replace("\\", "\\\\").replace("'", "\\'")

patterns = [
    (r"(welcomeHome:\s*'Welcome to )[^'!]+(!)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(AppLocales\.(?:auth\.initial|welcome)\.title:\s*'Welcome to )[^'!']+(?=['!])", lambda m: f"{m.group(1)}{escaped_brand}"),
    (r"(✨ Welcome to )[^'✨]+( ✨)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(to help improve )[^.']+(\.)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(Available on )[^']+( Web)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(managed in the )[^']+( Web admin portal)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(This link will leave )[^']+( and open)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(welcomeHome:\s*')[^']+( မှ ကြိုဆိုပါတယ်!)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(AppLocales\.(?:auth\.initial|welcome)\.title:\s*')[^']+( မှ ကြိုဆိုပါသည်)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(✨ )[^'✨]+( မှ ကြိုဆိုပါသည် ✨)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(')[^']+( ပိုမိုကောင်းမွန်စေရန်)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(webOnlyTitle:\s*')[^']+( Web တွင် ရနိုင်သည်')", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(ဤအပြောင်းအလဲကို )[^']+( Web admin portal)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
    (r"(ဤလင့်ခ်သည် )[^']+( မှထွက်ပြီး)", lambda m: f"{m.group(1)}{escaped_brand}{m.group(2)}"),
]
for pat, repl in patterns:
    updated = re.sub(pat, repl, updated)

# When renaming display name on an existing product, replace exact-case previous display name
# inside single-quoted translation string values without touching Dart symbols or keys.
if old_brand and old_brand != new_brand:
    old_esc = re.escape(old_brand)
    word_pat = re.compile(rf"(?<![A-Za-z0-9_./@-]){old_esc}(?![A-Za-z0-9_.-])")

    def replace_in_literal(match):
        literal = match.group(0)
        if "http://" in literal or "https://" in literal or "@" in literal:
            return literal
        return word_pat.sub(lambda _: escaped_brand, literal)

    updated = re.sub(r"'(?:\\.|[^'\\])*'", replace_in_literal, updated)

if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
PY
  echo "  ✅ AppTranslations: Synchronized brand display name ($BRAND_NAME)"
fi

# ------------------------------------------------------------
# B. Law 5 Isolation Notice
# ------------------------------------------------------------
# Committed *.example files (.env.example, google-services.json.example, etc.)
# and gitignored local credentials (.env*, google-services.json, GoogleService-Info.plist)
# are NEVER touched by automation.

if [ "$REBRAND_MODE" = "display-only" ]; then
  echo "  ✅ Display-only mode: Preserved package/bundle ID, Dart package ($CURRENT_PUB_NAME), appSlug, deep-link scheme ($URL_SCHEME), native MethodChannels, keystores, and CI/CD slugs."
  echo "✨ Mobile display-name rebranding complete! ✨"
  exit 0
fi

# ------------------------------------------------------------
# C. Full White-Label Technical Identifiers (Mode 2 Only)
# ------------------------------------------------------------

# 4. Update Package Name / Bundle ID if provided
if [ -n "$PACKAGE_NAME" ]; then
  "$SCRIPT_DIR/update_package_name.sh" "$PACKAGE_NAME"
fi

# 5. Update pubspec.yaml Dart package name, .dart_tool/package_config.json, and Dart imports
target_pub_name="${BRAND_SLUG_SNAKE}_mobile"
if [ -f "$ROOT_DIR/pubspec.yaml" ]; then
  old_pub_name=$(grep -E "^name: " "$ROOT_DIR/pubspec.yaml" | head -n 1 | awk '{print $2}' || true)
  if [ -n "$old_pub_name" ] && [ "$old_pub_name" != "$target_pub_name" ]; then
    sedi -E "s/^name: .*/name: $target_pub_name/g" "$ROOT_DIR/pubspec.yaml"
    echo "  ✅ pubspec.yaml: Updated Dart package name to '$target_pub_name'"

    if [ -f "$ROOT_DIR/.dart_tool/package_config.json" ]; then
      TARGET_FILE="$ROOT_DIR/.dart_tool/package_config.json" OLD_PUB="$old_pub_name" NEW_PUB="$target_pub_name" python3 - <<'PY'
import json, os

path = os.environ["TARGET_FILE"]
old_pub = os.environ["OLD_PUB"]
new_pub = os.environ["NEW_PUB"]
if os.path.exists(path):
    try:
        with open(path, "r+", encoding="utf-8") as fp:
            data = json.load(fp)
            updated = False
            for pkg in data.get("packages", []):
                if pkg.get("name") == old_pub:
                    pkg["name"] = new_pub
                    updated = True
            if updated:
                fp.seek(0)
                json.dump(data, fp, indent=2)
                fp.truncate()
    except Exception:
        pass
PY
      echo "  ✅ .dart_tool/package_config.json: Synchronized package registration"
    fi

    ROOT_PATH="$ROOT_DIR" OLD_PUB="$old_pub_name" NEW_PUB="$target_pub_name" python3 - <<'PY'
import os

root_dir = os.environ["ROOT_PATH"]
old_pkg = f"package:{os.environ['OLD_PUB']}/"
new_pkg = f"package:{os.environ['NEW_PUB']}/"
search_dirs = [os.path.join(root_dir, d) for d in ["lib", "test", "integration_test"]]

updated_count = 0
for s_dir in search_dirs:
    if not os.path.exists(s_dir):
        continue
    for root, _, files in os.walk(s_dir):
        for file in files:
            if file.endswith(".dart"):
                filepath = os.path.join(root, file)
                try:
                    with open(filepath, "r+", encoding="utf-8") as fp:
                        content = fp.read()
                        if old_pkg in content:
                            fp.seek(0)
                            fp.write(content.replace(old_pkg, new_pkg))
                            fp.truncate()
                            updated_count += 1
                except Exception:
                    pass
print(f"  ✅ Dart imports: In-place synchronized {updated_count} files (preserved inodes & IDE watchers)")
PY

    echo "  📦 Running flutter pub get to finalize package registry..."
    if command -v flutter >/dev/null 2>&1; then
      (cd "$ROOT_DIR" && flutter pub get --no-example >/dev/null 2>&1 || flutter pub get >/dev/null 2>&1)
    elif command -v dart >/dev/null 2>&1; then
      (cd "$ROOT_DIR" && dart pub get >/dev/null 2>&1)
    fi
  fi
fi

# 6. Synchronize AppConfig.appSlug default fallback in lib/config/app.config.dart (if decoupled)
if [ -f "$ROOT_DIR/lib/config/app.config.dart" ]; then
  TARGET_FILE="$ROOT_DIR/lib/config/app.config.dart" SLUG_SNAKE="$BRAND_SLUG_SNAKE" python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
slug = os.environ["SLUG_SNAKE"]
with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

updated = re.sub(
    r"(static const String defaultAppSlug\s*=\s*')[^']*(';)",
    lambda m: f"{m.group(1)}{slug}{m.group(2)}",
    content,
)
updated = re.sub(
    r"(_env\(\s*AppConstants\.slugKey,\s*')[^']*('\s*\))",
    lambda m: f"{m.group(1)}{slug}{m.group(2)}",
    updated,
)
updated = re.sub(
    r"(return normalized\.isNotEmpty \? normalized : ')[^']*(';)",
    lambda m: f"{m.group(1)}{slug}{m.group(2)}",
    updated,
)
if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
    print(f"  ✅ lib/config/app.config.dart: Synchronized appSlug fallback to '{slug}'")
PY
fi

# 7. Synchronize native iOS & Android platform MethodChannels using technical slug
if [ -f "$ROOT_DIR/ios/Runner/AppDelegate.swift" ]; then
  for ch in now_playing media_download_live_activity calendar calendar_events calendar_sync audio_session; do
    sedi -E "s/name: \"[^\"]+\/${ch}\"/name: \"${BRAND_SLUG_KEBAB}\/${ch}\"/g" "$ROOT_DIR/ios/Runner/AppDelegate.swift"
  done
  sedi -E "s/FlutterEngine\(name: \"[^\"]+-calendar-sync\"/FlutterEngine(name: \"${BRAND_SLUG_KEBAB}-calendar-sync\"/g" "$ROOT_DIR/ios/Runner/AppDelegate.swift"
  echo "  ✅ iOS: Updated platform method channel names in AppDelegate.swift to ${BRAND_SLUG_KEBAB}"
fi

if [ -d "$ROOT_DIR/android/app/src/main/kotlin" ]; then
  while IFS= read -r kt_file; do
    for ch in calendar calendar_events calendar_sync notifications audio_session; do
      sedi -E "s/\"[a-z0-9_-]+\/${ch}\"/\"${BRAND_SLUG_KEBAB}\/${ch}\"/g" "$kt_file"
    done
    sedi -E "s/WORK_NAME = \"[a-z0-9_-]+_calendar_sync\"/WORK_NAME = \"${BRAND_SLUG_SNAKE}_calendar_sync\"/g" "$kt_file"
  done < <(find "$ROOT_DIR/android/app/src/main/kotlin" -type f -name "*.kt" 2>/dev/null)
  echo "  ✅ Android: Synchronized Kotlin platform method channels to ${BRAND_SLUG_KEBAB}"
fi

# 8. Synchronize URL Schemes across Android and iOS
if [ -f "$ROOT_DIR/android/app/build.gradle.kts" ]; then
  if grep -q 'manifestPlaceholders\["deepLinkScheme"\]' "$ROOT_DIR/android/app/build.gradle.kts"; then
    sedi -E "s/manifestPlaceholders\[\"deepLinkScheme\"\] = if \(isUat\) \"[^\"]+\" else \"[^\"]+\"/manifestPlaceholders[\"deepLinkScheme\"] = if (isUat) \"${URL_SCHEME}-uat\" else \"${URL_SCHEME}\"/g" "$ROOT_DIR/android/app/build.gradle.kts"
    echo "  ✅ Android: Updated manifestPlaceholders[\"deepLinkScheme\"] in build.gradle.kts (${URL_SCHEME})"
  fi
fi
if [ -f "$ROOT_DIR/android/app/src/main/AndroidManifest.xml" ]; then
  if ! grep -q 'android:scheme="\${deepLinkScheme}"' "$ROOT_DIR/android/app/src/main/AndroidManifest.xml"; then
    sedi -E 's|<data android:scheme="[^"]*"/>|<data android:scheme="${deepLinkScheme}"/>|g' "$ROOT_DIR/android/app/src/main/AndroidManifest.xml"
  fi
  echo "  ✅ Android: Preserved dynamic android:scheme=\"\${deepLinkScheme}\" in AndroidManifest.xml"
fi

if [ -f "$ROOT_DIR/ios/Runner/Info.plist" ]; then
  TARGET_FILE="$ROOT_DIR/ios/Runner/Info.plist" NEW_SCHEME="$URL_SCHEME" python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
scheme = os.environ["NEW_SCHEME"]
with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

updated = re.sub(
    r'(<key>CFBundleURLName</key>\s*<string>[^<]*</string>\s*<key>CFBundleURLSchemes</key>\s*<array>\s*<string>)[^<]*(</string>)',
    lambda m: f"{m.group(1)}{scheme}{m.group(2)}",
    content,
)
if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
PY
  echo "  ✅ iOS: Updated URL scheme to $URL_SCHEME in Info.plist"
fi

# 9. Synchronize Android upload keystore references in build.gradle.kts
if [ -f "$ROOT_DIR/android/app/build.gradle.kts" ]; then
  sedi -E "s/configuredKeystore = file\(\"\.\.\/keystores\/[a-z0-9_-]+-upload-keystore\.jks\"\)/configuredKeystore = file(\"..\/keystores\/${KEYSTORE_SLUG}-upload-keystore.jks\")/g" "$ROOT_DIR/android/app/build.gradle.kts"
  echo "  ✅ Android: Synchronized keystore file (${KEYSTORE_SLUG}-upload-keystore.jks) in build.gradle.kts"
fi

# 10. Synchronize release scripts, preflight check, CI workflow, and E2E scripts
# Strictly targets literal assignments (excluding dynamic ${...} expressions).
for script_name in release_android.sh release_ios.sh preflight_check.sh; do
  if [ -f "$ROOT_DIR/scripts/$script_name" ]; then
    sedi -E "s/APP_SLUG=\"[^\"\$]*\"/APP_SLUG=\"${KEYSTORE_SLUG}\"/g" "$ROOT_DIR/scripts/$script_name"
    if [ -n "$PACKAGE_NAME" ]; then
      sedi -E "s/PACKAGE_BASE=\"[^\"\$]*\"/PACKAGE_BASE=\"${PACKAGE_NAME}\"/g" "$ROOT_DIR/scripts/$script_name"
    fi
    sedi -E "s/DEFAULT_APP_BASE=\"[^\"\$]*\"/DEFAULT_APP_BASE=\"${APP_DISPLAY_BASE}\"/g" "$ROOT_DIR/scripts/$script_name"
    echo "  ✅ $script_name: Synchronized APP_SLUG (${KEYSTORE_SLUG}), PACKAGE_BASE (${PACKAGE_NAME}), and DEFAULT_APP_BASE (${APP_DISPLAY_BASE})"
  fi
done

if [ -f "$ROOT_DIR/.github/workflows/build_android.yaml" ]; then
  if [ -n "$PACKAGE_NAME" ]; then
    sedi -E "s/PACKAGE_BASE=\"[^\"\$]*\"/PACKAGE_BASE=\"${PACKAGE_NAME}\"/g" "$ROOT_DIR/.github/workflows/build_android.yaml"
  fi
  sedi -E "s/APP_SLUG=\"[^\"\$]*\"/APP_SLUG=\"${KEYSTORE_SLUG}\"/g" "$ROOT_DIR/.github/workflows/build_android.yaml"
  sedi -E "s|android/keystores/[a-z0-9_-]+-upload-keystore\.jks|android/keystores/${KEYSTORE_SLUG}-upload-keystore.jks|g" "$ROOT_DIR/.github/workflows/build_android.yaml"
  sedi -E "s|https://uat\.api\.[a-zA-Z0-9_.-]+|https://uat.api.${BRAND_DOMAIN}|g" "$ROOT_DIR/.github/workflows/build_android.yaml"
  sedi -E "s|https://api\.[a-zA-Z0-9_.-]+|https://api.${BRAND_DOMAIN}|g" "$ROOT_DIR/.github/workflows/build_android.yaml"
  echo "  ✅ build_android.yaml: Synchronized PACKAGE_BASE, APP_SLUG, keystore, and API URLs"
fi

for script_file in "$ROOT_DIR/scripts/copy_keystore_base64.sh" "$ROOT_DIR/scripts/copy_play_store_key.sh" "$ROOT_DIR/scripts/generate_keystore.sh"; do
  if [ -f "$script_file" ]; then
    sedi -E "s/APP_NAME=\"\\\$\{1:-[^\}]*\}\"/APP_NAME=\"\${1:-${KEYSTORE_SLUG}}\"/g" "$script_file"
  fi
done

if [ -f "$ROOT_DIR/scripts/copy_play_store_key.sh" ]; then
  sedi -E "s/[a-z0-9_-]+-play-store-key\.json/${KEYSTORE_SLUG}-play-store-key.json/g" "$ROOT_DIR/scripts/copy_play_store_key.sh"
fi

if [ -f "$ROOT_DIR/scripts/test_e2e.sh" ]; then
  if [ -n "$PACKAGE_NAME" ]; then
    sedi -E "s/PACKAGE_NAME=\"\\\$\{PACKAGE_NAME:-[^\}]*\}\"/PACKAGE_NAME=\"\${PACKAGE_NAME:-${PACKAGE_NAME}}\"/g" "$ROOT_DIR/scripts/test_e2e.sh"
  fi
  sedi -E "s/dev-[a-z0-9_-]+-core-api/dev-${BRAND_SLUG_KEBAB}-core-api/g" "$ROOT_DIR/scripts/test_e2e.sh"
  sedi -E "s/%@[a-z0-9_-]+\.test/%@${BRAND_SLUG_FLAT}.test/g" "$ROOT_DIR/scripts/test_e2e.sh"
fi

echo "  ℹ️  Credential Isolation Note: Gitignored files (.env*, google-services.json, GoogleService-Info.plist) are untouched."
echo "     ⚠️  Developer Action Required: Download official configuration files from Firebase Console and update local .env credentials manually."

echo "✨ Mobile rebranding complete! ✨"
