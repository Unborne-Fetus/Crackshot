extends SceneTree
## Renders the actual in-engine atlas texture, before UI overlays.
const Atlas := preload("res://scripts/basin_atlas.gd")
const World := preload("res://scripts/open_world.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# No overlay/marker ink: this probes only the background survey.
	var shallow := Atlas._survey_ink(World.WATER_LEVEL-.15, 0, true, 0.0, 0.0, 0.0, 0.0)
	var deep := Atlas._survey_ink(World.WATER_LEVEL-12.0, 0, true, 0.0, 0.0, 0.0, 0.0)
	var near_edge := Atlas._survey_ink(0.0, 2, false, 0.0, 0.0, 0.0, 0.0, 3, 2)
	var inside := Atlas._survey_ink(0.0, 2, false, 0.0, 0.0, 0.0, 0.0, 2, 2)
	if shallow.get_luminance()-deep.get_luminance() < .22 or near_edge == inside:
		printerr("ATLAS SURVEY FAIL: shore shelf or region feathering lost")
		quit(1)
		return
	var world := World.new()
	root.add_child(world)
	var atlas := Atlas.new()
	atlas.terrain = world
	root.add_child(atlas)
	atlas.set_process(false)
	# An expired slice should finish only one small block and leave the
	# row unpainted until its southern neighbor is complete. No sleep or
	# machine-dependent timing threshold is needed to exercise this path.
	for block in 2:
		atlas._sample_survey(0)
		if atlas._row!=0 or atlas._column!=(block+1)*Atlas.MAP_SAMPLE_BLOCK or atlas._shaded_row!=0:
			printerr("ATLAS SURVEY FAIL: an expired slice did not retain its partial row")
			quit(1)
			return
	var bounds: Rect2 = atlas._map_bounds()
	for x in atlas._column:
		var p := bounds.position+Vector2(float(x)/(Atlas.MAP_SIZE-1),1.0)*bounds.size
		if not is_equal_approx(atlas._elevation[x],world.height_at(p)) or atlas._biomes[x]!=world.biome_at(p):
			printerr("ATLAS SURVEY FAIL: partial row skipped or shifted a terrain sample")
			quit(1)
			return
	var idle_ticks := 0
	var maximum := 0
	var started := Time.get_ticks_usec()
	while atlas._shaded_row < Atlas.MAP_SIZE and idle_ticks < Atlas.MAP_SIZE:
		var tick := Time.get_ticks_usec()
		atlas._process(0.0)
		maximum = maxi(maximum, Time.get_ticks_usec()-tick)
		idle_ticks += 1
	var elapsed := Time.get_ticks_usec()-started
	if atlas._shaded_row != Atlas.MAP_SIZE:
		printerr("ATLAS SURVEY FAIL: raster did not finish")
		quit(1)
		return
	var image: Image = atlas._survey
	var out := OS.get_environment("CRACKSHOT_SURVEY_IMAGE")
	if not out.is_empty() and image.save_png(out) != OK:
		printerr("ATLAS SURVEY FAIL: could not save raster")
		quit(1)
		return
	var dry := 0
	var wet := 0
	var high := 0
	for y in Atlas.MAP_SIZE:
		for x in Atlas.MAP_SIZE:
			var index := y*Atlas.MAP_SIZE+x
			var pixel := image.get_pixel(x,y)
			if atlas._water[index]:
				wet += 1
				if pixel.b <= pixel.r:
					printerr("ATLAS SURVEY FAIL: water lost its distinct blue value")
					quit(1)
					return
			else:
				dry += 1
				high += int(atlas._elevation[index] >= 118.0)
	if dry == 0 or wet == 0 or high == 0:
		printerr("ATLAS SURVEY FAIL: no variation in the sampled Basin")
		quit(1)
		return
	print("ATLAS SURVEY PASS: %d land / %d water / %d highland; %d updates, %d us total, %d us max" % [dry,wet,high,idle_ticks,elapsed,maximum])
	world.free()
	atlas.free()
	quit()
