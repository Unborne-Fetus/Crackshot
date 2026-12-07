extends Node3D
## Physical Basin beacons. Map records remain available without spawning all
## of the structures; only the small group near the player gets meshes.
signal unlocked(id: StringName)
const World := preload("res://scripts/open_world.gd")
const Frontier := preload("res://scripts/frontier_waypoints.gd")
const CommandArena := preload("res://scripts/commander_arena.gd")
const Commander := preload("res://scripts/commander.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const RELAY_SIGN_AREA := Vector2(3.18,.70)
const SUMMIT_SIGN_AREA := Vector2(5.18,.75)
const VIEW_RANGE := 575.0
const EXIT_RANGE := 625.0
const USE_RANGE := 12.0
const SITE_IDS := [1,6,12,16,34,23]
const PROFILE_IDS := [0,1,2,6,4,8]
const FLOOR_HEIGHT := 3.5
const FLOOR_COUNTS := [12,16,20,24,27,30]
# Keep the original six placements and summit profiles untouched. Extra
# relays fill the long stretches between them, including the outer rim.
# Each entry is [canonical POI, floors, commander profile].
const ADDITIONAL_RELAYS := [
	[24,18,9],[25,22,10],[35,10,2],[31,26,10],
	[14,21,5],[28,18,9],[10,17,4],[9,11,0],
	[8,21,3],[2,16,1],[3,12,4],[0,20,0],
	[29,14,7],[21,13,2],[22,24,8],[26,13,1],
	[32,11,3],[20,9,7],
]
const INFILL_MIN_SPACING := 680.0
const INFILL_FOOTPRINT := 19.0
const LADDER_Z := 10.0
const ARENA_ORIGIN_Z := -23.8
const ARENA_START_Z := 28.75
const MINT := Color("#75ffe5")
const AMBER := Color("#ffa256")
const PAD_TOP := 0.16
# The old 760–990 HP pool could disappear before a guard ever took a turn.
# A compact solo summit remains a shorter fight than a regional commander.
const RELAY_BASE_ARMOR := 1330.0
const RELAY_ARMOR_PER_FLOOR := 13.0
const TRACE_TINT := Color("#203845")

var _world: Node3D
var _records: Array[Dictionary] = []
var _items: Dictionary = {}
var _unlocked: Dictionary = {}
var _live: Dictionary = {}
var _roofs: Dictionary = {}
var _cache: Dictionary = {}
var _poll := 0.2
var _focus := Vector3.INF

func setup(terrain: Node3D) -> void:
	if is_instance_valid(_world):
		return
	_world = terrain
	name = "WaypointTowers"
	for i in SITE_IDS.size():
		_register(SITE_IDS[i],FLOOR_COUNTS[i],PROFILE_IDS[i],false)
	var placement_grid: Dictionary = {}
	for i in ADDITIONAL_RELAYS.size():
		var spec: Array = ADDITIONAL_RELAYS[i]
		_register(spec[0],spec[1],spec[2],true,placement_grid)

	if _world.windows_expansion_enabled():
		for site: Dictionary in Frontier.SITES:
			_register_frontier(site,placement_grid)

func _register_frontier(site: Dictionary, placement_grid: Dictionary) -> void:
	var p: Vector2 = site.position
	var floor_count: int = site.floors
	# Surveyed spots use the same interpolation as the rendered collision.
	# Keep the base and all support legs above the finished terrain.
	var ground := -INF
	for x: float in [-5.2,0.0,5.2]:
		for y: float in [-11.7,0.0,11.7]:
			ground = maxf(ground,_world._interpolated_height(p+Vector2(x,y),World.SUBDIVISIONS,false,placement_grid))
	var record := {"id":site.id,"title":site.title,"map":p,
		"ground":ground,"site":-1,"floors":floor_count,"profile":site.profile,
		"health":RELAY_BASE_ARMOR+RELAY_ARMOR_PER_FLOOR*float(floor_count),"infill":false,"frontier":true}
	_records.append(record)
	_items[site.id] = record

func _register(index: int,floors: int,profile: int,infill: bool,placement_grid: Variant=null) -> void:
	var poi: Array = World.POIS[index]
	var center: Vector2 = poi[1]
	var candidate := _choose_position(index,center,poi[2]=="outpost",infill,placement_grid)
	if candidate.is_empty():
		return
	# IDs use the permanent POI index, never ordering or map coordinates.
	var id := StringName("basin_relay_%02d"%index)
	var landmark := String(poi[0]).capitalize()
	var title := landmark+(" Tower" if infill else " Relay")
	if infill and landmark.ends_with(" Relay"):
		title = landmark.trim_suffix(" Relay")+" Waypoint Tower"
	var record := {"id":id,"title":title,"map":candidate.map,
		"ground":candidate.ground,"site":index,"floors":floors,"profile":profile,"health":RELAY_BASE_ARMOR+RELAY_ARMOR_PER_FLOOR*float(floors),"infill":infill}
	_records.append(record)
	_items[id]=record

func records() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in _records:
		result.append({"id":row.id,"title":row.title,"map":row.map,"floors":row.floors,"unlocked":_unlocked.has(row.id),"frontier":row.get("frontier",false),"command_map":_world._map(_access_point(row))})
	return result

func get_title(id: StringName) -> String:
	return String(_items[id].title) if _items.has(id) else ""

func unlocked_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for row in _records:
		if _unlocked.has(row.id):
			ids.append(row.id)
	return ids

func set_unlocked(ids: Array) -> void:
	_unlocked.clear()
	for raw: Variant in ids:
		if (raw is String or raw is StringName) and _items.has(StringName(raw)):
			_unlocked[StringName(raw)]=true
	for id: StringName in _live:
		_refresh_light(id)

func nearest_locked(at: Vector3,within: float=USE_RANGE) -> StringName:
	var best := within*within
	var id := &""
	for row in _records:
		if _unlocked.has(row.id):
			continue
		var d := at.distance_squared_to(_access_point(row))
		if d<=best:
			best = d
			id = row.id
	return id

func _claim_commander(id: StringName) -> void:
	if not _items.has(id) or _unlocked.has(id):
		return
	_unlocked[id]=true
	# The deck is part of the tower and survives fight cleanup.
	var room := _roofs.get(id) as CommandArena
	if is_instance_valid(room):
		_world.finish_relay_rooftop.call_deferred(room.get_instance_id())
	if _live.has(id):
		_refresh_light(id)
	unlocked.emit(id)

func _challenge_point(row: Dictionary) -> Vector3:
	return _center(row)+Vector3(0,summit_height(row)+.09,ARENA_ORIGIN_Z+CommandArena.ENTRY.z)

func nearest_command_guide(at: Vector3) -> Dictionary:
	if _world.command_arena_active():
		return {}
	var best := 86.0*86.0
	var guide := {}
	for id: StringName in _live:
		if _unlocked.has(id):
			continue
		var row: Dictionary = _items[id]
		var apron := _access_point(row)
		var horizontal := Vector2(at.x-apron.x,at.z-apron.z)
		var distance := horizontal.length_squared()
		if distance>best:
			continue
		best = distance
		var summit := _challenge_point(row)
		var below := at.y<summit.y-2.0
		guide = {"target":apron if below else summit,"title":"TOWER BOSS / SUMMIT ARENA","rooftop":true,
			"climb":below,"height":maxf(0.0,summit.y-at.y)}
	return guide

func update_summit_encounter(at: Vector3, eligible: bool) -> void:
	var running := _world.active_relay_room() as CommandArena
	if is_instance_valid(running):
		if not running.contains_feet(at):
			_world.close_command_arena()
		return
	if not eligible or _world.command_arena_active():
		return
	for id: StringName in _roofs:
		if _unlocked.has(id):
			continue
		var room := _roofs[id] as CommandArena
		if not room.contains_feet(at) or room.to_local(at).z>ARENA_START_Z:
			continue
		var row: Dictionary = _items[id]
		_world.begin_relay_rooftop(room,int(row.profile),float(row.health),_claim_commander.bind(id))
		return

func landing(id: StringName) -> Vector3:
	if not _items.has(id) or not _unlocked.has(id):
		return Vector3.INF
	var row: Dictionary = _items[id]
	update_view(_access_point(row),true)
	# Stream the tower from its apron, then land on the clear summit deck.
	return _challenge_point(row)+Vector3.UP*0.12

func recover_interior_checkpoint(at: Vector3) -> Vector3:
	# Older saves may point to a removed service floor or rest balcony.
	# Keep unlocked IDs/rooftop arrivals; recover only the former interior.
	for row in _records:
		var center := _center(row)
		var local := at-center
		if local.y>PAD_TOP+.3 and local.y<summit_height(row)-.15 and absf(local.x)<5.8 and local.z>-8.7 and local.z<11.7:
			return _access_point(row)+Vector3.UP*.04
	return at

func _center(row: Dictionary) -> Vector3:
	var at: Vector2 = row.map
	return _world.to_global(Vector3(at.x,float(row.ground),World.NORTH-at.y))

func _access_point(row: Dictionary) -> Vector3:
	return _center(row)+Vector3(-3.3,PAD_TOP,10.3)

func _choose_position(index: int,center: Vector2,fort: bool,infill: bool=false,placement_grid: Variant=null) -> Dictionary:
	var best := INF
	var result := {}
	for ring in (9 if infill else 4):
		# Every other term in the score is nonnegative. No more distant
		# ring can improve the result once its base score passes the best.
		if infill and float(ring)*3.2>=best:
			break
		var radius := (World.FORT_HALF+62.0 if fort else 75.0)+36.0*ring
		var directions := (12 if fort else 16) if infill else (8 if fort else 12)
		for i in directions:
			var a := TAU*float(posmod(i+index,directions))/directions
			var dir := Vector2(cos(a),sin(a))
			var distance := radius/maxf(absf(dir.x),absf(dir.y)) if fort else radius
			var p := center+dir*distance
			if p.x < -World.HALF+26.0 or p.x>World.HALF-26.0 or p.y<26.0 or p.y>World.SIDE_METERS-26.0:
				continue
			if p.distance_squared_to(World.HUB_MAP)<245.0*245.0 or _world.fort_index_at(p)>=0 or _world._in_tunnel(p,28.0):
				continue
			if _world._trail_distance(p,_world._cell(p))<(INFILL_FOOTPRINT if infill else 12.0):
				continue
			var blocked := false
			for row in _records:
				var previous: Vector2 = row.map
				var separation := INFILL_MIN_SPACING if infill else 90.0
				if previous.distance_squared_to(p)<separation*separation:
					blocked = true
					break
			for j in World.POIS.size():
				if j==index:
					continue
				var site: Vector2 = World.POIS[j][1]
				if site.distance_squared_to(p)<83.0*83.0:
					blocked = true
					break
			if blocked:
				continue
			var min_y := INF
			var max_y := -INF
			for x: float in [-6.0,0.0,6.0]:
				for z: float in [-11.0,0.0,11.0]:
					var spot: float = _world._interpolated_height(p+Vector2(x,z),World.SUBDIVISIONS,false,placement_grid)
					min_y = minf(min_y,spot)
					max_y = maxf(max_y,spot)
			if min_y<World.WATER_LEVEL+2.0 or max_y>270.0 or max_y-min_y>3.3:
				continue
			var walk_cost := 0.0
			if infill:
				# Sample the south steps, their landing, and the route onto
				# natural ground, not merely the flat tower footprint.
				var toe: Vector2 = p+Vector2(-3.03,-16.9)
				var outer_toe: Vector2 = p+Vector2(-3.03,-20.2)
				if _world.fort_index_at(toe)>=0 or _world._in_tunnel(toe,22.0) or _world._trail_distance(toe,_world._cell(toe))<5.6:
					continue
				var approach_height: float = _world._interpolated_height(toe,World.SUBDIVISIONS,false,placement_grid)
				var outer_height: float = _world._interpolated_height(outer_toe,World.SUBDIVISIONS,false,placement_grid)
				var rise := max_y+PAD_TOP-approach_height
				if minf(approach_height,outer_height)<World.WATER_LEVEL+1.5 or rise<-.17 or rise>1.9 or absf(approach_height-outer_height)>.96:
					continue
				walk_cost = absf(rise)*2.0+absf(approach_height-outer_height)*2.8
			var score := (max_y-min_y)*3.0+float(ring)*3.2+float(i)*0.06+walk_cost
			if score < best:
				best = score
				result = {"map":p,"ground":max_y}
	return result

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_world):
		return
	var player := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if not is_instance_valid(player):
		return
	if not _roofs.is_empty():
		update_summit_encounter(player.global_position,player.active and player.is_on_floor() and not player.is_ladder_climbing and not player.motorcycle_active)
	_poll -= delta
	if _poll<=0.0:
		_poll = 0.25
		update_view(player.global_position)

