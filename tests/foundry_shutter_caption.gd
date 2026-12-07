extends SceneTree

const Arena := preload("res://scripts/arena.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var level := Arena.new()
	root.add_child(level)
	var room := Node3D.new()
	level.add_child(room)
	level._room_parent = room
	level._materials()
	level._gate_facade(-51.54)
	var lintel := room.get_node("Shutter frame lintel") as StaticBody3D
	var sign: Label3D
	for child in room.get_children():
		if child is Label3D and child.text == "SENTRY FOUNDRY":
			sign = child
	# Godot's dummy renderer drops MultiMesh instance transforms after submission.
	# Read the same transforms the builder submits, then use the real batch mesh's AABB.
	var dark_transforms: Array = level._box_batches["dark"].duplicate()
	var mint_transforms: Array = level._box_batches["mint"].duplicate()
	level._flush_batches()
	var dark := level.get_node("Shell_dark") as MultiMeshInstance3D
	var mint := level.get_node("Shell_mint") as MultiMeshInstance3D
	var panel := AABB()
	var stripe := AABB()
	for placement: Transform3D in dark_transforms:
		if placement.origin.is_equal_approx(lintel.position):
			panel = placement * dark.multimesh.mesh.get_aabb()
	for placement: Transform3D in mint_transforms:
		if is_zero_approx(placement.origin.x) and absf(placement.origin.y-panel.get_center().y)<.30:
			stripe = placement * mint.multimesh.mesh.get_aabb()
	var extent := SignFit.dimensions(sign)
	var glyph_min := Vector2(sign.position.x,sign.position.y)-extent*.5
	var glyph_max := glyph_min+extent
	print("FOUNDRY LINTEL CAPTION: glyph=%s..%s backing=%s stripe_top=%.3f" % [glyph_min,glyph_max,panel,stripe.end.y])
	var fit := panel.has_volume() and stripe.has_volume() and glyph_min.x>=panel.position.x+.02 and glyph_max.x<=panel.end.x-.02 and \
		glyph_min.y>=stripe.end.y+.018 and glyph_max.y<=panel.end.y-.018 and sign.position.z>panel.end.z and \
		sign.font_size==34 and sign.pixel_size>=.006 and not sign.no_depth_test
	if not fit:
		printerr("FOUNDRY LINTEL CAPTION FAIL: caption must stay on the plate above the trim with its original font and depth test")
	quit(0 if fit else 1)
