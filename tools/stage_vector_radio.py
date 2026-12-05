#!/usr/bin/env python3
"""Stage the 22 full approved recordings into the offline Crackshot audio bank.

The pinned MP3 originals remain in Vector Velocity. Releases pack local stereo
Vorbis copies; neither playing nor changing tracks needs the source repository.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import urllib.error
import urllib.parse
import urllib.request

from audit_vector_radio import SOURCE_REV, make_catalog

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "scripts/field_radio_catalog.gd"
DEST = ROOT / "assets/bundled_vector_radio"
ORIGIN = f"https://raw.githubusercontent.com/Unborne-Fetus/Cracked/{SOURCE_REV}/audio/levels/"
MAX_PACK_BYTES = 65 * 1024 * 1024
ENTRIES = re.compile(r'^\s*\["([^"]+)", "([^"]+)", "([^"]+)", (\d+), "([a-f0-9]{64})"\],$', re.M)


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise urllib.error.HTTPError(req.full_url, code, "Unexpected source redirect", headers, fp)


def props(file):
    result = subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries",
        "stream=channels,codec_name:format=duration", "-of", "json", str(file)
    ], text=True)
    data = json.loads(result)
    return (float(data["format"]["duration"]), int(data["streams"][0]["channels"]), data["streams"][0]["codec_name"])


def materialize(track, source, temp, index):
    title, _, name, length, sha = track
    expected = int(length)
    if Path(name).name != name or not 0 < expected < 13 * 1024 * 1024:
        raise ValueError(f"Invalid catalogue row: {title}")
    src = Path(temp) / f"{index:02d}.mp3"
    if source is not None:
        blob = (source / "audio/levels" / name).read_bytes()
    else:
        fetch = urllib.request.build_opener(NoRedirect())
        for attempt in range(3):
            try:
                with fetch.open(ORIGIN + urllib.parse.quote(name, safe=""), timeout=45) as stream:
                    blob = stream.read(expected + 1)
                break
            except (urllib.error.URLError, TimeoutError):
                if attempt == 2:
                    raise
    if len(blob) != expected or hashlib.sha256(blob).hexdigest() != sha:
        raise ValueError(f"Original recording size/hash mismatch: {title}")
    src.write_bytes(blob)
    dest = Path(temp) / f"{index:02d}.ogg"
    subprocess.run([
        "ffmpeg", "-nostdin", "-v", "error", "-i", str(src), "-map", "0:a:0",
        "-vn", "-sn", "-dn", "-map_metadata", "-1", "-map_chapters", "-1",
        "-c:a", "libvorbis", "-q:a", "2.4", "-ar", "44100",
        "-fflags", "+bitexact", "-flags:a", "+bitexact", "-y", str(dest)
    ], check=True)
    duration, channels, _ = props(src)
    out_dur, out_ch, codec = props(dest)
    if codec != "vorbis" or duration < 60 or abs(duration - out_dur) > 0.9 or out_ch != channels:
        raise ValueError(f"Staged track is not the same full session: {title}, {duration} → {out_dur}s")
    print(f"{index:02d} {title}: {out_dur:.1f}s, {out_ch} ch, {dest.stat().st_size} bytes", flush=True)
    return dest


def verify_staged():
    manifest = json.loads((DEST / "manifest.json").read_text(encoding="utf-8"))
    records = manifest.get("files", {})
    names = {f"{i:02d}.ogg" for i in range(22)}
    if manifest.get("source_revision") != SOURCE_REV or set(records) != names:
        raise ValueError("Cached radio bank has the wrong source revision or roster.")
    total = 0
    if {f.name for f in DEST.glob("*.ogg")} != names:
        raise ValueError("Staged radio bank contains missing or unexpected tracks.")
    for name in names:
        data = (DEST / name).read_bytes()
        if len(data) != records[name]["bytes"] or hashlib.sha256(data).hexdigest() != records[name]["sha256"]:
            raise ValueError(f"Staged radio hash mismatch: {name}")
        total += len(data)
    if not 0 < total <= MAX_PACK_BYTES:
        raise ValueError(f"Staged soundtrack payload exceeds its budget: {total}")
    print(f"CRACKSHOT OFFLINE RADIO ASSETS PASS: {len(names)} full recordings, {total} bytes")


def run(source):
    if not shutil.which("ffmpeg") or not shutil.which("ffprobe"):
        raise SystemExit("Install ffmpeg (with libvorbis) before staging the offline soundtrack.")
    catalogue = CATALOG.read_text(encoding="utf-8")
    rows = ENTRIES.findall(catalogue)
    if len(rows) != 22 or len({r[-1] for r in rows}) != 22 or SOURCE_REV not in catalogue:
        raise SystemExit("The approved soundtrack catalogue is incomplete.")
    if source is not None and make_catalog(source) != catalogue:
        raise SystemExit("Local Vector Velocity recordings do not match the pinned catalogue.")
    with tempfile.TemporaryDirectory(prefix="crackshot-radio-build-") as td:
        with ThreadPoolExecutor(max_workers=4) as pool:
            audio = list(pool.map(lambda item: materialize(item[1], source, td, item[0]), enumerate(rows)))
        total = sum(f.stat().st_size for f in audio)
        if total <= 0 or total > MAX_PACK_BYTES:
            raise ValueError(f"Offline soundtrack payload exceeds the packaging budget: {total}")
        DEST.mkdir(parents=True, exist_ok=True)
        manifest = {"source_revision": SOURCE_REV, "files": {}}
        for f in audio:
            data = f.read_bytes()
            shutil.copyfile(f, DEST / f.name)
            manifest["files"][f.name] = {"bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()}
        (DEST / "manifest.json").write_text(json.dumps(manifest, sort_keys=True) + "\n", encoding="utf-8")
    verify_staged()


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--source", type=Path, help="Use a local checkout of the pinned revision without network access")
    ap.add_argument("--verify-staged", action="store_true", help="Verify cached packaged track data without a fetch or encoding")
    args = ap.parse_args()
    if args.verify_staged:
        verify_staged()
    else:
        run(args.source)