func update_view(at: Vector3,force: bool=false) -> void:
	if _world.command_arena_active():
		return
	if not force and _focus!=Vector3.INF and at.distance_squared_to(_focus)<=16.0*16.0:
		return
	_focus = at
	for row in _records:
		var id: StringName = row.id
		var distance := _center(row).distance_squared_to(at)
		if distance <= VIEW_RANGE*VIEW_RANGE and not _live.has(id):
			_build_tower(row)
		elif distance > EXIT_RANGE*EXIT_RANGE and _live.has(id):
			var structure: Node3D = _live[id]
			structure.queue_free()
			_live.erase(id)
			_roofs.erase(id)

func _mesh(size: Vector3,tint: Color,energy: float=0.0) -> BoxMesh:
	var key := str(size)+str(tint)+str(energy)
	if not _cache.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = 0.72
		material.metallic = 0.21
		if energy>0.0:
			material.emission_enabled = true
			material.emission = tint
			material.emission_energy_multiplier = energy
		var box := BoxMesh.new()
		box.size = size
		box.material = material
		_cache[key]=box
	return _cache[key]

func _part(parent: Node3D,key: String,size: Vector3,at: Vector3,tint: Color,solid: bool=false,energy: float=0.0,basis: Basis=Basis.IDENTITY) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = key
	visual.mesh = _mesh(size,tint,energy)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.transform = Transform3D(basis,at)
	parent.add_child(visual)
	if solid and parent is StaticBody3D:
		var box := BoxShape3D.new()
		box.size = size
		var fixture := CollisionShape3D.new()
		fixture.shape = box
		fixture.transform = visual.transform
		parent.add_child(fixture)
	return visual

