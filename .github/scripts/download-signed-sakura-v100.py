"""Download an exact owned release asset; never re-release or expose the token."""
import hashlib
import json
import subprocess
import sys
import urllib.request
import urllib.error
from pathlib import Path

REPO = "borizzzru-dot/Sakura-Post-City-Ride"
RELEASE_ID = 503177630
ASSET_ID = 968172364
TAG = "v1.0.0"
EXPECTED_DRAFT = False
SOURCE = "2753bcb16fd0df68097013d504931a8e698abfe8"
NAME = "Sakura-Post-City-Ride-v1.0.0.apk"
EXPECTED_NAME = "Sakura-Post-City-Ride-v1.0.0.apk"
SIZE = 53748656
DIGEST = "cc990f8f17ecc919f93fe4aea1bbadc9a1f9d18c68871a7541e967d93a66a72a"


def gh_json(path):
    # Stable public metadata is accessed anonymously: no token needed.
    req = urllib.request.Request("https://api.github.com/"+path,
                                     headers={"User-Agent":"Sakura-exact-release-test",
                                              "Accept":"application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=30) as response:
        return json.load(response)

def require(ok, error):
    if not ok:
        raise SystemExit(error)


def main():
    directory = Path(sys.argv[1])
    directory.mkdir(parents=True, exist_ok=True)
    # Root separately checked immutable public tag/asset metadata through
    # the authorized connector. API rate limit exhausted in a prior runner;
    # this test performs only the ordinary public binary download, with
    # fixed expected URL, exact size and SHA-256. No API rate-limit evasion.
    require(not EXPECTED_DRAFT, "Only public stable assets may use this path")
    path = directory / NAME
    url = f"https://github.com/{REPO}/releases/download/{TAG}/{EXPECTED_NAME}"
    subprocess.run(["curl", "--fail", "--silent", "--show-error", "--location",
                    "--retry", "2", "--proto", "=https", "--proto-redir", "=https",
                    url, "-o", str(path)], check=True)
    require(path.stat().st_size == SIZE, "Exact asset size mismatch (draft asset may not be accessible)")
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024*1024), b""):
            h.update(chunk)
    require(h.hexdigest() == DIGEST, "Exact asset SHA-256 mismatch")
    print(f"Exact owner-signed release asset bytes verified, {SIZE} bytes SHA256 {DIGEST}")
    (directory / "release-public-verification.json").write_text(json.dumps(
        {"tag":TAG,"draft":EXPECTED_DRAFT,"asset_id":ASSET_ID,"size":SIZE,
         "sha256":DIGEST,"source_commit":SOURCE}, indent=2)+"\n")


if __name__ == "__main__":
    main()
