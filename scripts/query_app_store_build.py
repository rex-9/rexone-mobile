#!/usr/bin/env python3
"""App Store Connect build number query helper.

Shared counterpart to scripts/upload_play_store.rb --next-version-code.
Uses Python stdlib and openssl only (zero external packages).

Reads App Store Connect credentials from CLI arguments, environment variables
(APP_STORE_KEY_ID, APP_STORE_ISSUER_ID, APP_STORE_KEY_PATH), or
~/.appstoreconnect/credentials. Never reads project .env files.

Exit codes:
  0: Success (prints a single integer to stdout)
  1: Invalid arguments, signing error, API error, or network failure
  2: Missing App Store Connect credentials or private key file
"""

from __future__ import annotations

import argparse
import base64
import glob
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Dict, List, Optional, Tuple

ASC_API_BASE = "https://api.appstoreconnect.apple.com/v1"
CREDENTIALS_FILE = Path.home() / ".appstoreconnect" / "credentials"
PRIVATE_KEY_DIRS = (
    Path.home() / ".appstoreconnect" / "private_keys",
    Path.home() / ".private_keys",
)
MAX_PAGES = 10
REQUEST_TIMEOUT_SECONDS = 15


def load_credentials_file(path: Path) -> Dict[str, str]:
    """Parse export KEY=VALUE lines from ~/.appstoreconnect/credentials."""
    values: Dict[str, str] = {}
    if not path.is_file():
        return values

    try:
        content = path.read_text(encoding="utf-8")
    except OSError:
        return values

    for raw_line in content.splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("export "):
            line = line[len("export "):].strip()
        if "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in ("'", '"'):
            value = value[1:-1]
        if key in ("APP_STORE_KEY_ID", "APP_STORE_ISSUER_ID", "APP_STORE_KEY_PATH") and value:
            values[key] = value
    return values


def discover_key_id() -> str:
    """Auto-discover Key ID from AuthKey_<KEY_ID>.p8 in standard directories."""
    for directory in PRIVATE_KEY_DIRS:
        pattern = str(directory / "AuthKey_*.p8")
        matches = sorted(glob.glob(pattern))
        if matches:
            filename = os.path.basename(matches[0])
            match = re.match(r"^AuthKey_(.+)\.p8$", filename)
            if match:
                return match.group(1)
    return ""


def discover_key_path(key_id: str) -> str:
    """Locate AuthKey_<key_id>.p8 in standard App Store Connect directories."""
    if not key_id:
        return ""
    filename = f"AuthKey_{key_id}.p8"
    for directory in PRIVATE_KEY_DIRS:
        candidate = directory / filename
        if candidate.is_file():
            return str(candidate)
    return ""


def resolve_credentials(args: argparse.Namespace) -> Tuple[str, str, str]:
    """Resolve (key_id, issuer_id, key_path) from CLI, env, and ~/.appstoreconnect."""
    file_creds = load_credentials_file(CREDENTIALS_FILE)

    key_id = (
        args.key_id
        or os.environ.get("APP_STORE_KEY_ID", "")
        or file_creds.get("APP_STORE_KEY_ID", "")
    ).strip()
    issuer_id = (
        args.issuer_id
        or os.environ.get("APP_STORE_ISSUER_ID", "")
        or file_creds.get("APP_STORE_ISSUER_ID", "")
    ).strip()
    key_path = (
        args.key_path
        or os.environ.get("APP_STORE_KEY_PATH", "")
        or file_creds.get("APP_STORE_KEY_PATH", "")
    ).strip()

    if not key_id:
        key_id = discover_key_id()

    if not key_path and key_id:
        key_path = discover_key_path(key_id)

    missing: List[str] = []
    if not key_id:
        missing.append("APP_STORE_KEY_ID")
    if not issuer_id:
        missing.append("APP_STORE_ISSUER_ID")
    if not key_path or not os.path.isfile(key_path):
        missing.append(f"private key file (AuthKey_{key_id or '<KEY_ID>'}.p8)")

    if missing:
        print(
            "App Store Connect credentials missing: " + ", ".join(missing),
            file=sys.stderr,
        )
        sys.exit(2)

    return key_id, issuer_id, key_path


def base64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def der_signature_to_raw(der: bytes) -> bytes:
    """Convert an ASN.1 DER ECDSA signature into raw 64-byte R||S for ES256 JWT."""
    if len(der) < 8 or der[0] != 0x30:
        raise ValueError("Invalid DER signature header")
    offset = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    if offset + 2 > len(der) or der[offset] != 0x02:
        raise ValueError("Invalid DER integer tag for r")
    r_len = der[offset + 1]
    r_start = offset + 2
    r_end = r_start + r_len
    if r_end > len(der):
        raise ValueError("Truncated DER integer for r")
    r_bytes = der[r_start:r_end].lstrip(b"\x00")

    s_offset = r_end
    if s_offset + 2 > len(der) or der[s_offset] != 0x02:
        raise ValueError("Invalid DER integer tag for s")
    s_len = der[s_offset + 1]
    s_start = s_offset + 2
    s_end = s_start + s_len
    if s_end > len(der):
        raise ValueError("Truncated DER integer for s")
    s_bytes = der[s_start:s_end].lstrip(b"\x00")

    return r_bytes.rjust(32, b"\x00")[-32:] + s_bytes.rjust(32, b"\x00")[-32:]


