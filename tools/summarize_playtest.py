#!/usr/bin/env python3
"""Summarize an explicitly shared, local Crackshot Playtest Report."""
import argparse
import base64
from collections import Counter
import json
import math
from pathlib import Path

MAX_REPORT = 1024 * 1024
MAX_IMAGE = 350_000


def finite(value, default=0.0):
    if isinstance(value, (int, float)) and math.isfinite(value):
        return float(value)
    return default


def xyz(obj, key):
    value = obj.get(key)
    if not isinstance(value, list) or len(value) != 3:
        return None
    return tuple(finite(n) for n in value)


def summary(report):
    rows = report.get("timeline")
    if not isinstance(rows, list) or not 1 <= len(rows) <= 176 or not all(isinstance(row, dict) for row in rows):
        raise ValueError("Invalid or empty playtest timeline")
    bike = [row for row in rows if row.get("bike") is True]
    blocked = Counter()
    for row in rows:
        for hit in row.get("contacts", [])[:4]:
            if not isinstance(hit, dict):
                continue
            normal = xyz(hit, "normal")
            if normal and abs(normal[1]) < .40:
                blocked[str(hit.get("body", "unknown"))[:80]] += 1
    worst = sorted(rows, key=lambda row: finite(row.get("largest_frame_ms")), reverse=True)[:5]
    return {
        "build": str(report.get("version", "?"))[:32],
        "platform": str(report.get("platform", "?"))[:32],
        "note": str(report.get("note", ""))[:300],
        "samples": len(rows),
        "zones": list(dict.fromkeys(str(row.get("zone", "?"))[:80] for row in rows)),
        "start_m": xyz(rows[0], "position_m"),
        "end_m": xyz(rows[-1], "position_m"),
        "bike_samples": len(bike),
        "peak_bike_mph": max((finite(row.get("speed_mph")) for row in bike), default=0.0),
        "bike_samples_stalled_at_full_throttle": sum(
            finite(row.get("speed_mph")) < 4 and finite(row.get("input_forward")) >= .95
            and row.get("grounded") is True for row in bike),
        "blocking_contacts": dict(blocked.most_common(8)),
        "longest_frames": [
            {"ms": finite(row.get("largest_frame_ms")), "seconds_before_end": finite(row.get("seconds_before_end")),
             "mph": finite(row.get("speed_mph")), "position_m": xyz(row, "position_m")}
            for row in worst],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("--frame", type=Path, help="Optional new JPEG path (won't overwrite)")
    args = parser.parse_args()
    try:
        with args.report.open("rb") as source:
            data = source.read(MAX_REPORT + 1)
        if len(data) > MAX_REPORT:
            raise ValueError("Report exceeds 1 MiB")
        report = json.loads(data)
        if not isinstance(report, dict) or report.get("format") != "crackshot-playtest-v1":
            raise ValueError("Unrecognized playtest report")
        result = summary(report)
        if args.frame:
            frame = report.get("frame")
            if not isinstance(frame, dict) or frame.get("mime") != "image/jpeg" or frame.get("encoding") != "base64":
                raise ValueError("No JPEG is attached in this report")
            raw = base64.b64decode(frame.get("data", ""), validate=True)
            if not 4 <= len(raw) <= MAX_IMAGE or not raw.startswith(b"\xff\xd8") or not raw.endswith(b"\xff\xd9"):
                raise ValueError("Invalid JPEG content")
            with args.frame.open("xb") as destination:
                destination.write(raw)
        print(json.dumps(result, indent=2, ensure_ascii=True))
    except (OSError, ValueError, TypeError, OverflowError) as error:
        parser.exit(2, f"{error}\n")


if __name__ == "__main__":
    main()