func summit_height(row: Dictionary) -> float:
	return PAD_TOP + FLOOR_HEIGHT*int(row.floors)

func _repeat_boxes(parent: Node3D, label: String, size: Vector3, tint: Color,
		poses: Array[Transform3D], energy: float=0.0) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _mesh(size,tint,energy)
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
	var part := MultiMeshInstance3D.new()
	part.name = label
	part.multimesh = batch
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)

func _shell_profile(y: float,half_x: float,back: float,front: float,bevel: float) -> Array[Vector3]:
	return [Vector3(-half_x+bevel,y,front),Vector3(half_x-bevel,y,front),
		Vector3(half_x,y,front-bevel),Vector3(half_x,y,back+bevel),
		Vector3(half_x-bevel,y,back),Vector3(-half_x+bevel,y,back),
		Vector3(-half_x,y,back+bevel),Vector3(-half_x,y,front-bevel)]

func _build_tower_shell(hub: StaticBody3D,summit: float,floors: int) -> void:
	# One chamfered, rising shell. Exact hull and exterior share vertices.
	# The heavily flared upper shoulder visually supports the broad roof.
	var base := _shell_profile(0.0,4.77,-8.40,8.18,.82)
	var waist := _shell_profile(summit*.74,4.31,-8.15,8.18,.72)
	var cap := _shell_profile(summit-.58,24.50,ARENA_ORIGIN_Z-26.0,8.18,3.15)
	var ring := [base,waist,cap]
	var surf := SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.albedo_color = Color.WHITE
	metal.metallic = .37
	metal.roughness = .66
	var facets := [Color("#34444e"),Color("#4a5960"),Color("#303e49"),Color("#465560"),
		Color("#364752"),Color("#4a5960"),Color("#2b3740"),Color("#465560")]
	for n in range(ring.size()-1):
		for face in 8:
			var j := (face+1)%8
			var quad: Array[Vector3] = [ring[n][face],ring[n][j],ring[n+1][j],ring[n+1][face]]
			var mid := (quad[0]+quad[1]+quad[2]+quad[3])*.25
			var normal := (quad[2]-quad[0]).cross(quad[1]-quad[0]).normalized()
			var invert_order := normal.dot(Vector3(mid.x,0,mid.z+float(n)*7.0))<0.0
			if invert_order:
				normal = -normal
			for i: int in ([0,2,1,0,3,2] if invert_order else [0,1,2,0,2,3]):
				surf.set_color(facets[face].lightened(.04*float(n)))
				surf.set_normal(normal)
				surf.add_vertex(quad[i])
	surf.set_material(metal)
	var shell := MeshInstance3D.new()
	shell.name = "MonolithicRelayShell"
	shell.mesh = surf.commit()
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hub.add_child(shell)
	# The waist deliberately tapers inward, so use two convex sections
	# instead of a single convex envelope that would create invisible walls.
	for n in range(ring.size()-1):
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array(ring[n]+ring[n+1])
		var fixture := CollisionShape3D.new()
		fixture.name = "RelayShellCollision%d"%n
		fixture.shape = shape
		hub.add_child(fixture)
	var panels: Array[Transform3D] = []
	var warning: Array[Transform3D] = []
	for floor in range(1,floors):
		var y := PAD_TOP+floor*FLOOR_HEIGHT
		if y>=summit*.72:
			break
		for side: float in [-1.0,1.0]:
			var x := side*lerpf(3.66,3.32,y/(summit*.74))
			panels.append(Transform3D(Basis.IDENTITY,Vector3(x,y,8.23)))
			if floor%4==0:
				warning.append(Transform3D(Basis.IDENTITY,Vector3(x,y+.35,8.30)))
	_repeat_boxes(hub,"EmbossedSkinPanels",Vector3(.62,2.45,.13),Color("#24333e"),panels)
	_repeat_boxes(hub,"FlushServiceLamps",Vector3(.19,.13,.07),Color("#b7d5e6"),warning,.33)
	for side: float in [-1.0,1.0]:
		for x: float in [2.08,2.37]:
			_part(hub,"VerticalConduit",Vector3(.10,summit-.81,.10),Vector3(side*x,(summit-.81)*.5,8.255),Color("#677786"))
		# One flush accent follows the broad upper front shoulder.
		var start := Vector3(side*4.05,summit*.74,8.25)
		var end := Vector3(side*19.90,summit-.77,8.25)
		var axis := (end-start).normalized()
		_part(hub,"ShoulderAccent",Vector3(.24,start.distance_to(end),.075),(start+end)*.5,Color("#8da4ad"),false,.27,Basis(Quaternion(Vector3.UP,axis)))

