extends SceneTree

const World := preload("res://scripts/open_world.gd")
const Flora := preload("res://scripts/basin_flora.gd")
const Mosaic := preload("res://scripts/meridian_plant_mosaic.gd")
const Mark := Vector3(333.38,85.52,-5185.85)
const Gaze := Vector2(.985,.175)

class AuditedWorld extends World:
	var placed: Dictionary = {}
	var peak_usec := 0
	var total_usec := 0
	var add_fill := true
	func _field_cover(holder: Node3D,key: Vector2i, origin: Vector2, extent: Vector2) -> void:
		if not add_fill:
			return
		var begin := Time.get_ticks_usec()
		super(holder,key,origin,extent)
		var used := Time.get_ticks_usec()-begin
		peak_usec = maxi(peak_usec,used)
		total_usec += used
	func _batch(holder: Node3D,label: String,mesh: Mesh,instances: Array,colors: Array=[]) -> void:
		super(holder,label,mesh,instances,colors)
		if label.begins_with(FIELD_COVER_PREFIX) or label in Flora.GROUND_NAMES.map(func(n): return n.replace(" ","")) or StringName(label) in Mosaic.LABELS:
			var entries: Dictionary = placed.get_or_add(holder.get_instance_id(),{})
			entries[label] = instances.duplicate()

var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool,note: String) -> void:
	if not ok:
		failures += 1
		printerr("BASIN GROUND FILL FAIL: ",note)

func _run() -> void:
	var world := AuditedWorld.new()
	root.add_child(world)
	var mark_on_map := world._map(Mark)
	var center := world._cell(mark_on_map)
	check(absf(world._rendered_height(mark_on_map)-Mark.y)<.025,"real marked ground elevation is preserved")
	var referenced_keys: Array[Vector2i] = []
	for z in range(-1,2):
		for x in range(0,3):
			referenced_keys.append(center+Vector2i(x,z))
	var keys := referenced_keys.duplicate()
	for y: float in [300.0,1430.0,2930.0,4850.0,7260.0,9100.0]:
		for x: float in [-3350.0,3020.0]:
			keys.append(world._cell(Vector2(x,y)))
	var provinces := {}
	var views := [0,0]
	var counts: Array[int] = []
	var total := 0
	var max_draws := 0
	var triangle_peak := 0
	var seeded: Dictionary = {}
	for key: Vector2i in keys:
		world._ensure_chunk(key)
		var holder: Node3D = world.chunks[key]
		var origin := world._origin(key)
		var draws := 0
		var extra := 0
		var triangles := 0
		var entries: Dictionary = world.placed[holder.get_instance_id()]
		seeded[key] = entries.duplicate()
		for label: String in entries:
			var new_cover := label.begins_with(World.FIELD_COVER_PREFIX)
			var node := holder.get_node(label) as MultiMeshInstance3D
			if new_cover:
				draws += 1
				var source := node.multimesh.mesh
				check(source.get_faces().size()==36 and node.get_child_count()==0 and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"fill uses a bounded 12-triangle wind mesh with no colliders or shadows")
				triangles += entries[label].size()*12
			for placement: Transform3D in entries[label]:
				var local := placement.origin
				var map := origin+Vector2(local.x,-local.z)
				if new_cover:
					extra += 1
					var province := world.biome_at(map)
					provinces[province] = int(provinces.get(province,0))+1
					check(label==World.FIELD_COVER_PREFIX+str(province),"each fill clump uses its actual biome flora")
					check(world._cell(map)==key and world._growth_clearance(map,11.99)
							and not world.road_supports_travel(world._world(map,local.y)),"supplement never touches paved or reserved corridors")
					check(local.y>world.WATER_LEVEL+.70 and absf(world._rendered_height(map)-local.y-.055)<.003,"roots remain on dry terrain")
				if key in referenced_keys:
					var ray := map-mark_on_map
					if ray.length_squared()<=105.0*105.0 and ray.dot(Gaze)>4.0 and ray.normalized().dot(Gaze)>.67:
						views[int(new_cover)] += 1
		check(extra<=World.FIELD_COVER_CAP and triangles<=World.FIELD_COVER_CAP*12 and draws<=2,"per-tile instance, triangle, and draw budgets")
		max_draws = maxi(max_draws,draws)
		triangle_peak = maxi(triangle_peak,triangles)
		counts.append(extra)
		total += extra
	check(provinces.size()==6 and provinces.values().min()>80,"additional plants are integrated in all six outdoor biome samples")
	check(views[1]>=35 and views[1]>=views[0],"marked east-facing field cone at least doubles the old undergrowth")
	var watched := center
	var holder: Node3D = world.chunks[watched]
	var old_collision := hash(holder.get_meta(&"growth_collision"))
	for quality: int in [2,1,0]:
		world.set_graphics_ground_foliage(quality)
		for plant: Node in holder.get_children():
			if not str(plant.name).begins_with(World.FIELD_COVER_PREFIX):
				continue
			var multimesh: MultiMesh = plant.multimesh
			var expected: int = -1 if quality==0 else ceili(multimesh.instance_count*World.UNDERGROWTH_RATIOS[quality])
			check(multimesh.visible_instance_count==expected and plant.visibility_range_end==World.UNDERGROWTH_RANGES[quality],
				"existing low, medium, and high ground cover presets control the new batches")
	world._forget_chunk(watched)
	world.add_fill = false
	world._ensure_chunk(watched)
	check(hash(world.chunks[watched].get_meta(&"growth_collision"))==old_collision,"old canopy and geological obstacle collisions are byte-identical without fill")
	world._forget_chunk(watched)
	world.add_fill = true
	world._ensure_chunk(watched)
	var returned: Dictionary = world.placed[world.chunks[watched].get_instance_id()]
	for label: String in seeded[watched]:
		if label.begins_with(World.FIELD_COVER_PREFIX):
			check(returned.get(label)==seeded[watched][label],"new cover positions repeat exactly after unloading and reloading")

	print("GROUND FILL: %d tiles, %d new clumps %s; marked cone %d existing + %d additional; max %d triangles and %d draws/tile; %.1f ms total fill, peak %.1f ms/tile"%
		[counts.size(),total,provinces,views[0],views[1],triangle_peak,max_draws,world.total_usec*.001,world.peak_usec*.001])
	if failures==0:
		print("CRACKSHOT BASIN GROUND FILL PASS")
	quit(int(failures>0))
