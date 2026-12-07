#!/usr/bin/env python3
"""Measure original score recordings without modifying any audio assets."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess

from stage_original_score import expected_titles


def measure(path):
    run = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", str(path),
                          "-af", "loudnorm=I=-18:TP=-2:LRA=11:print_format=json",
                          "-f", "null", "-"], capture_output=True, text=True, check=True)
    blocks = re.findall(r"\{[^{}]*\}", run.stderr, re.S)
    result = json.loads(blocks[-1])
    values = {name: float(result[key]) for name, key in
              [("lufs", "input_i"), ("true_peak_dbtp", "input_tp"), ("range_lu", "input_lra"), ("threshold_lufs", "input_thresh")]}
    if not all(math.isfinite(value) for value in values.values()):
        return {"track": path.name, "flags": ["silent_or_invalid_measurement"]}
    flags = []
    if values["true_peak_dbtp"] > -1.0:
        flags.append("high_true_peak")
    if values["lufs"] > -14.0:
        flags.append("loud_master")
    if values["lufs"] < -24.0:
        flags.append("quiet_master")
    return {"track": path.name, "sha256": hashlib.sha256(path.read_bytes()).hexdigest(), **values, "flags": flags}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, nargs="?", default=Path("audio/frontier_score"))
    parser.add_argument("--output", type=Path)
    parser.add_argument("--check-recomposed", action="store_true", help="Check only the 33 generated cues against the mastering envelope")
    args = parser.parse_args()
    paths = sorted(args.directory.glob("*.ogg"))
    if not paths:
        parser.error(f"No original score recordings in {args.directory}")
    # Two workers bound CI load while keeping the full-bank audit short.
    with ThreadPoolExecutor(max_workers=2) as workers:
        rows = list(workers.map(measure, paths))
    valid = [row["lufs"] for row in rows if "lufs" in row]
    result = {"tracks": rows, "integrated_loudness_spread_lu": round(max(valid)-min(valid), 2) if valid else None}
    peaks = [row["true_peak_dbtp"] for row in rows if "true_peak_dbtp" in row]
    result.update(track_count=len(rows), maximum_true_peak_dbtp=max(peaks) if peaks else None,
                  nonnegative_true_peaks=[row["track"] for row in rows if row.get("true_peak_dbtp", -100) >= 0])
    report = json.dumps(result, indent=2, allow_nan=False)
    print(report)
    if args.output:
        args.output.write_text(report+"\n", encoding="utf-8")
    if args.check_recomposed:
        generated = [row for row in rows if row["track"] != "house_of_the_rising_sun.ogg"]
        failures = [row["track"] for row in generated if not (-25.5 <= row.get("lufs", -100) <= -22.5 and row.get("true_peak_dbtp", 0) <= -5.5)]
        if {Path(row["track"]).stem for row in generated} != expected_titles() or failures:
            parser.exit(1, f"Recomposed mastering envelope failed: {len(generated)} tracks; {failures}\n")
        print("RECOMPOSED MASTERING PASS: 33 cues within 1.5 LU of -24 LUFS, true peaks at or below -5.5 dBTP")


if __name__ == "__main__":
    main()
