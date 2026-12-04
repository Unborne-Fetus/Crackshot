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
const SUMMIT_Y := 15.52
const MINT := Color("#75ffe5")
const AMBER := Color("#ffa256")
const PAD_TOP := 0.16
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
	for index: int in SITE_IDS:
		var poi: Array = World.POIS[index]
		var center: Vector2 = poi[1]
		var candidate := _choose_position(index,center,poi[2]=="outpost")
		if candidate.is_empty():
			continue
		# Its canonical POI index is permanent across UI sort, translation or
		# terrain moves. Use a saved ID, never an approximate map coordinate.
		var id := StringName("basin_relay_%02d"%index)
		var title := String(poi[0]).capitalize()+" Relay"
		var record := {"id":id,"title":title,"map":candidate.map,"ground":candidate.ground,"site":index}
		_records.append(record)
		_items[id]=record

func records() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in _records:
		result.append({"id":row.id,"title":row.title,"map":row.map,"unlocked":_unlocked.has(row.id)})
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

func _choose_position(index: int,center: Vector2,fort: bool) -> Dictionary:
	var best := INF
	var result := {}
	for ring in 4:
		var radius := (World.FORT_HALF+62.0 if fort else 75.0)+36.0*ring
		var directions := 8 if fort else 12
		for i in directions:
			var a := TAU*float(posmod(i+index,directions))/directions
			var dir := Vector2(cos(a),sin(a))
			var distance := radius/maxf(absf(dir.x),absf(dir.y)) if fort else radius
			var p := center+dir*distance
			if p.x < -World.HALF+26.0 or p.x>World.HALF-26.0 or p.y<26.0 or p.y>World.SIDE_METERS-26.0:
				continue
			if p.distance_squared_to(World.HUB_MAP)<245.0*245.0 or _world.fort_index_at(p)>=0 or _world._in_tunnel(p,28.0):
				continue
			if _world._trail_distance(p,_world._cell(p))<12.0:
				continue
			var blocked := false
			for row in _records:
				var previous: Vector2 = row.map
				if previous.distance_squared_to(p)<90.0*90.0:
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
					var spot: float = _world._rendered_height(p+Vector2(x,z))
					min_y = minf(min_y,spot)
					max_y = maxf(max_y,spot)
			if min_y<World.WATER_LEVEL+2.0 or max_y>270.0 or max_y-min_y>3.3:
				continue
			var score := (max_y-min_y)*3.0+float(ring)*3.2+float(i)*0.06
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
			boss.active = boss.enabled and bool(player.get("active")) and relative.y>=-0.24 and relative.y<12.0 and absf(relative.x)<8.0 and absf(relative.z)<12.7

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
	_ramp(hub,Vector3(-3.03,toe+.06,16.9),Vector3(-3.03,PAD_TOP,12.0),-1)
	var paint := Color("#3e5060")
	for side: float in [-1,1]:
		for z: float in [-8.3,8.3]:
			_part(hub,"Leg",Vector3(.62,15.7,.62),Vector3(side*5.06,7.9,z),paint,true)
			_part(hub,"LegStripe",Vector3(.135,13.7,.11),Vector3(side*5.43,7.9,z+.31),AMBER,false,.20)
	_part(hub,"Mast",Vector3(.76,SUMMIT_Y,.76),Vector3(0,SUMMIT_Y*.5,-.25),paint,true)
	for i in 4:
		var x := -3.03 if i%2==0 else 3.03
		var z := 8.10 if i%2==0 else -8.10
		var bottom := Vector3(x,PAD_TOP+3.84*i,z)
		var top := Vector3(x,PAD_TOP+3.84*(i+1),-z)
		_ramp(hub,bottom,top,i)
		if i<3:
			_part(hub,"Switchback",Vector3(10.3,.44,3.61),Vector3(0,top.y-.22,top.z+signf(top.z)*1.52),paint,true)
			_part(hub,"TurnRail",Vector3(10.1,1.15,.15),Vector3(0,top.y+.56,top.z+signf(top.z)*3.30),TRACE_TINT,true)
	# Leave a real stairwell above the last flight. The south lip links
	# the stair exit to the rooftop arena without blocking headroom.
	_part(hub,"SummitDeck",Vector3(6.79,.82,18.66),Vector3(-1.97,SUMMIT_Y-.41,-.12),TRACE_TINT,true)
	_part(hub,"SummitLanding",Vector3(4.03,.57,2.20),Vector3(3.42,SUMMIT_Y-.285,9.05),TRACE_TINT,true)
	_part(hub,"SummitInnerRail",Vector3(.17,1.56,14.78),Vector3(1.44,SUMMIT_Y+.77,-1.92),paint,true)
	_part(hub,"SummitExitRail",Vector3(10.8,1.66,.18),Vector3(0,SUMMIT_Y+.83,10.13),paint,true)
	# Left and right parapets do not cross the stair exit at +Z.
	for side: float in [-1,1]:
		_part(hub,"SummitRailing",Vector3(.21,1.68,18.2),Vector3(side*5.26,SUMMIT_Y+.83,-.10),paint,true)
	_part(hub,"SummitRailing",Vector3(10.55,1.68,.21),Vector3(0,SUMMIT_Y+.83,-9.44),paint,true)
	_part(hub,"SummitRailing",Vector3(6.0,1.68,.21),Vector3(-2.27,SUMMIT_Y+.83,9.21),paint,true)
	_part(hub,"SummitEdging",Vector3(10.44,.25,.165),Vector3(0,SUMMIT_Y-.06,9.335),MINT,false,.65)
	# Tall lens clearly reads from an approach, without covering the arena.
	_part(hub,"BeaconSpine",Vector3(.55,6.3,.56),Vector3(0,SUMMIT_Y+2.58,-9.40),paint,true)
	_part(hub,"Crown",Vector3(3.4,.75,2.37),Vector3(0,SUMMIT_Y+5.72,-9.40),TRACE_TINT,true)
	_part(hub,"BeaconLens",Vector3(2.46,.69,1.28),Vector3(0,SUMMIT_Y+6.28,-9.40),AMBER,false,1.65)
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

func _ramp(hub: StaticBody3D,a: Vector3,b: Vector3,i: int) -> void:
	var direction := (b-a).normalized()
	var tilt := Basis.looking_at(direction,Vector3.UP)
	var middle := (a+b)*0.5
	var length := a.distance_to(b)
	_part(hub,"Ramp%d"%i,Vector3(3.48,.36,length+.08),middle-tilt.y*.18,TRACE_TINT,true,0.0,tilt)
	for side: float in [-1,1]:
		_part(hub,"RampRail",Vector3(.13,1.05,length-.42),middle+Vector3(side*1.70,.54,0),Color("#65747f"),true,0.0,tilt)
		_part(hub,"RampEdge",Vector3(.088,.042,length-.30),middle+Vector3(side*1.49,.06,0),MINT,false,.24,tilt)

func _build_commander(row: Dictionary,hub: Node3D) -> void:
	var guard := RelayCommander.new()
	var index: int = SITE_IDS.find(row.site)
	guard.name = "RelayCommander"
	guard.configure_commander(PROFILE_IDS[index])
	guard.commander_title = "%s // RELAY GUARD"%guard.commander_title
	guard.max_health = 760.0+float(index%3)*115.0
	guard.position = Vector3(-1.92,SUMMIT_Y+.09,-2.0)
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
	sign.text = "%s\n%s"%[get_title(id),"RELAY ONLINE" if lit else "ASCEND  /  DEFEAT COMMANDER"]
	sign.modulate = Color("#b3fff2") if lit else Color("#ffce9c")