func _build_tower(row: Dictionary) -> void:
	var hub := StaticBody3D.new()
	hub.name = "Waypoint_%s"%row.id
	hub.collision_layer = 1
	hub.collision_mask = 0
	add_child(hub)
	hub.global_position = _center(row)
	_live[row.id]=hub
	_part(hub,"Apron",Vector3(10.3,3.4,24.2),Vector3(0,PAD_TOP-1.70,0),TRACE_TINT,true)
	_part(hub,"LandingStripe",Vector3(2.2,.028,2.0),Vector3(-3.3,PAD_TOP+.013,10.30),Color("#3c6967"))
	var pad_map: Vector2 = row.map
	var toe: float = _world._rendered_height(pad_map+Vector2(-3.03,-16.9))-float(row.ground)
	# Stagger short ground treads to the travel apron; no sloped approach.
	var tread_rise := absf(PAD_TOP-toe)
	var step_count := maxi(6,ceili(tread_rise/.24))
	for step in step_count:
		var y := lerpf(toe+.10,PAD_TOP,float(step+1)/step_count)
		var depth := 5.1/step_count
		_part(hub,"ApronTread",Vector3(3.4,1.3,depth+.02),
			Vector3(-3.03,y-.65,17.20-(step+.5)*depth),TRACE_TINT,true)
	var summit := summit_height(row)
	var floors: int = row.floors
	var paint := Color("#3e5060")
	_build_tower_shell(hub,summit,floors)
	# The ladder stands clear of the continuous outer shell. There are no
	# side pegs, external landings, or stacked walkable mid-level decks.
	_part(hub,"LadderLeft",Vector3(.12,summit+1.10,.15),Vector3(-.79,(summit+1.10)*.5,LADDER_Z),AMBER)
	_part(hub,"LadderRight",Vector3(.12,summit+1.10,.15),Vector3(.79,(summit+1.10)*.5,LADDER_Z),AMBER)
	var ladder := Marker3D.new()
	ladder.name = "RelayLadder"
	ladder.position = Vector3(0,PAD_TOP,LADDER_Z+.31)
	ladder.set_meta(&"rise",summit-PAD_TOP)
	const STEP := .43
	const FIRST_RUNG := .24
	var rung_count := ceili((summit+.6)/STEP)
	# Presentation reads the same authored rung geometry without adding
	# collisions or searching for render meshes near the camera.
	ladder.set_meta(&"rung_origin",Vector3(0,FIRST_RUNG-PAD_TOP,-.31))
	ladder.set_meta(&"rung_spacing",STEP)
	ladder.set_meta(&"rung_count",rung_count)
	hub.add_child(ladder)
	ladder.add_to_group(&"relay_ladder")
	var rungs: Array[Transform3D] = []
	for i in rung_count:
		rungs.append(Transform3D(Basis.IDENTITY,Vector3(0,FIRST_RUNG+i*STEP,LADDER_Z)))
	_repeat_boxes(hub,"LadderRungs",Vector3(1.53,.074,.10),Color("#c6ab81"),rungs)
	var roof := CommandArena.new()
	roof.name = "SummitArena"
	roof.position = Vector3(0,summit,ARENA_ORIGIN_Z)
	hub.add_child(roof)
	roof.build(String(row.title).to_upper(),Commander.PROFILES[int(row.profile)][2],true)
	_roofs[row.id] = roof
	# Terrain-lit rear lens and support frame are outside the clear crest.
	var beacon_z := ARENA_ORIGIN_Z-31.80
	_part(hub,"BeaconSpine",Vector3(.55,6.3,.56),Vector3(0,summit+2.58,beacon_z),paint,true)
	_part(hub,"Crown",Vector3(3.4,.75,2.37),Vector3(0,summit+5.72,beacon_z),TRACE_TINT,true)
	_part(hub,"BeaconLens",Vector3(2.46,.69,1.28),Vector3(0,summit+6.28,beacon_z),AMBER,false,1.65)
	_part(hub,"ConsoleLamp",Vector3(1.31,.073,.43),Vector3(0,1.47,8.13),AMBER,false,.8,Basis(Vector3.RIGHT,-0.25))
	_part(hub,"RelaySignBack",Vector3(3.40,.88,.09),Vector3(0,2.35,8.38),TRACE_TINT)
	_part(hub,"SummitSignBack",Vector3(5.40,.93,.09),Vector3(0,summit+1.82,beacon_z+.04),TRACE_TINT)
	var sign := Label3D.new()
	sign.name = "RelaySign"
	sign.position = Vector3(0,2.35,8.45)
	sign.pixel_size = 0.009
	sign.font_size = 37
	sign.outline_size = 6
	sign.modulate = Color("#ffce9c")
	hub.add_child(sign)
	var challenge := Label3D.new()
	challenge.name = "SummitChallenge"
	challenge.position = Vector3(0,summit+1.82,beacon_z+.11)
	challenge.pixel_size = .014
	challenge.font_size = 76
	challenge.outline_size = 10
	challenge.modulate = AMBER
	hub.add_child(challenge)
	_refresh_light(row.id)

func _refresh_light(id: StringName) -> void:
	var hub: StaticBody3D = _live[id]
	var lit := _unlocked.has(id)
	var challenge := hub.get_node("SummitChallenge") as Label3D
	challenge.text = "RELAY ONLINE" if lit else "◆  SUMMIT ARENA"
	SignFit.fit(challenge,SUMMIT_SIGN_AREA)
	var tint := MINT if lit else AMBER
	var top := hub.get_node("BeaconLens") as MeshInstance3D
	top.mesh = _mesh(Vector3(2.46,.69,1.28),tint,1.65)
	var plate := hub.get_node("ConsoleLamp") as MeshInstance3D
	plate.mesh = _mesh(Vector3(1.31,.073,.43),tint,.8)
	var sign := hub.get_node("RelaySign") as Label3D
	sign.text = "%s  /  %02d FLOORS\n%s"%[get_title(id),_items[id].floors,"RELAY ONLINE" if lit else "BOSS AT SUMMIT: CLIMB LADDER"]
	sign.modulate = Color("#b3fff2") if lit else Color("#ffce9c")
	SignFit.fit(sign,RELAY_SIGN_AREA)
