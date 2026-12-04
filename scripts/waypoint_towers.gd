extends Node3D
## Physical Basin beacons. Map records remain available without spawning all
## of the structures; only the small group near the player gets meshes.
signal unlocked(id: StringName)
class RelayCommander extends "res://scripts/commander.gd":
	var summit_center := Vector3.ZERO
	func take_damage(amount: float) -> void:
		if active:
			super.take_damage(amount)
	func can_be_finished() -> bool:
		return active and super.can_be_finished()
	func _wander(delta: float) -> Vector3:
		# Hold the summit post instead of picking a field patrol route
		# off the roof and staring into the back rail. Pursuit and sound
		# investigation still use the parent controller.
		var home := summit_center-global_position
		home.y = 0.0
		if home.length_squared()>.20:
			return home.limit_length(.48)
		rotation.y = lerp_angle(rotation.y,PI,1.0-exp(-5.0*delta))
		return Vector3.ZERO
	func _shoot(destination: Vector3) -> void:
		var sequence := _sequence
		super._shoot(destination)
		# The crossfire offsets both beams. On the relay's narrow deck
		# a stationary target between them otherwise never takes a hit.
		if _profile==2 and _sequence!=sequence:
			commander_telegraph = "LANCE CROSSBOX"
			_queue_line(cannon.global_position,destination,.81,24.0,.74)
	func _physics_process(delta: float) -> void:
		super._physics_process(delta)
		if enabled and active:
			var at := global_position
			at.x = clampf(at.x,summit_center.x-2.55,summit_center.x+2.55)
			at.z = clampf(at.z,summit_center.z-4.3,summit_center.z+4.3)
			at.y = maxf(at.y,summit_center.y)
			global_position = at

const World := preload("res://scripts/open_world.gd")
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
var _bosses: Dictionary = {}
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
		result.append({"id":row.id,"title":row.title,"map":row.map,"floors":row.floors,"unlocked":_unlocked.has(row.id)})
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
		if _unlocked.has(id) and _bosses.has(id):
			var boss: RelayCommander = _bosses[id]
			boss.active=false
			boss.queue_free()
			_bosses.erase(id)
		elif not _unlocked.has(id) and not _bosses.has(id):
			_build_commander(_items[id],_live[id])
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
	if _live.has(id):
		_refresh_light(id)
	unlocked.emit(id)

func commander_in_combat(at: Vector3) -> CharacterBody3D:
	for boss: RelayCommander in _bosses.values():
		if is_instance_valid(boss) and boss.commander_engaged() and at.distance_squared_to(boss.global_position)<50.0*50.0:
			return boss
	return null

func landing(id: StringName) -> Vector3:
	if not _items.has(id) or not _unlocked.has(id):
		return Vector3.INF
	var row: Dictionary = _items[id]
	update_view(_access_point(row),true)
	# The terminal faces +Z. Arrivals are put on its apron, never in it.
	return _access_point(row)+Vector3.UP*0.21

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
	_poll -= delta
	if _poll>0.0 or not is_instance_valid(_world):
		return
	_poll = 0.25
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if is_instance_valid(player):
		update_view(player.global_position)
		for id: StringName in _bosses:
			var boss: RelayCommander = _bosses[id]
			var relative := player.global_position-boss.summit_center
			boss.active = boss.enabled and bool(player.get("active")) and player.get(&"is_ladder_climbing")!=true \
				and relative.y>=-0.24 and relative.y<12.0 and absf(relative.x-1.92)<5.0 and absf(relative.z-2.0)<9.1

