#!/usr/bin/env bash
# scripts/update_app_name.sh
# Updates ONLY user-facing display names across Android, iOS, pubspec metadata,
# AppConfig default appName, and release/preflight display defaults.
# Preserves technical identifiers (APP_SLUG, appSlug, Dart package name,
# applicationId, bundle ID, deep-link scheme, keystores, and *.example stubs).
# Usage: ./scripts/update_app_name.sh "My New App Name"

set -euo pipefail

if [ -z "${1:-}" ]; then
  echo "❌ Error: App name required."
  echo "Usage: ./scripts/update_app_name.sh \"New App Name\""
  exit 1
fi

NEW_APP_NAME="$1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

sedi() {
  if [[ "$OSTYPE" == "darwin"* ]]; then
    sed -i '' "$@"
  else
    sed -i "$@"
  fi
}

echo "🔄 Updating App Name to: \"$NEW_APP_NAME\"..."

app_display_base="${NEW_APP_NAME% Mobile}"

# 1. Android Gradle configuration (manifestPlaceholders["appName"]) & AndroidManifest.xml
if [ -f "$ROOT_DIR/android/app/build.gradle.kts" ]; then
  if grep -q 'manifestPlaceholders\["appName"\]' "$ROOT_DIR/android/app/build.gradle.kts"; then
    TARGET_FILE="$ROOT_DIR/android/app/build.gradle.kts" APP_DISPLAY_BASE="$app_display_base" python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
display_base = os.environ["APP_DISPLAY_BASE"]
with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

updated = re.sub(
    r'manifestPlaceholders\["appName"\] = if \(isUat\) "[^"]+" else "[^"]+"',
    lambda _: f'manifestPlaceholders["appName"] = if (isUat) "{display_base} UAT" else "{display_base}"',
    content,
)
if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
PY
    echo "  ✅ Android: Updated manifestPlaceholders[\"appName\"] in build.gradle.kts ($app_display_base)"
  fi
fi

if [ -f "$ROOT_DIR/android/app/src/main/AndroidManifest.xml" ]; then
  if ! grep -q 'android:label="\${appName}"' "$ROOT_DIR/android/app/src/main/AndroidManifest.xml"; then
    sedi -E 's/android:label="[^"]*"/android:label="${appName}"/g' "$ROOT_DIR/android/app/src/main/AndroidManifest.xml"
  fi
  echo "  ✅ Android: Preserved dynamic android:label=\"\${appName}\" in AndroidManifest.xml"
fi

# 2. iOS Info.plist (CFBundleDisplayName, CFBundleName & calendar usage descriptions)
if [ -f "$ROOT_DIR/ios/Runner/Info.plist" ]; then
  TARGET_FILE="$ROOT_DIR/ios/Runner/Info.plist" APP_DISPLAY_BASE="$app_display_base" python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
display_base = os.environ["APP_DISPLAY_BASE"]
with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

updated = re.sub(
    r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)',
    lambda m: f"{m.group(1)}{display_base}{m.group(2)}",
    content,
)
updated = re.sub(
    r'(<key>CFBundleName</key>\s*(?:<!--[^\n]*-->\s*)?<string>)[^<]*(</string>)',
    lambda m: f"{m.group(1)}{display_base}{m.group(2)}",
    updated,
)
updated = re.sub(
    r'(<string>)[^<]+( uses your calendar to remind you)',
    lambda m: f"{m.group(1)}{display_base}{m.group(2)}",
    updated,
)
if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
PY
  echo "  ✅ iOS: Updated CFBundleDisplayName and CFBundleName in Info.plist"
fi

# 3. iOS Runner target INFOPLIST_KEY_CFBundleDisplayName in project.pbxproj
# Strictly scoped to Runner buildSettings blocks (never touches MediaDownloadWidget or RunnerTests).
if [ -f "$ROOT_DIR/ios/Runner.xcodeproj/project.pbxproj" ]; then
  TARGET_FILE="$ROOT_DIR/ios/Runner.xcodeproj/project.pbxproj" APP_DISPLAY_BASE="$app_display_base" python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
