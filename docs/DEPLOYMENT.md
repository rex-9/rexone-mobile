# Mobile Store Deployment & CI/CD Architecture: Android & iOS

> **Platforms:** Google Play Store (Internal / Closed / Production) & Apple App Store / TestFlight  
> **Model:** Hybrid Sovereign Architecture (Cloud Linux CI/CD for Android + Local Apple Silicon CLI for iOS)  
> **Environments:** Side-by-side Dual-App Architecture (Production vs. UAT / Staging)  
> **Ecosystem Companions:**  
> • [RexOne Core: Production Deployment Guide](https://github.com/rex-9/rexone-core/blob/dev/docs/DEPLOYMENT.md)  
> • [RexOne Web: Production Deployment Guide](https://github.com/rex-9/rexone-web/blob/dev/docs/DEPLOYMENT.md)  

---

## 🏛️ 1. Architecture Overview & Strategy

RexOne Mobile features a disciplined, cost-engineered **hybrid release architecture**:

```mermaid
flowchart TD
    subgraph DevWorkspace ["💻 Local Workstation (Dev Workflow)"]
        DevBranch["dev branch\n(Features, Fixes, Local Emulators)"]
        TestGate["Pre-flight Checks\n./scripts/check_locales.sh\n./scripts/check_secrets.sh\nflutter test"]
    end

    subgraph DualBranches ["🔀 Git Deployment Branches"]
        UatBranch["uat branch\n(Staging / QA)"]
        MainBranch["main branch\n(Production)"]
    end

    subgraph AndroidCI ["🤖 Android Automated Cloud Pipeline (GitHub Actions - Free Linux Runners)"]
        GH_UAT["Trigger: push to uat\n• Injects .env.uat\n• Injects Keystore & Google Services\n• Compiles UAT APK & AAB\n• Tags Pre-Release\n• Uploads to Google Play Internal (UAT)"]
        GH_PROD["Trigger: push to main\n• Injects .env.prod\n• Injects Keystore & Google Services\n• Compiles Prod APK & AAB\n• Tags GitHub Release\n• Uploads to Google Play Internal (Prod)"]
    end

    subgraph ApplePipeline ["🍎 iOS Local Apple Silicon Pipeline (Zero Cloud Cost)"]
        IOS_UAT["./scripts/release_ios.sh uat\n• Native M-series speed (~90s)\n• Injects .env.uat\n• Validates with Apple\n• Uploads to TestFlight (UAT)"]
        IOS_PROD["./scripts/release_ios.sh prod\n• Native M-series speed (~90s)\n• Injects .env.prod\n• Validates with Apple\n• Uploads to TestFlight (Prod)"]
    end

    DevBranch --> TestGate
    TestGate -->|Merge / PR| UatBranch
    TestGate -->|Merge / PR| MainBranch

    UatBranch --> GH_UAT
    MainBranch --> GH_PROD

    UatBranch -.->|On macOS| IOS_UAT
    MainBranch -.->|On macOS| IOS_PROD
```

### 1.1 The Hybrid Sovereign Release Strategy
- **Android on GitHub Actions**: Runs on standard `ubuntu-latest` Linux runners. Completely covered by standard GitHub Actions free tier quotas. Automated compilation of release `.apk` (for direct tester sideloads / GitHub Releases) and `.aab` (optimized Android App Bundle), followed by direct upload to Google Play **Internal Testing** via Google Cloud Service Account API.
- **iOS on Local Apple Silicon**: GitHub Actions charges 10x compute minutes for macOS runners with long queue times and high cost. A modern M-series Mac compiles an iOS release `.ipa` in under 90 seconds. With [`./scripts/release_ios.sh`](../scripts/release_ios.sh), pre-validation (`xcrun altool --validate-app`) and upload to Apple TestFlight (`xcrun altool --upload-app`) are executed in a single command with zero cloud bill.

---

### 1.2 Side-by-Side Dual-App Distribution (Prod vs UAT)

To eliminate testing friction, RexOne Mobile compiles into two distinct native applications that can be installed **side-by-side on the same physical smartphone**:

| Dimension | Production App | UAT / Staging App |
| :--- | :--- | :--- |
| **Git Branch** | `main` | `uat` |
| **Public Display Name** | `RexOne` | `RexOne UAT` |
| **Store Application ID** | `com.rex9.rexone` | `com.rex9.rexone.uat` |
| **Deep Link URL Scheme** | `rexone://` | `rexone-uat://` |
| **Configuration File** | `.env.prod` | `.env.uat` |
| **Google Play Track** | Internal Testing (`com.rex9.rexone`) | Internal Testing (`com.rex9.rexone.uat`) |
| **Apple TestFlight** | `RexOne` app record | `RexOne UAT` app record |
| **S3 Storage Isolation** | `prod/` folder prefix | `uat/` folder prefix |

> [!WARNING]
> **Dev & Prod Physical Device Overwrite Behavior**:
> Both local Development (`.env.dev`) and Production (`.env.prod`) compile under the primary base application ID (`com.rex9.rexone`).
> Deploying a local development build directly to a physical smartphone that already has the Production app installed will **overwrite** the Production app.
> To test pre-release features without replacing your installed Production app on physical devices, use **UAT / Staging** (`com.rex9.rexone.uat`), which possesses an isolated application ID and installs completely side-by-side.

> [!NOTE]
> **Static `namespace` vs Dynamic `applicationId`**:
> Android Gradle Plugin (AGP 8+) requires `namespace = "com.rex9.rexone"` to remain static so Kotlin `BuildConfig` and `R` classes compile without directory refactoring. Only `applicationId` switches dynamically based on `TARGET_ENV`, which is what Google Play and the Android OS inspect.

---

## 🛠️ 2. Prerequisites & Initial Readiness Checklist

Before configuring store accounts and CI secrets, verify your workstation environment:

1. **Flutter & Dart**: Flutter 3.x on the `stable` channel (`flutter --version`).
2. **Java JDK**: OpenJDK 21 (`java -version`).
   *(Required by Gradle 8.x / AGP 8.x. The scripts automatically detect macOS `java_home -v 21` or Homebrew `openjdk@21`).*
3. **Xcode**: Xcode 15+ installed with Command Line Tools (`xcode-select -p`).
4. **Firebase Configuration Files**:
   - `android/app/google-services.json` (must contain entries for both `com.rex9.rexone` and `com.rex9.rexone.uat`).
   - `ios/Runner/GoogleService-Info.plist`.
5. **Local Environment Files**: Ensure `.env.prod` and `.env.uat` are populated with proper API URLs and encryption keys.

---

## 🤖 3. Android Deployment Setup: Step-by-Step

Follow this 5-step sequence: **Generate Keystore ➔ Configure Google Cloud & Play Console ➔ Configure Google Sign-In OAuth ➔ Save GitHub Secrets ➔ Push and Let CI Handle It.**

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Developer
    participant Script as Local Helper Scripts
    participant GCP as Google Cloud & Play Console
    participant GH as GitHub Secrets & Actions
    participant Store as Google Play Store

    Dev->>Script: Run ./scripts/generate_keystore.sh rexone upload
    Script-->>Dev: Creates .jks & .pem, copies Base64 to clipboard
    Dev->>GCP: Create Service Account, download JSON key
    Dev->>Store: Create App & manually upload 1st AAB (registers upload cert)
    Dev->>GCP: Create Android OAuth 2.0 Clients (1 per SHA-1) & Publish OAuth App
    Dev->>Script: Re-download google-services.json & run ./scripts/copy_play_store_key.sh rexone
    Script-->>Dev: Copies JSON key & Firebase config to clipboard
    Dev->>GH: Paste secrets (Keystore, Play Key, Google Services, .env)
    Dev->>GH: Push commit to uat or main branch
    GH->>Store: CI automatically compiles AAB & uploads to Internal Testing!
```

---

### Step 3.1: Generate Android Upload Keystore (One-Time)

Generate your production signing key using the automated generator:

```bash
./scripts/generate_keystore.sh rexone upload
```

#### What this script does automatically:
1. Prompts you for a keystore password (store this in your password manager).
2. Generates an RSA 2048-bit release keystore valid for 10,000 days.
3. Saves to `android/keystores/rexone-upload-keystore.jks` and mirrors a safe backup to `~/.android/keystores/`.
4. Exports the public certificate: `android/keystores/rexone-upload-cert.pem`.
5. Encodes the keystore to Base64 and **automatically copies it to your macOS clipboard** (`pbcopy`).

---

### Step 3.2: Google Cloud & Play Console API Setup (One-Time)

To allow GitHub Actions to publish builds directly to Google Play without human intervention:

#### 1. Create Google Cloud Service Account
1. Open [Google Cloud Console](https://console.cloud.google.com) with the account owning your Google Play developer console.
2. Select or create your project (e.g. `rexone-mobile`).
3. Navigate to **IAM & Admin** ➔ **Service Accounts** ➔ **Create Service Account**.
   - Name: `play-store-publisher`
   - Role: **Service Account User**
4. Click into the newly created service account ➔ **Keys** tab ➔ **Add Key** ➔ **Create new key** ➔ **JSON**.
5. Rename the downloaded Google Cloud JSON (usually named `<project-id>-<hash>.json`) to your app slug (`rexone`, or your rebranded slug) and save it to:
   ```text
   android/keystores/<app_slug>-play-store-key.json
   ```
   For example, for RexOne: `android/keystores/rexone-play-store-key.json`. Both `./scripts/release_android.sh` and `./scripts/preflight_check.sh` expect this exact `<app_slug>-play-store-key.json` filename.

> [!TIP]
> After your first manual upload below, you can publish new builds either **locally** (`./scripts/release_android.sh prod` or `uat`, which auto-increments `versionCode` and uploads via `scripts/upload_play_store.rb`) or via **GitHub Actions** (pushing to `main` / `uat`).

#### 2. Link Service Account in Google Play Console
1. Open [Google Play Console](https://play.google.com/console).
2. Navigate to **API Access** (under Developer Account settings).
3. Click **Link Google Cloud Project** and select your project.
4. Locate `play-store-publisher` under Service Accounts and click **Manage Play Console permissions**.
5. Grant the following permissions:
   - **Releases**: Create, edit, and delete draft releases; Release to production, exclude devices, and use App Bundle Explorer.
   - **Testing tracks**: Manage testing tracks and edit testing lists.
6. Click **Save Changes**.

#### 3. Initial Manual AAB Upload (Mandatory by Google)
> [!IMPORTANT]
> Google Play requires the **very first release** of any new package name to be uploaded manually through the Play Console web UI to activate the app record and register your upload certificate (`rexone-upload-cert.pem`).
> Subsequent releases are 100% automated by CI.

1. Build your initial release bundle locally:
   ```bash
   ./scripts/release_android.sh prod --bundle
   ```
2. In Google Play Console, click **Create App**:
   - App Name: `RexOne` (and `RexOne UAT` for staging)
   - Default Language & App / Game classification
3. Go to **Testing** ➔ **Internal Testing** ➔ **Create new release**.
4. Upload the generated `.aab` file from:
   ```text
   build/release-artifacts/rexone-prod-v1.0.0-b1.aab
   ```
5. Google Play App Signing will enroll your app and match your upload key certificate.
6. Repeat for `RexOne UAT` (`com.rex9.rexone.uat`) using:
   ```bash
   ./scripts/release_android.sh uat --bundle
   ```

---

### Step 3.3: Android Google Sign-In & OAuth Setup (Firebase + Google Cloud)

Android Credential Manager Google Sign-In validates two things at runtime: the signing certificate SHA-1 of the installed APK/AAB (matched against an **Android OAuth 2.0 Client ID**) and `GOOGLE_SERVER_CLIENT_ID` (which must match the project's **Web OAuth 2.0 Client ID**, `client_type: 3`). Configure this before saving GitHub Secrets or pushing to CI.

> [!IMPORTANT]
> **"Android key (auto created by Firebase)" is an API Key, NOT an OAuth 2.0 Client ID.**
> In Google Cloud Console under **APIs & Services** -> **Credentials**, the entry named `Android key (auto created by Firebase)` sits under **API Keys**. It is used for Firebase and Google API requests, not Google Sign-In OAuth. Editing or restricting that API key will never populate `oauth_client` in `google-services.json` and will not fix Android Google Sign-In.

#### 1. Understand One-SHA-1-Per-Client and Firebase Sync Behavior
- In Google Cloud Console (**Google Auth Platform** -> **Clients**, or **APIs & Services** -> **Credentials**), each **Android OAuth 2.0 Client ID** holds **only one SHA-1 certificate fingerprint**. You cannot attach multiple SHA-1s to one Android OAuth Client ID.
- Adding extra SHA-1 fingerprints in **Firebase Console** -> **Project Settings** -> **General** -> **Your apps** does not always auto-create matching Android OAuth 2.0 Client IDs or `oauth_client` entries in `google-services.json`.
- Extra SHA-1 and SHA-256 fingerprints already listed in Firebase Console do not conflict with each other and **do not need to be deleted**.

#### 2. Collect Each Signing Keystore SHA-1 Fingerprint
Gather the SHA-1 fingerprint for every keystore that signs builds of `com.rex9.rexone` (and repeat for `com.rex9.rexone.uat` if UAT uses Google Sign-In):

```bash
# Local debug keystore (for local emulators and debug runs)
keytool -list -v -keystore ~/.android/debug.keystore \
  -alias androiddebugkey -storepass android -keypass android | grep SHA1

# CI & local release upload keystore (used for direct release APKs and Play uploads)
keytool -list -v -keystore android/keystores/rexone-upload-keystore.jks \
  -alias upload | grep SHA1
```

- **Google Play App Signing SHA-1 (if different from the upload key)**: Open [Google Play Console](https://play.google.com/console) -> select your app -> **Test and release** -> **Setup** -> **App signing** -> copy the **SHA-1 certificate fingerprint** under **App signing key certificate**.

#### 3. Create One Android OAuth 2.0 Client ID Per Keystore SHA-1
Open [Google Cloud Console](https://console.cloud.google.com) and select the Google Cloud project linked to your Firebase project:

1. Navigate to **Google Auth Platform** -> **Clients** (legacy path: **APIs & Services** -> **Credentials** -> **Create Credentials** -> **OAuth client ID**).
2. Click **Create Client** and set **Application type** to **Android**.
3. Create **one separate Android OAuth 2.0 Client ID per signing SHA-1**, keeping all existing clients intact (do not delete the debug client when adding release or Play App Signing clients):
   - **Local debug keystore**: Name `Android Debug (com.rex9.rexone)`, Package name `com.rex9.rexone`, paste the debug SHA-1.
   - **CI / release upload keystore**: Name `Android Release Upload (com.rex9.rexone)`, Package name `com.rex9.rexone`, paste the `rexone-upload-keystore.jks` SHA-1.
   - **Google Play App Signing key** (if enrolled and different from the upload key): Name `Android Play App Signing (com.rex9.rexone)`, Package name `com.rex9.rexone`, paste the Play App Signing SHA-1.
   - Repeat for `com.rex9.rexone.uat` for each keystore used to sign UAT builds.
4. Confirm in **Firebase Console** -> **Project Settings** -> **General** -> **Your apps** that the same SHA-1 fingerprints are listed (existing extra SHA-1 / SHA-256 entries do not conflict and can stay).

#### 4. Publish the OAuth Consent Screen (Testing -> In Production)
If the OAuth consent screen remains in **Testing** mode, Google blocks Sign-In for every user outside the manual **Test users** list:

1. In the same Google Cloud Console project, open **Google Auth Platform** -> **Audience** (legacy path: **APIs & Services** -> **OAuth consent screen**).
2. Under **Publishing status**, check whether it says **Testing**.
3. Click **Publish App** and confirm to move the status from **Testing** to **In production**.
   *(Standard sign-in scopes such as `email`, `profile`, and `openid` do not require sensitive-scope review.)*

#### 5. Re-Download `google-services.json`, Verify `oauth_client`, and Set `GOOGLE_SERVER_CLIENT_ID`
Always re-download `google-services.json` **after** creating the Android OAuth 2.0 Client IDs in Google Cloud Console:

1. Open **Firebase Console** -> **Project Settings** -> **General** -> **Your apps** -> select your Android app -> click **Download `google-services.json`**.
2. Save the downloaded file to `android/app/google-services.json`.
3. Verify that both your release keystore SHA-1 (lowercase hex without colons, `client_type: 1`) and the Web OAuth Client (`client_type: 3`) appear inside `oauth_client`:
   ```bash
   python3 -c '
   import json
   data = json.load(open("android/app/google-services.json"))
   for c in data.get("client", []):
       pkg = c["client_info"]["android_client_info"]["package_name"]
       entries = [
           (o.get("client_type"), o.get("android_info", {}).get("certificate_hash"), o.get("client_id"))
           for o in c.get("oauth_client", [])
       ]
       print(pkg, entries)
   '
   ```
4. Copy the `client_id` from the `oauth_client` entry with `"client_type": 3` (the Web OAuth Client ending in `.apps.googleusercontent.com`).
5. Set `GOOGLE_SERVER_CLIENT_ID` in local `.env.prod` and `.env.uat` to that Web OAuth Client ID, and mirror those files into GitHub Secrets `ENV_PROD` and `ENV_UAT`.
6. Run `./scripts/preflight_check.sh android prod` (and `uat`) locally to confirm **Android Google Sign-In OAuth** passes.
7. Update GitHub Secret `ANDROID_GOOGLE_SERVICES_JSON` using `./scripts/copy_google_services_android.sh`, update `ENV_PROD` / `ENV_UAT` if changed, and re-run the Android CI workflow.

---

### Step 3.4: Configure GitHub Repository Secrets (One-Time)

In your GitHub repository, go to **Settings** ➔ **Secrets and variables** ➔ **Actions** ➔ **New repository secret**.

Use the bundled clipboard helper scripts to copy each value in one keystroke:

| Secret Name | Clipboard Command / Helper Script | Purpose |
| :--- | :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | `./scripts/copy_keystore_base64.sh rexone` | Base64-encoded upload keystore |
| `KEYSTORE_PASSWORD` | *(Your keystore password)* | Password for the `.jks` file |
| `KEY_ALIAS` | `upload` | Alias name inside keystore |
| `KEY_PASSWORD` | *(Your key alias password)* | Password for the key alias |
| `PLAY_STORE_JSON_KEY` | `./scripts/copy_play_store_key.sh rexone` | Google Cloud Service Account JSON content |
| `ANDROID_GOOGLE_SERVICES_JSON`| `./scripts/copy_google_services_android.sh` | Full text of `android/app/google-services.json` |
| `IOS_GOOGLE_SERVICES_PLIST` | `./scripts/copy_google_services_ios.sh` | Full text of `ios/Runner/GoogleService-Info.plist` |
| `ENV_PROD` | `pbcopy < .env.prod` | Production environment variables |
| `ENV_UAT` | `pbcopy < .env.uat` | Staging / UAT environment variables |

---

### Step 3.5: Automated Hands-Off Releases

Once configured, GitHub Actions handles everything automatically:

```bash
# Deploy to UAT:
git checkout uat
git merge dev
# (Push uat branch to origin)
```
- **What happens on `uat`**:
  1. GitHub Actions triggers `.github/workflows/build_android.yaml`.
  2. Injects `.env.uat`, decodes signing keystore, and writes `google-services.json`.
  3. **Fast-Fail Pre-Flight Audit**: Runs `./scripts/preflight_check.sh android uat --ci` in <1s to verify all credentials before building.
  4. Resolves the exact next `versionCode` via `scripts/upload_play_store.rb --next-version-code` (`max(pubspec_build, latest_uploaded + 1)` across bundles, APKs, and all tracks, or next sequential Git tag build if `PLAY_STORE_JSON_KEY` is omitted) and emits an informational warning if `pubspec.yaml` lags behind the store.
  5. Compiles `rexone-uat-v1.0.0-b15.apk` and `rexone-uat-v1.0.0-b15.aab`.
  6. Uploads the AAB directly to Google Play **Internal Testing** for `RexOne UAT`.
  7. Creates a GitHub Pre-Release with attached `.apk` and `.aab` for immediate direct downloads.

```bash
# Deploy to Production:
git checkout main
git merge uat
# (Push main branch to origin)
```
- **What happens on `main`**:
  1. Injects `.env.prod`, decodes production keystore, and runs the pre-flight readiness audit.
  2. Compiles production `rexone-prod-v1.0.0-b16.apk` and `rexone-prod-v1.0.0-b16.aab`.
  3. Uploads the production AAB directly to Google Play **Internal Testing** for `RexOne`.
  4. Tags a formal GitHub Release with release notes and downloadable binaries.
  5. You can promote this build to **Closed Testing**, **Open Testing**, or **Production** in Google Play Console with 1 click!

---

## 🍎 4. iOS Deployment Setup: Step-by-Step

Follow this exact 3-step sequence: **Create App Store Connect API Key ➔ Save Local Credentials ➔ Run `./scripts/release_ios.sh`.**

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Developer (macOS)
    participant Apple as App Store Connect
    participant Script as ./scripts/release_ios.sh
    participant TF as Apple TestFlight

    Dev->>Apple: Generate API Key (AuthKey_27Y2ANB78U.p8)
    Dev->>Dev: Save key to ~/.appstoreconnect/private_keys/
    Dev->>Dev: Save credentials to ~/.appstoreconnect/credentials
    Dev->>Script: Run ./scripts/release_ios.sh prod
    Script->>Script: Compiles release IPA with .env.prod
    Script->>Apple: Pre-validate with xcrun altool --validate-app
    Apple-->>Script: Validation successful (HTTP 200)
    Script->>TF: Upload to TestFlight with xcrun altool --upload-app
    TF-->>Dev: Build processing on App Store Connect!
```

---

### Step 4.1: Generate App Store Connect API Key (One-Time)

Apple allows zero-prompt CLI uploads via App Store Connect API keys (`.p8`):

1. Sign in to [App Store Connect](https://appstoreconnect.apple.com).
2. Go to **Users and Access** ➔ **Integrations** tab ➔ **App Store Connect API**.
3. Click the `+` button to generate a new API Key:
   - **Name**: `RexOne Release Key` (or your app name)
   - **Access**: **App Manager** (or Admin)
4. Record your **Issuer ID** (UUID near top of page, e.g. `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`).
5. Record your **Key ID** (10-character code, e.g. `27Y2ANB78U`).
6. Click **Download API Key** to download `AuthKey_<KEY_ID>.p8`.
   > [!WARNING]
   > Apple only allows you to download this file **once**. Store it securely.

---

### Step 4.2: Setup Local Credentials File (One-Time)

On your macOS workstation, save credentials to make all future builds 100% zero-prompt:

```bash
# 1. Create secure local directory
mkdir -p ~/.appstoreconnect/private_keys

# 2. Copy your downloaded .p8 key file
cp /path/to/AuthKey_<KEY_ID>.p8 ~/.appstoreconnect/private_keys/

# 3. Create credentials file
cat <<EOF > ~/.appstoreconnect/credentials
export APP_STORE_KEY_ID="<KEY_ID>"
export APP_STORE_ISSUER_ID="<ISSUER_UUID>"
EOF

# 4. Lock permissions to your user only
chmod 600 ~/.appstoreconnect/credentials
chmod 600 ~/.appstoreconnect/private_keys/AuthKey_*.p8
```

*(If you execute `./scripts/release_ios.sh` without this file, it will interactively prompt for your Key ID and Issuer ID and offer to save it for you automatically).*

---

### Step 4.3: App Store App Registration (One-Time)

1. In [Apple Developer Member Center](https://developer.apple.com/account):
   - Register App IDs under **Certificates, Identifiers & Profiles**:
     - `com.rex9.rexone` (Production)
     - `com.rex9.rexone.uat` (UAT / Staging)
   - Enable required capabilities: **Push Notifications**, **Associated Domains**, **Background Modes**.
2. In [App Store Connect](https://appstoreconnect.apple.com/apps):
   - Click `+` ➔ **New App**:
     - Name: `RexOne` (and `RexOne UAT`)
     - Bundle ID: select `com.rex9.rexone`
     - SKU: `rexone-ios` (and `rexone-uat-ios`)

---

### Step 4.4: Deploying to TestFlight via CLI

Publishing to TestFlight requires only one command from your Mac terminal:

```bash
# Build and upload Production IPA directly to TestFlight:
./scripts/release_ios.sh prod

# Build and upload UAT Staging IPA directly to TestFlight:
./scripts/release_ios.sh uat
```

#### What the script does automatically:
1. Validates macOS platform and Xcode command-line tools (`xcrun altool`).
2. Reads app version and build number from `pubspec.yaml`, syncs with any Android CI git tag already pointing at `HEAD` (`v<version>+<build>` or `v<version>-uat+<build>`), and verifies collision safety against App Store Connect via `scripts/query_app_store_build.py --next-for-version`.
3. Injects `.env.prod` (or `.env.uat`) and compiles the native `.ipa` via Flutter.
4. Copies the IPA to `build/release-artifacts/rexone-<env>-vX.Y.Z-bN.ipa`.
5. Copies the artifact path to your clipboard (`pbcopy`) and reveals it in macOS Finder (`open -R`).
6. **Pre-validates** the IPA against Apple's ingestion servers (`xcrun altool --validate-app`).
7. **Uploads** the IPA directly to Apple TestFlight (`xcrun altool --upload-app`).

#### Useful Command Options:
```bash
# Pre-validate without uploading:
./scripts/release_ios.sh prod --validate-only

# Compile IPA locally only (offline testing):
./scripts/release_ios.sh prod --build-only

# Override build number for TestFlight monotonic requirement:
./scripts/release_ios.sh prod --build-number 25
```

---

## 🔢 5. Versioning & Synchronized Android / iOS Build Numbers

Google Play enforces a **globally monotonic `versionCode`** across all app versions (for example, if `1.0.0` reaches `45`, `1.0.1` must be `>= 46`). Apple App Store Connect enforces monotonically increasing `CFBundleVersion` per `CFBundleShortVersionString` and allows starting a new version (such as `1.0.1`) at any higher integer. To keep Android and iOS locked to the exact same build number across Prod and UAT without upload-time races, `pubspec.yaml` acts as the commit-pinned Single Source of Truth (SSOT).

### 5.1 The `version` Field in `pubspec.yaml`
```yaml
version: 1.0.0+1
```
- **`1.0.0` (Version Name)**: The public semver displayed to users on app store pages (`versionName` on Android, `CFBundleShortVersionString` on iOS).
- **`1` (Build Number)**: The shared monotonic integer (`versionCode` on Android, `CFBundleVersion` on iOS).

### 5.2 Synchronized Cross-Platform Version & Build Bumper (`update_app_version.sh`)
Before cutting a new version or synchronized QA release, run `./scripts/update_app_version.sh`. It calculates one unified floor across both Production (`com.rex9.rexone`) and UAT (`com.rex9.rexone.uat`):

- **`play_max`**: Highest uploaded `versionCode` across Prod and UAT via `scripts/upload_play_store.rb --next-version-code` (gracefully skipped if no local Play Store key is present).
- **`asc_max`**: Highest numeric `CFBundleVersion` across all versions for Prod and UAT via `scripts/query_app_store_build.py --max-global` (gracefully skipped if local App Store Connect credentials are absent).
- **`tag_max`**: Highest numeric build suffix across all local and remote `v*+*` Git tags.
- **`pubspec_build`**: Current `+N` in `pubspec.yaml`.
- **Formula**: `SYNCED_BUILD = max(play_max, asc_max, tag_max, pubspec_build) + 1`

```bash
# Bump semver and auto-compute the synchronized cross-platform build number:
./scripts/update_app_version.sh 1.0.1

# Keep current semver and bump to the next synchronized build number:
./scripts/update_app_version.sh --build

# Set an explicit build number (validated >= synchronized floor unless --force is passed):
./scripts/update_app_version.sh 1.0.1+46

# Preview the floor breakdown without modifying pubspec.yaml:
./scripts/update_app_version.sh --dry-run 1.0.1
```

### 5.3 Lockstep Build-Time Resolution (Order-Independent)
- **Android (`.github/workflows/build_android.yaml` and `./scripts/release_android.sh`)**: Queries `scripts/upload_play_store.rb --next-version-code` across all bundles, APKs, and tracks (including `draft`, `inProgress`, `halted`, and `completed`), then selects `max(pubspec_build, next_play_code)` (or `max(pubspec_build, max_tag_build + 1)` when `PLAY_STORE_JSON_KEY` is unset). When `pubspec.yaml` is already synced (for example `1.0.1+46` while Play is at `45`), Android builds exact `46` and tags `HEAD` as `v1.0.1+46` (or `v1.0.1-uat+46`). If a push happens without bumping `pubspec.yaml`, Android auto-increments safely and logs a warning to run `./scripts/update_app_version.sh --build`.
- **iOS (`./scripts/release_ios.sh`)**:
  1. Reads `pubspec.yaml` (`BASE_BUILD`).
  2. Checks whether an Android CI tag (`v<version>+<N>` or `v<version>-uat+<N>`) already points at `HEAD` and computes `TARGET_CANDIDATE = max(BASE_BUILD, HEAD_TAG_BUILD)`.
  3. Queries `scripts/query_app_store_build.py --bundle-id <pkg> --next-for-version <version>` and selects `BUILD_NUMBER = max(TARGET_CANDIDATE, NEXT_ASC_CODE)`.
- **Order Independence**:
  - **Normal release**: Run `./scripts/update_app_version.sh 1.0.1` -> commits `1.0.1+46`. Whether iOS builds first, Android builds first, or both run in parallel across `uat` and `main`, every artifact builds `1.0.1 (46)`.
  - **Unbumped hotfix**: If a hotfix is pushed directly to `main`, Android CI auto-bumps to `47` and tags `HEAD` (`v1.0.1+47`). Running `./scripts/release_ios.sh prod` on `HEAD` detects the tag and builds iOS `1.0.1 (47)`.
- **Initial `1.0.0` Continuity**: Existing `1.0.0+1` release streams stay untouched and continue working via each store's collision guard (`max(BASE_BUILD, store_next)`). Synchronized cross-platform build numbers take effect cleanly starting from the next version cut (such as `./scripts/update_app_version.sh 1.0.1`). `./scripts/preflight_check.sh` also reports a non-blocking warning whenever `pubspec.yaml` lags behind local Git tags for the current version.

---

## 🚦 6. Pre-Flight Release Checklist

RexOne Mobile includes an automated fast-fail audit script: [`./scripts/preflight_check.sh`](../scripts/preflight_check.sh). It validates all signing keys, `.p8` private keys, Google services JSON/plist, JDK 21, Xcode tools, and environment configurations in **under 1 second**, preventing wasted compile cycles, high CPU usage, and battery drain.

Both [`./scripts/release_ios.sh`](../scripts/release_ios.sh) and [`./scripts/release_android.sh`](../scripts/release_android.sh) automatically execute this preflight verification before building.

```bash
# 1. Fast-Fail Pre-Flight Release Readiness Audit (Android & iOS)
./scripts/preflight_check.sh               # Checks both platforms for Production
./scripts/preflight_check.sh ios prod      # Checks iOS TestFlight readiness
./scripts/preflight_check.sh android prod  # Checks Android Google Play readiness
./scripts/preflight_check.sh all uat       # Checks UAT / Staging readiness
./scripts/preflight_check.sh ios --build-only # Validates local IPA compilation without store uploads

# 2. Translation Parity Audit (verifies en_US and my_MM key symmetry)
./scripts/check_locales.sh

# 3. Dead Code Translation Audit (identifies unused translation keys)
./scripts/check_locales.sh --unused

# 4. Secret Scanner (ensures no real .env or secrets are staged for Git)
./scripts/check_secrets.sh

# 5. Automated Unit & Widget Test Suite
flutter test test/

# 6. Static Code Analysis
flutter analyze lib/ test/ integration_test/
```

---

## 🚒 7. Troubleshooting & Common Store Pitfalls

| Symptom / Error | Root Cause | Exact Resolution |
| :--- | :--- | :--- |
| **Android CI**: `Upload key certificate does not match` | Google Play App Signing expects a different certificate from the one used to sign the AAB | Go to Google Play Console ➔ **App Integrity** ➔ **Request upload key reset** and upload `android/keystores/rexone-upload-cert.pem`. |
| **Android CI**: `Version code X has already been used` | Play Console contains a release blocked or missed by service account permissions, or a concurrent upload occurred | Verify the service account has **Release apps** permission across all tracks in Play Console, pass `--build-number <higher_num>` locally, or sync `pubspec.yaml` via `./scripts/update_app_version.sh --build` (or `./scripts/update_app_version.sh 1.0.1+<higher_num>`). |
| **Android CI**: `Google Services JSON missing` | `ANDROID_GOOGLE_SERVICES_JSON` secret not configured in GitHub | Run `./scripts/copy_google_services_android.sh` and paste into GitHub Secrets. |
| **Android Sign-In / CI**: `Release keystore SHA-1 is missing from google-services.json oauth_client`, `ApiException: 10 / 16`, or `403 access_denied` | Release upload or Play App Signing SHA-1 lacks its own Android OAuth 2.0 Client ID (editing the Firebase API key does not create one), `GOOGLE_SERVER_CLIENT_ID` is not set to Web `client_type: 3`, `google-services.json` / `ANDROID_GOOGLE_SERVICES_JSON` is stale, or OAuth consent screen is still in **Testing** | Follow **Step 3.3**: create a separate Android OAuth 2.0 Client ID per signing SHA-1 under **Google Cloud Console -> Google Auth Platform -> Clients** (keep existing clients intact), publish the consent screen under **Audience -> Publish App**, re-download `google-services.json` and confirm the SHA-1 and Web `client_type: 3` appear in `oauth_client`, set `GOOGLE_SERVER_CLIENT_ID` in `.env.prod` / `.env.uat` and `ENV_PROD` / `ENV_UAT`, update `ANDROID_GOOGLE_SERVICES_JSON` via `./scripts/copy_google_services_android.sh`, and re-run CI. |
| **iOS**: `No suitable application records were found` | App record is missing in App Store Connect or API key lacks permissions | Create the app in App Store Connect under the registered Bundle ID (`com.rex9.rexone`). Ensure API Key has **App Manager** role. |
| **iOS**: `Asset validation failed: invalid bundle identifier` | Native `Info.plist` bundle ID does not match App Store Connect app | Check `Info.plist` and `TARGET_ENV`. Ensure both `com.rex9.rexone` and `com.rex9.rexone.uat` are registered. |
| **iOS**: `Could not locate built .ipa in build/ios/ipa/` | macOS iCloud Drive relocated build directory or created `.nosync` | `release_ios.sh` automatically checks `build.nosync/ios/ipa/`. If still missing, run `flutter clean && flutter pub get`. |
| **iOS**: `401 Unauthorized / Token expired` | Local machine time is out of sync or API Key ID / Issuer ID is mistyped | Verify `~/.appstoreconnect/credentials` values. Check macOS system clock in **System Settings** ➔ **General** ➔ **Date & Time**. |

---

## 🔄 8. Product Rebranding Workflow

When spinning off a new white-labeled or derivative product from the RexOne foundation:

```bash
# Option A: Ecosystem-wide Rebranding from Core (Recommended: synchronizes Core, Web, and Mobile)
cd ../rexone-core && ./scripts/rebrand.sh brand.config.json

# Option B: Standalone Mobile Rebranding
./scripts/rebrand.sh "Acme App" "com.acme.app" "path/to/logo.png"
```

For the comprehensive guide, automated synchronization matrix, and manual checklist, see **[Ecosystem Rebranding Guide (rexone-core/docs/REBRANDING.md)](https://github.com/rex-9/rexone-core/blob/dev/docs/REBRANDING.md)**.
