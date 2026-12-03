extends RefCounted
## Adjust only the 3D render resolution, so the atlas and HUD remain sharp.
## Several low/high samples are required before each change; pause menus and
## hidden tabs do not train the governor.
const TARGETS := [0.92, 0.82, 0.73, 0.66]
const DOWN_THRESHOLD := 44.0
const UP_THRESHOLD := 57.0
const SATURATION := 3
var step := 0
var low := 0
var high := 0

func submit(fps: float) -> float:
	if fps <= 0.0:
		return scale()
	low = low + 1 if fps < DOWN_THRESHOLD else 0
	high = high + 1 if fps >= UP_THRESHOLD else 0
	if low >= SATURATION:
		step = mini(step + 1, TARGETS.size() - 1)
		low = 0
		high = 0
	elif high >= SATURATION + 2:
		step = maxi(step - 1, 0)
		low = 0
		high = 0
	return scale()

func scale() -> float:
	return TARGETS[step]

func suspend() -> void:
	low = 0
	high = 0
