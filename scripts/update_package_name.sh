#!/usr/bin/env bash
# scripts/update_package_name.sh
# Updates Android applicationId/namespace, Kotlin/Java packages, iOS bundle IDs,
# App Group entitlements, patrol IDs, and CI/release PACKAGE_BASE.
# Preserves committed *.example stubs and gitignored Firebase credentials (Law 5).
# Usage: ./scripts/update_package_name.sh com.example.newapp

set -euo pipefail

if [ -z "${1:-}" ]; then
  echo "❌ Error: New package name required."
  echo "Usage: ./scripts/update_package_name.sh com.example.newapp"
  exit 1
fi

NEW_PACKAGE_NAME="$1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

sedi() {
  if [[ "$OSTYPE" == "darwin"* ]]; then
    sed -i '' "$@"
  else
    sed -i "$@"
  fi
}

cd "$ROOT_DIR"

# Detect current package name and skip safely if already aligned (Display-Name Rebrand safe)
CURRENT_PACKAGE_NAME=""
if [ -f "$ROOT_DIR/android/app/build.gradle.kts" ]; then
  CURRENT_PACKAGE_NAME=$(sed -nE 's/^[[:space:]]*namespace = "([^"]+)".*/\1/p' "$ROOT_DIR/android/app/build.gradle.kts" | head -n 1 || true)
fi

if [ -n "$CURRENT_PACKAGE_NAME" ] && [ "$CURRENT_PACKAGE_NAME" = "$NEW_PACKAGE_NAME" ]; then
  echo "✅ Package Name / Bundle ID is already \"$NEW_PACKAGE_NAME\" (preserved untouched)"
  exit 0
fi

echo "🔄 Changing App Package Name / Bundle ID to: \"$NEW_PACKAGE_NAME\"..."

# 1. Update Android Gradle configuration (build.gradle.kts)
if [ -f "$ROOT_DIR/android/app/build.gradle.kts" ]; then
  sedi -E "s/namespace = \"[^\"]+\"/namespace = \"$NEW_PACKAGE_NAME\"/g" "$ROOT_DIR/android/app/build.gradle.kts"
  if grep -q 'applicationId = if (isUat)' "$ROOT_DIR/android/app/build.gradle.kts"; then
    sedi -E "s/applicationId = if \(isUat\) \"[^\"]+\" else \"[^\"]+\"/applicationId = if (isUat) \"$NEW_PACKAGE_NAME.uat\" else \"$NEW_PACKAGE_NAME\"/g" "$ROOT_DIR/android/app/build.gradle.kts"
  else
    sedi -E "s/applicationId = \"[^\"]+\"/applicationId = \"$NEW_PACKAGE_NAME\"/g" "$ROOT_DIR/android/app/build.gradle.kts"
  fi
  echo "  ✅ Android: Updated namespace and applicationId in build.gradle.kts"
fi

# 2. Relocate and update ALL Android Kotlin source files under the package directory
PACKAGE_PATH=$(echo "$NEW_PACKAGE_NAME" | tr '.' '/')
TARGET_KOTLIN_DIR="$ROOT_DIR/android/app/src/main/kotlin/$PACKAGE_PATH"
EXISTING_MAIN_KT=$(find "$ROOT_DIR/android/app/src/main/kotlin" -name "MainActivity.kt" 2>/dev/null | head -n 1 || true)

