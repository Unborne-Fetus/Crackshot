#!/usr/bin/env python3
"""Measure the staged original recordings, without changing their mixes."""
import argparse
import concurrent.futures
import json
import math
from pathlib import Path
import re
import subprocess

from stage_original_score import expected_titles


def measure(path):
    # FFmpeg's first-pass loudnorm reports decoded integrated loudness,
    # true peak and loudness range. No normalized file is produced.
    result = subprocess.run(
        ["ffmpeg", "-nostdin", "-hide_banner", "-i", str(path),
         "-af", "loudnorm=I=-18:TP=-1:LRA=11:print_format=json",
         "-f", "null", "-"], capture_output=True, text=True,
        check=True, timeout=90)
    blocks = re.findall(r"\{[^{}]*\}", result.stderr)
    metrics = next(json.loads(block) for block in reversed(blocks)
                   if '"input_i"' in block)
    values = {key: float(metrics[source]) for key, source in (
        ("lufs", "input_i"), ("true_peak_dbtp", "input_tp"),
        ("range_lu", "input_lra"), ("threshold_lufs", "input_thresh"))}
    if not all(math.isfinite(value) for value in values.values()):
        raise ValueError(f"Nonfinite audio metrics: {path.name}")
    return {"title": path.stem, **values}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bank", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    files = [args.bank / (title + ".ogg") for title in sorted(expected_titles())]
    if not all(path.is_file() for path in files):
        raise ValueError("Missing original-score recording")
    # Bound concurrency so the analysis does not contend with render jobs.
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as executor:
        rows = list(executor.map(measure, files))
    rows.sort(key=lambda row: row["lufs"], reverse=True)
    loudest, quietest = rows[0], rows[-1]
    summary = {
        "track_count": len(rows),
        "loudness_span_lu": round(loudest["lufs"] - quietest["lufs"], 2),
        "loudest": loudest["title"], "quietest": quietest["title"],
        "maximum_true_peak_dbtp": max(row["true_peak_dbtp"] for row in rows),
        "nonnegative_true_peaks": [row["title"] for row in rows
                                    if row["true_peak_dbtp"] >= 0],
        "tracks": rows,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print("ORIGINAL SCORE AUDIO WITNESS:", json.dumps(summary, sort_keys=True))
    # These are diagnostic measurements, not subjective music-quality gates.


if __name__ == "__main__":
    main()
