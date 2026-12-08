extends RefCounted
# EBU R128 measurements of the staged offline streams, in TRACKS order.
# Player-side gain keeps the original recording and exact show cue timings.
const TARGET_LUFS := -21.5
const SAFE_PEAK_DBTP := -3.0
const STAGED_LUFS := [
	-14.6, -9.7, -8.9, -12.2, -12.7, -12.7, -11.7, -11.6,
	-7.4, -15.6, -9.7, -11.9, -8.6, -13.1, -7.5, -15.3,
	-16.2, -12.1, -7.5, -6.9, -9.1, -8.7,
]
const STAGED_PEAK_DBTP := [
	0.4, 2.2, 3.6, 0.8, -0.0, 1.2, 1.2, 1.6,
	2.6, -1.0, 1.5, 2.1, 4.3, -1.0, 3.0, 0.2,
	-0.2, 0.8, 2.9, 3.6, 2.2, 3.6,
]

static func playback_trim_db(index: int) -> float:
	if index<0 or index>=STAGED_LUFS.size():
		return 0.0
	return minf(TARGET_LUFS-float(STAGED_LUFS[index]),SAFE_PEAK_DBTP-float(STAGED_PEAK_DBTP[index]))
