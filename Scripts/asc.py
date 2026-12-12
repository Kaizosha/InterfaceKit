#!/usr/bin/env python3
"""A small App Store Connect API client for Kaizōsha apps.

    python3 asc.py GET /v1/apps
    python3 asc.py PATCH /v1/builds/ID '{"data": ...}'

The key stays on this Mac, never in a repository. Put the key's id and its
issuer in ~/.appstoreconnect/config.json:

    {"keyId": "ABC123DEFG", "issuerId": "00000000-0000-0000-0000-000000000000"}

and the key itself at ~/.appstoreconnect/private_keys/AuthKey_<keyId>.p8,
where Xcode and altool look for it too. ASC_KEY_ID and ASC_ISSUER_ID override
the file. Signing uses openssl, so nothing needs installing.
"""
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

HOME = Path.home() / ".appstoreconnect"
API = "https://api.appstoreconnect.apple.com"


def credentials():
    """The key id, issuer id and the path of the .p8 key."""
    config = {}
    if (HOME / "config.json").exists():
        config = json.loads((HOME / "config.json").read_text())
    key_id = os.environ.get("ASC_KEY_ID") or config.get("keyId")
    issuer = os.environ.get("ASC_ISSUER_ID") or config.get("issuerId")
    if not key_id or not issuer:
        sys.exit(f"No App Store Connect key: put keyId and issuerId in {HOME / 'config.json'}")
    key = HOME / "private_keys" / f"AuthKey_{key_id}.p8"
    if not key.exists():
        sys.exit(f"No key file at {key}")
    return key_id, issuer, key


def _b64(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def token():
    """A JSON web token, good for 15 minutes."""
    key_id, issuer, key = credentials()
    head = _b64(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}).encode())
    now = int(time.time())
    body = _b64(json.dumps({"iss": issuer, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"}).encode())
    der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(key)],
                         input=f"{head}.{body}".encode(), capture_output=True, check=True).stdout

    # openssl signs in DER; a JWT wants the two 32-byte integers side by side.
    def integer(i):
        assert der[i] == 2
        n = der[i + 1]
        return der[i + 2:i + 2 + n], i + 2 + n
    i = 2 if der[1] < 128 else 2 + (der[1] & 127)
    r, i = integer(i)
    s, _ = integer(i)
    raw = r.lstrip(b"\0").rjust(32, b"\0") + s.lstrip(b"\0").rjust(32, b"\0")
    return f"{head}.{body}.{_b64(raw)}"


def call(method, path, body=None):
    """Calls the API and returns the decoded answer; errors come back as {"errors": [...]}."""
    url = path if path.startswith("http") else API + path
    request = urllib.request.Request(
        url, method=method, data=json.dumps(body).encode() if body is not None else None,
        headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request) as response:
            text = response.read()
    except urllib.error.HTTPError as error:
        text = error.read()
        if not text:
            return {"errors": [{"status": str(error.code), "detail": error.reason}]}
    return json.loads(text) if text else {}


def data(method, path, body=None):
    """Like call, but stops with the API's own message when it answers with errors."""
    answer = call(method, path, body)
    if "errors" in answer:
        detail = "; ".join(f"{e.get('status')} {e.get('title', '')} {e.get('detail', '')}".strip()
                           for e in answer["errors"])
        sys.exit(f"{method} {path}: {detail}")
    return answer.get("data")


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    payload = json.loads(sys.argv[3]) if len(sys.argv) > 3 else None
    print(json.dumps(call(sys.argv[1], sys.argv[2], payload), indent=1, ensure_ascii=False))
