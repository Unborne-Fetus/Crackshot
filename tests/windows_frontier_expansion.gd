extends SceneTree
const World = preload("res://scripts/open_world.gd")
const Atlas = preload("res://scripts/basin_atlas.gd")
const Settlements = preload("res://scripts/friendly_frontier.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(result: bool, label: String) -> void:
	if not result:
		failures += 1
		printerr("WINDOWS FRONTIER FAIL: ",label)

func _run() -> void:
	var native := World.new()
	expect(native.windows_expansion_enabled()==(OS.has_feature("windows") and not OS.has_feature("web")),
		"default map extent follows the executable platform")
	native.free()
	var core := World.new()
	core.expansion_mode = 0
	var wide := World.new()
	wide.expansion_mode = 1
	root.add_child(core)
	root.add_child(wide)
	expect(core.map_area_sq_miles()==40 and wide.map_area_sq_miles()==160 and
		is_equal_approx(wide.map_bounds().get_area()/core.map_bounds().get_area(),4.0),
		"Windows doubles each dimension, core still 40 square miles")
	for x: int in range(-40,120):
		var a := Vector2i(x,x)
		var size := wide._cell_extent(a)
		var start := wide._origin(a)
		expect(size.x>0 and size.y>0 and wide._valid_cell(a),"expanded edge cells have positive extent")
		expect(wide._cell(start+size*.5)==a,"cell center round trips at %d"%x)
		if x<119:
			expect((start+size).distance_to(wide._origin(a+Vector2i.ONE))<.004,"no tile gap at %d"%x)
		if x>=0 and x<80:
			expect(size==core._cell_extent(a) and start==core._origin(a),"original tile coordinates at %d"%x)
	for row: Array in World.POIS:
		var p: Vector2 = row[1]
		expect(wide._world(p).is_equal_approx(core._world(p)) and wide._cell(p)==core._cell(p),
			"legacy coordinates stay published: %s"%row[0])
		expect(absf(wide.height_at(p)-core.height_at(p))<.04,"legacy landmark height: %s"%row[0])
	var display := Atlas.new()
	display.terrain = wide
	var screen := Rect2(25,25,800,800)
	for row: Dictionary in Settlements.sites():
		var p: Vector2 = row.position
		var cell := wide._cell(p)
		expect(not core.contains_position(wide._world(p)) and wide.contains_position(wide._world(p)),
			"settlement %s is in the Windows-only extension"%row.id)
		expect(display._map_point(display._screen(p,screen),screen).distance_to(p)<.005,
			"atlas projects the settlement into its real location")
		wide._ensure_chunk(cell)
		var holder: Node3D = wide.chunks[cell]
		expect(holder.has_node(NodePath(String(row.id))),"a streamed chunk contains %s"%row.id)
	display.free()
	core.free()
	var contacts: Array[Vector3] = []
	for pair: Array in [
			[Vector2(World.HALF,4500),Vector2.RIGHT],
			[Vector2(-World.HALF,4500),Vector2.LEFT],
			[Vector2(1500,0),Vector2.UP],
			[Vector2(1500,World.SIDE_METERS),Vector2.DOWN]]:
		var p: Vector2 = pair[0]
		var direction: Vector2 = pair[1]
		var inner := p-direction*.25
		var outer := p+direction*.25
		expect(absf(wide._rendered_height(inner)-wide._rendered_height(outer))<.60,
			"former world boundary has no crossing lip at %s"%p)
		for sample: Vector2 in [inner,outer]:
			var k := wide._cell(sample)
			wide._ensure_chunk(k)
			wide._set_collision(k,true)
			contacts.append(wide._world(sample,wide._rendered_height(sample)))
	await physics_frame
	await physics_frame
	for mark: Vector3 in contacts:
		var result := wide.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(mark+Vector3.UP*2,mark-Vector3.UP*2,1))
		expect(not result.is_empty() and absf(float(result.get("position",Vector3.INF).y)-mark.y)<.08,
			"terrain collision on both sides of the former border at %s"%mark)
	expect(wide.colliders.size()<=8,"only explicitly streamed nearby tiles own terrain collision")
	wide.free()
	if failures==0:
		print("CRACKSHOT WINDOWS FRONTIER PASS: 160 square miles, legacy coordinates, ride-through borders and streamed settlements")
	quit(0 if failures==0 else 1)