def build_jwt(key_path: str, key_id: str, issuer_id: str) -> str:
    """Create a short-lived ES256 App Store Connect API JWT using openssl."""
    now = int(time.time())
    header = base64url(
        json.dumps(
            {"alg": "ES256", "kid": key_id, "typ": "JWT"},
            separators=(",", ":"),
        ).encode("utf-8")
    )
    payload = base64url(
        json.dumps(
            {
                "iss": issuer_id,
                "iat": now,
                "exp": now + 300,
                "aud": "appstoreconnect-v1",
            },
            separators=(",", ":"),
        ).encode("utf-8")
    )
    signing_input = f"{header}.{payload}".encode("ascii")

    try:
        result = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", key_path],
            input=signing_input,
            capture_output=True,
            check=True,
        )
    except FileNotFoundError as exc:
        raise RuntimeError("openssl executable not found in PATH") from exc
    except subprocess.CalledProcessError as exc:
        stderr = exc.stderr.decode("utf-8", errors="replace").strip()
        raise RuntimeError(f"openssl failed to sign JWT: {stderr}") from exc

    raw_signature = der_signature_to_raw(result.stdout)
    return f"{header}.{payload}.{base64url(raw_signature)}"


def asc_get(url: str, token: str) -> dict:
    """Execute an authenticated GET request against App Store Connect API."""
    request = urllib.request.Request(
        url,
        headers={
            "Authorization": f"Bearer {token}",
            "Accept": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=REQUEST_TIMEOUT_SECONDS) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="replace")
        detail = body
        try:
            parsed = json.loads(body)
            errors = parsed.get("errors", [])
            if errors and isinstance(errors, list):
                first = errors[0]
                detail = first.get("detail") or first.get("title") or body
        except ValueError:
            pass
        raise RuntimeError(f"App Store Connect API HTTP {exc.code}: {detail}") from exc
    except urllib.error.URLError as exc:
        raise RuntimeError(f"App Store Connect network error: {exc.reason}") from exc


def find_app_id(bundle_id: str, token: str) -> Optional[str]:
    """Return the App Store Connect numeric app ID for a bundle identifier."""
    query = urllib.parse.urlencode(
        {
            "filter[bundleId]": bundle_id,
            "fields[apps]": "bundleId",
        }
    )
    data = asc_get(f"{ASC_API_BASE}/apps?{query}", token)
    apps = data.get("data", [])
    if not apps:
        return None
    return str(apps[0]["id"])


def fetch_max_build_number(
    app_id: str,
    token: str,
    version_name: Optional[str] = None,
) -> int:
    """Fetch the highest numeric CFBundleVersion for an app (global or per-version)."""
    params = {
        "filter[app]": app_id,
        "fields[builds]": "version",
        "limit": "200",
    }
    if version_name is not None:
        params["filter[preReleaseVersion.version]"] = version_name
    else:
        params["sort"] = "-uploadedDate"

    next_url: Optional[str] = f"{ASC_API_BASE}/builds?{urllib.parse.urlencode(params)}"
    max_build = 0
    pages = 0

    while next_url and pages < MAX_PAGES:
        payload = asc_get(next_url, token)
        for item in payload.get("data", []):
            raw_version = str(item.get("attributes", {}).get("version", "")).strip()
            if raw_version.isdigit():
                numeric = int(raw_version)
                if numeric > max_build:
                    max_build = numeric
        next_url = payload.get("links", {}).get("next")
        pages += 1

    return max_build


def parse_args(argv: List[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Query App Store Connect build numbers for an iOS bundle ID."
    )
    parser.add_argument(
        "--bundle-id",
        required=True,
        help="Apple bundle identifier (e.g. com.example.app or com.example.app.uat)",
    )
    mode_group = parser.add_mutually_exclusive_group(required=True)
    mode_group.add_argument(
        "--next-for-version",
        metavar="X.Y.Z",
        help="Print max(build for CFBundleShortVersionString X.Y.Z) + 1 (1 if none)",
    )
    mode_group.add_argument(
        "--max-global",
        action="store_true",
        help="Print highest numeric CFBundleVersion across all versions (0 if none)",
    )
    parser.add_argument(
        "--key-id",
        default="",
        help="App Store Connect API Key ID (defaults to env or ~/.appstoreconnect/credentials)",
    )
    parser.add_argument(
        "--issuer-id",
        default="",
        help="App Store Connect API Issuer UUID (defaults to env or ~/.appstoreconnect/credentials)",
    )
    parser.add_argument(
        "--key-path",
        default="",
        help="Path to AuthKey_<KEY_ID>.p8 (defaults to ~/.appstoreconnect/private_keys/)",
    )
    return parser.parse_args(argv)


def main(argv: List[str]) -> int:
    args = parse_args(argv)
    bundle_id = args.bundle_id.strip()
    if not bundle_id:
        print("Error: --bundle-id cannot be empty.", file=sys.stderr)
        return 1

    key_id, issuer_id, key_path = resolve_credentials(args)

    try:
        token = build_jwt(key_path, key_id, issuer_id)
        app_id = find_app_id(bundle_id, token)

        if args.max_global:
            if not app_id:
                print(0)
                return 0
            print(fetch_max_build_number(app_id, token, version_name=None))
            return 0

        version_name = args.next_for_version.strip()
        if not version_name:
            print("Error: --next-for-version cannot be empty.", file=sys.stderr)
            return 1

        if not app_id:
            print(1)
            return 0
        latest_for_version = fetch_max_build_number(app_id, token, version_name=version_name)
        print(latest_for_version + 1)
        return 0
    except Exception as exc:
        print(f"App Store Connect query error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