display_base = os.environ["APP_DISPLAY_BASE"]
with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

escaped = display_base.replace("\\", "\\\\").replace('"', '\\"')
pbx_value = f'"{escaped}"' if re.search(r"[^A-Za-z0-9_.]", display_base) else display_base

def update_runner_block(match):
    block = match.group(0)
    if "INFOPLIST_FILE = Runner/Info.plist;" not in block:
        return block
    return re.sub(
        r'(INFOPLIST_KEY_CFBundleDisplayName = )[^;]+(;)',
        lambda m: f"{m.group(1)}{pbx_value}{m.group(2)}",
        block,
    )

updated = re.sub(r"buildSettings = \{[^{}]*\};", update_runner_block, content, flags=re.S)
if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
    print("  ✅ iOS: Updated Runner INFOPLIST_KEY_CFBundleDisplayName in project.pbxproj")
PY
fi

# 4. pubspec.yaml description & patrol app_name (preserves Dart package name:)
if [ -f "$ROOT_DIR/pubspec.yaml" ]; then
  TARGET_FILE="$ROOT_DIR/pubspec.yaml" APP_DISPLAY_BASE="$app_display_base" python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
display_base = os.environ["APP_DISPLAY_BASE"]
with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

updated = re.sub(
    r'^description: .*$',
    lambda _: f"description: {display_base} # $APP_NAME",
    content,
    count=1,
    flags=re.M,
)
updated = re.sub(
    r'^([ \t]*app_name:[ \t]*).*$',
    lambda m: f"{m.group(1)}{display_base}",
    updated,
    flags=re.M,
)
if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
PY
  echo "  ✅ pubspec.yaml: Updated description and patrol app_name (Dart package name preserved)"
fi

# 5. lib/config/app.config.dart default appName fallback (strictly preserves appSlug)
if [ -f "$ROOT_DIR/lib/config/app.config.dart" ]; then
  TARGET_FILE="$ROOT_DIR/lib/config/app.config.dart" APP_DISPLAY_BASE="$app_display_base" python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
display_base = os.environ["APP_DISPLAY_BASE"].replace("\\", "\\\\").replace("'", "\\'")
with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

updated = re.sub(
    r"(static const String defaultAppName\s*=\s*')[^']*(';)",
    lambda m: f"{m.group(1)}{display_base}{m.group(2)}",
    content,
)
updated = re.sub(
    r"(_env\(\s*AppConstants\.nameKey,\s*')[^']*('\s*\))",
    lambda m: f"{m.group(1)}{display_base}{m.group(2)}",
    updated,
)
if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
PY
  echo "  ✅ lib/config/app.config.dart: Updated default appName ($app_display_base; appSlug preserved)"
fi

# 6. Environment & example file isolation (Law 5)
# Committed *.example files and gitignored .env* files are NEVER touched.

# 7. Release & preflight scripts DEFAULT_APP_BASE (strictly preserves APP_SLUG and PACKAGE_BASE)
for script_name in preflight_check.sh release_android.sh release_ios.sh; do
  script_path="$ROOT_DIR/scripts/$script_name"
  if [ -f "$script_path" ]; then
    TARGET_FILE="$script_path" APP_DISPLAY_BASE="$app_display_base" python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
display_base = os.environ["APP_DISPLAY_BASE"].replace("\\", "\\\\").replace('"', '\\"')
with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

updated = re.sub(
    r'DEFAULT_APP_BASE="[^"$]*"',
    lambda _: f'DEFAULT_APP_BASE="{display_base}"',
    content,
)
if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
PY
    echo "  ✅ $script_name: Updated DEFAULT_APP_BASE ($app_display_base; APP_SLUG preserved)"
  fi
done

echo "🎉 Mobile app name successfully changed to \"$NEW_APP_NAME\"!"
