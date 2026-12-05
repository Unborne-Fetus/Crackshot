"""Version ordering for immutable Windows releases and forward-only deltas."""
import argparse
import json
import re
import sys

TAG = re.compile(r"v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)")
DIGEST = re.compile(r"sha256:[a-f0-9]{64}")


def version(tag):
    match = TAG.fullmatch(tag)
    if not match:
        raise ValueError(f"Invalid release tag: {tag!r}")
    return tuple(map(int, match.groups()))


def latest_flag(candidate, latest):
    return "--latest" if version(candidate) > version(latest) else "--latest=false"


def delta_bases(candidate, releases):
    target = version(candidate)
    eligible = {}
    for release in releases:
        tag = release.get("tag_name", "")
        if release.get("draft") or release.get("prerelease") or not TAG.fullmatch(tag):
            continue
        if version(tag) >= target:
            continue
        for asset in release.get("assets", []):
            digest = asset.get("digest") or ""
            if (asset.get("name") == "Crackshot-Windows-x64.exe"
                    and asset.get("state") == "uploaded" and DIGEST.fullmatch(digest)):
                eligible.setdefault(tag, digest)
    return sorted(eligible.items(), key=lambda entry: version(entry[0]), reverse=True)[:3]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    flag = sub.add_parser("latest-flag")
    flag.add_argument("candidate")
    flag.add_argument("latest")
    bases = sub.add_parser("delta-bases")
    bases.add_argument("candidate")
    args = parser.parse_args()
    if args.command == "latest-flag":
        print(latest_flag(args.candidate, args.latest))
    else:
        for tag, digest in delta_bases(args.candidate, json.load(sys.stdin)):
            print(f"{tag}\t{digest}")


if __name__ == "__main__":
    main()