func update_view(at: Vector3,force: bool=false) -> void:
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
			if _bosses.has(id):
				_bosses[id].active = false
				_bosses.erase(id)
			structure.queue_free()
			_live.erase(id)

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
	for side: float in [-1,1]:
		for z: float in [-8.3,8.3]:
			_part(hub,"ContinuousTowerLeg",Vector3(.71,summit,.71),Vector3(side*5.06,summit*.5,z),paint,true)
	_part(hub,"CentralMast",Vector3(.90,summit,.90),Vector3(0,summit*.5,-.25),paint,true)
	# Offset the shaft outside the floor fronts. Travel stays clear even with
	# full floors; side openings every five levels lead to physical rest bays.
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
	var bands: Array[Transform3D] = []
	var beacons: Array[Transform3D] = []
	for floor in range(1,floors):
		var y := PAD_TOP+floor*FLOOR_HEIGHT
		_part(hub,"ServiceFloor_%02d"%floor,Vector3(10.1,.30,15.8),Vector3(0,y-.15,-.15),TRACE_TINT,true)
		bands.append(Transform3D(Basis.IDENTITY,Vector3(0,y+.06,7.80)))
		beacons.append(Transform3D(Basis.IDENTITY,Vector3(-1.06,y+.40,LADDER_Z+.04)))
		if floor%5==0:
			_part(hub,"LadderRest_%02d"%floor,Vector3(3.84,.34,3.05),Vector3(2.86,y-.17,9.48),TRACE_TINT,true)
			_part(hub,"LadderRestRail",Vector3(.14,1.1,3.03),Vector3(4.80,y+.52,9.48),paint,true)
			_part(hub,"LadderRestRail",Vector3(3.45,1.1,.13),Vector3(3.02,y+.52,11.01),paint,true)
	_repeat_boxes(hub,"FloorFascias",Vector3(10.32,.14,.12),paint,bands)
	_repeat_boxes(hub,"LadderMarkers",Vector3(.17,.15,.16),AMBER,beacons,.35)
	# The only opening in the summit rail is aligned with the real ladder.
	_part(hub,"SummitDeck",Vector3(10.50,.70,18.58),Vector3(0,summit-.35,-.09),TRACE_TINT,true)
	for side: float in [-1,1]:
		_part(hub,"SummitSideRail",Vector3(.21,1.42,18.45),Vector3(side*5.27,summit+.71,-.09),paint,true)
		_part(hub,"SummitFrontRail",Vector3(4.12,1.42,.20),Vector3(side*3.19,summit+.71,9.20),paint,true)
	_part(hub,"SummitRearRail",Vector3(10.55,1.42,.21),Vector3(0,summit+.71,-9.41),paint,true)
	_part(hub,"SummitEdging",Vector3(10.44,.16,.16),Vector3(0,summit-.08,9.21),MINT,false,.65)
	# Solid comms cabinets give a solo player a lateral break in sight.
	# Keep the central entry and the ladder dismount completely clear.
	for side: float in [-1.0,1.0]:
		var cabinet := Vector3(side*2.99,summit+1.14,3.34 if side<0.0 else 1.26)
		_part(hub,"SummitSignalCabinet",Vector3(1.55,2.28,.78),cabinet,paint,true)
		_part(hub,"SummitSignalShield",Vector3(1.39,1.68,.05),cabinet+Vector3(0,-.05,.40),TRACE_TINT)
		_part(hub,"SummitSignalBand",Vector3(1.34,.07,.05),cabinet+Vector3(0,.68,.44),AMBER,false,.42)
	# Tall lens clearly reads from an approach, without covering the arena.
	_part(hub,"BeaconSpine",Vector3(.55,6.3,.56),Vector3(0,summit+2.58,-9.40),paint,true)
	_part(hub,"Crown",Vector3(3.4,.75,2.37),Vector3(0,summit+5.72,-9.40),TRACE_TINT,true)
	_part(hub,"BeaconLens",Vector3(2.46,.69,1.28),Vector3(0,summit+6.28,-9.40),AMBER,false,1.65)
	_part(hub,"ConsoleLamp",Vector3(1.31,.073,.43),Vector3(0,1.47,8.13),AMBER,false,.8,Basis(Vector3.RIGHT,-0.25))
	var sign := Label3D.new()
	sign.name = "RelaySign"
	sign.position = Vector3(0,2.35,8.45)
	sign.pixel_size = 0.009
	sign.font_size = 37
	sign.outline_size = 6
	sign.modulate = Color("#ffce9c")
	hub.add_child(sign)
	if not _unlocked.has(row.id):
		_build_commander(row,hub)
	_refresh_light(row.id)

func _build_commander(row: Dictionary,hub: Node3D) -> void:
	var guard := RelayCommander.new()
	guard.name = "RelayCommander"
	guard.configure_commander(int(row.profile))
	# The regional commander grants gear; the summit guard only activates
	# its own waypoint. Give new summit guards a distinct display title.
	guard.commander_title = ("%s // GUARD"%String(row.title).to_upper()) if row.infill else ("%s // RELAY GUARD"%guard.commander_title)
	guard.max_health = float(row.health)
	if int(row.profile)==2:
		guard.commander_ability = "Phase Lance / Three-Way Crossfire"
	guard.position = Vector3(-1.92,summit_height(row)+.09,-2.0)
	# The ladder is at +Z. No omniscience or pre-crest damage: standard
	# sight checks still decide whether the guard notices the player.
	guard.rotation.y = PI
	guard.summit_center = hub.global_position+guard.position
	guard.active = false
	hub.add_child(guard)
	guard.active = false
	guard.defeated.connect(_claim_commander.bind(row.id),CONNECT_ONE_SHOT)
	_bosses[row.id] = guard

func _refresh_light(id: StringName) -> void:
	var hub: StaticBody3D = _live[id]
	var lit := _unlocked.has(id)
	var tint := MINT if lit else AMBER
	var top := hub.get_node("BeaconLens") as MeshInstance3D
	top.mesh = _mesh(Vector3(2.46,.69,1.28),tint,1.65)
	var plate := hub.get_node("ConsoleLamp") as MeshInstance3D
	plate.mesh = _mesh(Vector3(1.31,.073,.43),tint,.8)
	var sign := hub.get_node("RelaySign") as Label3D
	sign.text = "%s  /  %02d FLOORS\n%s"%[get_title(id),_items[id].floors,"RELAY ONLINE" if lit else "LADDER: MOVE FORWARD TO CLIMB"]
	sign.modulate = Color("#b3fff2") if lit else Color("#ffce9c")