if [ -n "$EXISTING_MAIN_KT" ] && [ -f "$EXISTING_MAIN_KT" ]; then
  EXISTING_KOTLIN_DIR="$(dirname "$EXISTING_MAIN_KT")"
  mkdir -p "$TARGET_KOTLIN_DIR"
  if [ "$EXISTING_KOTLIN_DIR" != "$TARGET_KOTLIN_DIR" ]; then
    for kt_file in "$EXISTING_KOTLIN_DIR"/*.kt; do
      [ -f "$kt_file" ] || continue
      mv "$kt_file" "$TARGET_KOTLIN_DIR/$(basename "$kt_file")"
    done
    find "$ROOT_DIR/android/app/src/main/kotlin" -type d -empty -delete 2>/dev/null || true
  fi
  for kt_file in "$TARGET_KOTLIN_DIR"/*.kt; do
    [ -f "$kt_file" ] || continue
    sedi -E "s/^package [a-zA-Z0-9_.]+/package $NEW_PACKAGE_NAME/g" "$kt_file"
  done
  echo "  ✅ Android: Relocated and updated Kotlin sources -> $PACKAGE_PATH/"
fi

# 3. Relocate and update Android Patrol test runner sources
EXISTING_TEST_JAVA=$(find "$ROOT_DIR/android/app/src/androidTest/java" -name "MainActivityTest.java" 2>/dev/null | head -n 1 || true)
TARGET_TEST_DIR="$ROOT_DIR/android/app/src/androidTest/java/$PACKAGE_PATH"
if [ -n "$EXISTING_TEST_JAVA" ] && [ -f "$EXISTING_TEST_JAVA" ]; then
  EXISTING_TEST_DIR="$(dirname "$EXISTING_TEST_JAVA")"
  mkdir -p "$TARGET_TEST_DIR"
  if [ "$EXISTING_TEST_DIR" != "$TARGET_TEST_DIR" ]; then
    for test_file in "$EXISTING_TEST_DIR"/*.java "$EXISTING_TEST_DIR"/*.kt; do
      [ -f "$test_file" ] || continue
      mv "$test_file" "$TARGET_TEST_DIR/$(basename "$test_file")"
    done
    find "$ROOT_DIR/android/app/src/androidTest/java" -type d -empty -delete 2>/dev/null || true
  fi
  for test_file in "$TARGET_TEST_DIR"/*.java "$TARGET_TEST_DIR"/*.kt; do
    [ -f "$test_file" ] || continue
    sedi -E "s/^package [a-zA-Z0-9_.]+/package $NEW_PACKAGE_NAME/g" "$test_file"
  done
  echo "  ✅ Android: Relocated and updated androidTest sources -> $PACKAGE_PATH/"
fi

# 4. Android Firebase credential isolation (Law 5)
# Committed *.example files and gitignored google-services.json remain untouched.
echo "  ℹ️  Android Firebase Note: Gitignored 'android/app/google-services.json' is intentionally untouched."
echo "     ⚠️  Developer Action Required: Download the official 'google-services.json' from Firebase Console for '$NEW_PACKAGE_NAME' and place it in 'android/app/'."

# 5. Update Linux CMakeLists.txt APPLICATION_ID
if [ -f "$ROOT_DIR/linux/CMakeLists.txt" ]; then
  sedi -E "s/set\(APPLICATION_ID \"[^\"]+\"\)/set(APPLICATION_ID \"$NEW_PACKAGE_NAME\")/g" "$ROOT_DIR/linux/CMakeLists.txt"
  echo "  ✅ Linux: Updated APPLICATION_ID in CMakeLists.txt"
fi

# 6. Update iOS Bundle Identifier in project.pbxproj safely without clobbering extensions
if [ -f "$ROOT_DIR/ios/Runner.xcodeproj/project.pbxproj" ]; then
  TARGET_FILE="$ROOT_DIR/ios/Runner.xcodeproj/project.pbxproj" NEW_PKG="$NEW_PACKAGE_NAME" python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
new_pkg = os.environ["NEW_PKG"]
with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

updated = re.sub(
    r'PRODUCT_BUNDLE_IDENTIFIER = [a-zA-Z0-9_.-]+?(?:\.(RunnerTests|MediaDownloadWidget))?;',
    lambda m: f"PRODUCT_BUNDLE_IDENTIFIER = {new_pkg}.{m.group(1)};" if m.group(1) else f"PRODUCT_BUNDLE_IDENTIFIER = {new_pkg};",
    content,
)
if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
PY
  echo "  ✅ iOS: Updated PRODUCT_BUNDLE_IDENTIFIER in project.pbxproj"
fi

# 7. iOS Firebase credential isolation (Law 5)
# Committed *.example files and gitignored GoogleService-Info.plist remain untouched.
echo "  ℹ️  iOS Firebase Note: Gitignored 'ios/Runner/GoogleService-Info.plist' is intentionally untouched."
echo "     ⚠️  Developer Action Required: Download the official 'GoogleService-Info.plist' from Firebase Console for '$NEW_PACKAGE_NAME' and place it in 'ios/Runner/'."

# 8. Update iOS App Group Entitlements & ActionStore
for ent in "$ROOT_DIR/ios/Runner/Runner.entitlements" "$ROOT_DIR/ios/MediaDownloadWidgetExtension.entitlements"; do
  if [ -f "$ent" ]; then
    sedi -E "s|<string>group\.[a-zA-Z0-9_.]+</string>|<string>group.$NEW_PACKAGE_NAME</string>|g" "$ent"
    echo "  ✅ iOS: Updated app group in $(basename "$ent")"
  fi
done
if [ -f "$ROOT_DIR/ios/MediaDownloadWidget/MediaDownloadLiveActivityActionStore.swift" ]; then
  sedi -E "s/static let appGroupId = \"group\.[^\"]+\"/static let appGroupId = \"group.$NEW_PACKAGE_NAME\"/g" "$ROOT_DIR/ios/MediaDownloadWidget/MediaDownloadLiveActivityActionStore.swift"
  echo "  ✅ iOS: Updated appGroupId in MediaDownloadLiveActivityActionStore.swift"
fi

# 9. Update iOS Info.plist CFBundleURLName and background task identifiers
if [ -f "$ROOT_DIR/ios/Runner/Info.plist" ]; then
  TARGET_FILE="$ROOT_DIR/ios/Runner/Info.plist" NEW_PKG="$NEW_PACKAGE_NAME" python3 - <<'PY'
import os, re

path = os.environ["TARGET_FILE"]
new_pkg = os.environ["NEW_PKG"]
with open(path, "r", encoding="utf-8") as fp:
    content = fp.read()

updated = re.sub(
    r'(<key>CFBundleURLName</key>\s*<string>)[^<]*(</string>)',
    lambda m: f"{m.group(1)}{new_pkg}{m.group(2)}",
    content,
)
updated = re.sub(
    r'<string>[a-zA-Z0-9_.]+\.download</string>',
    f"<string>{new_pkg}.download</string>",
    updated,
)
updated = re.sub(
    r'<string>[a-zA-Z0-9_.]+\.calendar-sync</string>',
    f"<string>{new_pkg}.calendar-sync</string>",
    updated,
)
if updated != content:
    with open(path, "w", encoding="utf-8") as fp:
        fp.write(updated)
PY
  echo "  ✅ iOS: Updated Info.plist CFBundleURLName and background identifiers"
fi

# 10. Update iOS AppDelegate.swift bundle-prefixed queue and BGTask identifiers
if [ -f "$ROOT_DIR/ios/Runner/AppDelegate.swift" ]; then
  sedi -E "s/\"[a-zA-Z0-9_.]+\.audio\.compress\"/\"$NEW_PACKAGE_NAME.audio.compress\"/g" "$ROOT_DIR/ios/Runner/AppDelegate.swift"
  sedi -E "s/\"[a-zA-Z0-9_.]+\.calendar-sync\"/\"$NEW_PACKAGE_NAME.calendar-sync\"/g" "$ROOT_DIR/ios/Runner/AppDelegate.swift"
fi

# 11. Update patrol section in pubspec.yaml
if [ -f "$ROOT_DIR/pubspec.yaml" ]; then
  sedi -E "s/package_name:[[:space:]]*[a-zA-Z0-9_.]+/package_name: $NEW_PACKAGE_NAME/g" "$ROOT_DIR/pubspec.yaml"
  sedi -E "s/bundle_id:[[:space:]]*[a-zA-Z0-9_.]+/bundle_id: $NEW_PACKAGE_NAME/g" "$ROOT_DIR/pubspec.yaml"
  echo "  ✅ pubspec.yaml: Updated patrol package_name and bundle_id"
fi

# 12. Update release, preflight, CI, and E2E scripts PACKAGE_BASE / PACKAGE_NAME
# Strictly targets literal assignments (excluding dynamic ${...} expressions).
for script_name in preflight_check.sh release_android.sh release_ios.sh; do
  if [ -f "$ROOT_DIR/scripts/$script_name" ]; then
    sedi -E "s/PACKAGE_BASE=\"[^\"\$]*\"/PACKAGE_BASE=\"$NEW_PACKAGE_NAME\"/g" "$ROOT_DIR/scripts/$script_name"
    echo "  ✅ $script_name: Updated PACKAGE_BASE"
  fi
done

if [ -f "$ROOT_DIR/.github/workflows/build_android.yaml" ]; then
  sedi -E "s/PACKAGE_BASE=\"[^\"\$]*\"/PACKAGE_BASE=\"$NEW_PACKAGE_NAME\"/g" "$ROOT_DIR/.github/workflows/build_android.yaml"
  echo "  ✅ build_android.yaml: Updated PACKAGE_BASE"
fi

if [ -f "$ROOT_DIR/scripts/test_e2e.sh" ]; then
  sedi -E "s/PACKAGE_NAME=\"\\\$\{PACKAGE_NAME:-[^\}]*\}\"/PACKAGE_NAME=\"\${PACKAGE_NAME:-$NEW_PACKAGE_NAME}\"/g" "$ROOT_DIR/scripts/test_e2e.sh"
  echo "  ✅ test_e2e.sh: Updated default PACKAGE_NAME"
fi

echo "🎉 Package name / Bundle ID successfully changed to \"$NEW_PACKAGE_NAME\"!"
