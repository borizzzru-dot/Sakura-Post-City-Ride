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
    rel = gh_json(f"repos/{REPO}/releases/{RELEASE_ID}")
    require(rel["id"] == RELEASE_ID and rel["tag_name"] == TAG, "Wrong release metadata")
    require(rel["draft"] is EXPECTED_DRAFT and not rel["prerelease"], "Unexpected release visibility/state")
    if EXPECTED_DRAFT:
        target = rel["target_commitish"]
        if target == "main":
            main_ref = gh_json(f"repos/{REPO}/git/ref/heads/main")
            require(main_ref["object"]["sha"] == SOURCE, "Draft target main changed")
        else:
            require(target == SOURCE, "Draft release target does not identify tested commit")
    else:
        ref = gh_json(f"repos/{REPO}/git/ref/tags/{TAG}")
        require(ref["object"]["type"] == "commit" and ref["object"]["sha"] == SOURCE,
                "Stable release tag does not identify tested commit")
    asset = next((a for a in rel["assets"] if a["id"] == ASSET_ID), None)
    require(asset is not None and asset["name"] == EXPECTED_NAME and asset["size"] == SIZE,
            "Release asset ID/name/size mismatch")
    require(asset.get("digest") in {None, "sha256:"+DIGEST}, "Release metadata digest mismatch")
    path = directory / NAME
    # Draft assets need authenticated same-repo API access; scope read-only,
    # never elevate privileges, never print token, JSON, or redirect location.
    if EXPECTED_DRAFT:
        with path.open("wb") as f:
            r = subprocess.run(["gh", "api", f"repos/{REPO}/releases/assets/{ASSET_ID}",
                                "--header", "Accept: application/octet-stream"],
                                stdout=f, stderr=subprocess.PIPE)
        if r.returncode:
            path.unlink(missing_ok=True)
            raise SystemExit("Read-only token cannot download draft asset; no bypass attempted")
    else:
        url = f"https://github.com/{REPO}/releases/download/{TAG}/{EXPECTED_NAME}"
        require(asset["browser_download_url"] == url, "Unexpected public release URL")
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
