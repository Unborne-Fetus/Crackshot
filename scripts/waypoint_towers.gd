extends Node3D
## Physical Basin beacons. Map records remain available without spawning all
## of the structures; only the small group near the player gets meshes.
signal unlocked(id: StringName)
signal commander_cleared(id: StringName)
signal security_card_collected(id: StringName)
const TERMINAL_SITE:=Vector3(-21.9,0,19.85)
# RearBarrier's inside face is z=-32.0. The console stays just right
# of the central beacon, with its interaction face toward the deck.
const GHOSTLIGHT_TERMINAL_SITE:=Vector3(3.8,0,-31.20)
const TERMINAL_SECONDS:=2.30
const TERMINAL_GATES:= [.78,1.56]
const TERMINAL_ACTIONS:= ["Tune relay channel","Transmit relay code"]
# The screen copy is laid out separately from the interaction prompt.
const TERMINAL_SCREEN_ACTIONS:= ["TUNE RELAY\nCHANNEL","TRANSMIT\nRELAY CODE"]
const TERMINAL_SCREEN_SINGLE := Vector2(1.00,.17)
const TERMINAL_SCREEN_STACK := Vector2(1.00,.33)
const TERMINAL_SEGMENTS:=8
const World := preload("res://scripts/open_world.gd")
const Frontier := preload("res://scripts/frontier_waypoints.gd")
const CommandArena := preload("res://scripts/commander_arena.gd")
const Commander := preload("res://scripts/commander.gd")
const RelayHand := preload("res://scripts/relay_hand.gd")
var _relay_hand: Node3D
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
const GHOSTLIGHT := &"basin_relay_16"
const HOIST_Z := 10.48
const HOIST_SIZE := Vector3(1.86,.23,2.34)
const HOIST_SPEED := 14.5
const HOIST_DOOR_TIME := .30
const HOIST_APRON_WIDTH := 10.3
const HOIST_APRON_END := 12.10
const HOIST_STAIR_RUN := 5.10
const HOIST_MAX_RISER := .22
const HOIST_POCKET_REAR := 9.29
const HOIST_POCKET_FRONT := 11.67
const HOIST_POCKET_SIDE := .96
const HOIST_CRADLE_TOP := PAD_TOP-HOIST_SIZE.y-.025
const HOIST_CRADLE_DEPTH := 3.4
const HOSTILE_VIEW_RANGE := 2200.0
const HOSTILE_IRON := Color("#2b2325")
const HOSTILE_RUST := Color("#913f2e")
const HOSTILE_RED := Color("#d04e2c")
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
var _defeated_pending: Dictionary = {}
var _dropped_cards: Dictionary = {}
var _card_nodes: Dictionary = {}
var _terminals: Dictionary = {}
var _hacking: StringName = &""
var _hack_elapsed:=0.0
var _hack_gate:=0
var _live: Dictionary = {}
var _roofs: Dictionary = {}
var _cache: Dictionary = {}
var _poll := 0.2
var _focus := Vector3.INF
var _ghost_hoist: Dictionary={}
var _ghost_silhouette: Node3D
var _ghost_hoist_parked_top:=false
var _ghost_distant_cage:Node3D

func setup(terrain: Node3D, stage_desktop: bool=false) -> void:
	if is_instance_valid(_world):
		return
	_world = terrain
	name = "WaypointTowers"
	if not _world.legacy_overworld_structures:
		set_physics_process(false)
		if stage_desktop:
			await get_tree().process_frame
		return
	if stage_desktop:
		# Never stream a partial set of relay records while a native cover
		# is presenting the survey over several idle frames.
		set_physics_process(false)
	var placement_grid: Dictionary = {}
	# Like the infill survey, native startup can reuse sampled lattice vertices
	# between regular relays. Retain the original synchronous path elsewhere.
	var regular_grid: Variant = placement_grid if stage_desktop else null
	var deadline := Time.get_ticks_usec()+8000
	for i in SITE_IDS.size():
		_register(SITE_IDS[i],FLOOR_COUNTS[i],PROFILE_IDS[i],false,regular_grid)
		if stage_desktop and Time.get_ticks_usec()>=deadline:
			await get_tree().process_frame
			deadline = Time.get_ticks_usec()+8000
	for i in ADDITIONAL_RELAYS.size():
		var spec: Array = ADDITIONAL_RELAYS[i]
		_register(spec[0],spec[1],spec[2],true,placement_grid)
		if stage_desktop and Time.get_ticks_usec()>=deadline:
			await get_tree().process_frame
			deadline = Time.get_ticks_usec()+8000

	if _world.windows_expansion_enabled():
		for site: Dictionary in Frontier.SITES:
			_register_frontier(site,placement_grid)
			if stage_desktop and Time.get_ticks_usec()>=deadline:
				await get_tree().process_frame
				deadline = Time.get_ticks_usec()+8000
	if stage_desktop:
		set_physics_process(true)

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
		result.append({"id":row.id,"title":row.title,"map":row.map,"floors":row.floors,"unlocked":_unlocked.has(row.id),"awaiting_terminal":_defeated_pending.has(row.id),"frontier":row.get("frontier",false),"command_map":_world._map(_access_point(row))})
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

func pending_ids() -> Array[StringName]:
	var ids:Array[StringName]=[]
	for row in _records:
		if _defeated_pending.has(row.id):
			ids.append(row.id)
	return ids

func dropped_cards() -> Dictionary:
	return _dropped_cards.duplicate()

func _safe_card_spot(p:Vector3) -> Vector3:
	# Keep the dropped prop on the open middle of the roof, away from
	# cover, moving side platforms, barriers and the ladder opening.
	return Vector3(clampf(p.x,-3.2,3.2),.10,clampf(p.z,-17.0,-6.0))

func set_pending(ids:Array, cards:Dictionary={}) -> void:
	_cancel_terminal()
	_defeated_pending.clear()
	_dropped_cards.clear()
	for raw:Variant in ids:
		if raw is String or raw is StringName:
			var id:=StringName(raw)
			if _items.has(id) and not _unlocked.has(id):
				_defeated_pending[id]=true
				var spot:Variant=cards.get(id,cards.get(String(id)))
				if spot is Vector3 and spot.is_finite():
					_dropped_cards[id]=_safe_card_spot(spot)
	for id:StringName in _live:
		_refresh_light(id)

func _claim_commander(id: StringName) -> void:
	if not _items.has(id) or _unlocked.has(id) or _defeated_pending.has(id):
		return
	_defeated_pending[id]=true
	# Victory releases the arena even if the player leaves before using
	# its terminal. Only the terminal writes the travel unlock.
	var room := _roofs.get(id) as CommandArena
	var card_source := Vector3.INF
	if is_instance_valid(room):
		var guard:=_world._commander as Node3D
		var spot:=room.to_local(guard.global_position) if is_instance_valid(guard) else CommandArena.BOSS
		_dropped_cards[id]=_safe_card_spot(spot)
		if spot.is_finite():
			card_source=spot+Vector3.UP*.78
		_world.finish_relay_rooftop.call_deferred(room.get_instance_id())
	if _live.has(id):
		_refresh_light(id,card_source)
	commander_cleared.emit(id)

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
		var ready:=_defeated_pending.has(id)
		var terminal_site := GHOSTLIGHT_TERMINAL_SITE if id==GHOSTLIGHT else TERMINAL_SITE
		var terminal:Vector3=(_roofs[id] as Node3D).to_global(terminal_site+Vector3.BACK)
		var needs_card:=_dropped_cards.has(id)
		var card:Vector3=(_roofs[id] as Node3D).to_global(_dropped_cards[id]) if needs_card else terminal
		var target:=apron if below else (card if ready else summit)
		var title:="TOWER BOSS / SUMMIT ARENA"
		if ready:
			title="SECURITY KEYCARD / SUMMIT" if needs_card else "RELAY TERMINAL / SUMMIT"
		guide = {"target":target,"title":title,"rooftop":true,
			"climb":below,"hoist":id==GHOSTLIGHT,"terminal":ready and not below,"height":maxf(0.0,summit.y-at.y)}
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
		if _unlocked.has(id) or _defeated_pending.has(id):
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
		var height:=summit_height(row)
		if row.id==GHOSTLIGHT and _below_hoist_cradle(local):
			return _access_point(row)+Vector3.UP*.04
		if local.y>PAD_TOP+.3 and local.y<height-.15 and absf(local.x)<5.8 and local.z>-8.7 and local.z<11.7:
			return _access_point(row)+Vector3.UP*.04
		if row.id!=GHOSTLIGHT and absf(local.x)<CommandArena.HALF_WIDTH and absf(local.z-ARENA_ORIGIN_Z)<CommandArena.HALF_LENGTH and local.y>=height-.15 and local.y<height+3.8:
			var feet:=local-Vector3(0,height,ARENA_ORIGIN_Z)
			var plan:Array=CommandArena.RELAY_COVER_PLANS[_ordinary_roof_plan(row.id)]
			for spec:Array in plan:
				var offset:=(feet-Vector3(spec[0],0,spec[1])).rotated(Vector3.UP,-deg_to_rad(spec[5]))
				if feet.y<float(spec[4])-.035 and absf(offset.x)<float(spec[2])*.5+.43 and absf(offset.z)<float(spec[3])*.5+.43:
					return _challenge_point(row)+Vector3.UP*.12
	return at

func _ordinary_roof_plan(id:StringName) -> int:
	return posmod(String(id).hash(),CommandArena.RELAY_COVER_PLANS.size())

func _center(row: Dictionary) -> Vector3:
	var at: Vector2 = row.map
	return _world.to_global(Vector3(at.x,float(row.ground),World.NORTH-at.y))

func _access_point(row: Dictionary) -> Vector3:
	return _center(row)+Vector3(-3.3,PAD_TOP,10.3)

func _choose_position(index: int,center: Vector2,fort: bool,infill: bool=false,placement_grid: Variant=null) -> Dictionary:
	var best := INF
	var result := {}
	if index==World.GHOSTLIGHT_SITE and _world.windows_expansion_enabled():
		# The established starter relay is a different destination from
		# the moved motorcycle outpost. Keep its published waypoint/map
		# seat so an existing relay checkpoint or old guide cannot drift.
		var published := Vector2(0.0,6646.4945)
		var top := -INF
		for x: float in [-6.0,0.0,6.0]:
			for y: float in [-11.0,0.0,11.0]:
				top=maxf(top,_world._interpolated_height(published+Vector2(x,y),World.SUBDIVISIONS,false,placement_grid))
		return {"map":published,"ground":top}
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
	_recover_ghost_hoist_pocket(player)
	_step_hoist(delta)
	_tick_terminal(delta,player)
	if not _roofs.is_empty():
		# Player death releases the tower immediately. Respawn cleanup remains safe if already open.
		if player.health<=0.0 and is_instance_valid(_world.active_relay_room()):
			_world.close_command_arena()
		update_summit_encounter(player.global_position,player.health>0.0 and player.active and player.is_on_floor() and not player.is_ladder_climbing and not player.motorcycle_active and not player.lift_passenger)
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
			if id==GHOSTLIGHT:
				_release_hoist_passenger()
				_ghost_hoist.clear()
			var structure: Node3D = _live[id]
			structure.queue_free()
			_live.erase(id)
			_roofs.erase(id)
			_terminals.erase(id)
			_card_nodes.erase(id)
			if _hacking==id:
				_cancel_terminal()
		if id==GHOSTLIGHT:
			_sync_ghost_silhouette(row,distance)

func _sync_ghost_silhouette(row:Dictionary,distance:float) -> void:
	var show:=not _live.has(GHOSTLIGHT) and distance<=HOSTILE_VIEW_RANGE*HOSTILE_VIEW_RANGE
	if show and not is_instance_valid(_ghost_silhouette):
		_ghost_silhouette=Node3D.new()
		_ghost_silhouette.name="GhostlightDistantSilhouette"
		add_child(_ghost_silhouette)
		_ghost_silhouette.global_position=_center(row)
		var h:=summit_height(row)
		_build_tower_shell(_ghost_silhouette,h,int(row.floors),true,false)
		_build_hostile_crown(_ghost_silhouette,h)
		_ghost_distant_cage=Node3D.new()
		_ghost_distant_cage.name="DistantOreCage"
		_ghost_silhouette.add_child(_ghost_distant_cage)
		_part(_ghost_distant_cage,"Floor",HOIST_SIZE,Vector3.ZERO,HOSTILE_IRON)
		for side:float in [-1.0,1.0]:
			_part(_ghost_distant_cage,"Side",Vector3(.13,1.72,2.1),Vector3(side*.87,.98,0),HOSTILE_RUST)
		_part(_ghost_distant_cage,"RoofFrame",Vector3(1.86,.12,2.24),Vector3(0,2.2,0),HOSTILE_IRON)
	if is_instance_valid(_ghost_silhouette):
		_ghost_silhouette.visible=show
		var floor_y:=summit_height(row) if _ghost_hoist_parked_top else PAD_TOP
		_ghost_distant_cage.position=Vector3(0,floor_y-HOIST_SIZE.y*.5,HOIST_Z)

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

func _build_tower_shell(hub:Node3D,summit:float,floors:int,ghost:=false,collision:=true) -> void:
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
	var facets := [Color("#3d2729"),Color("#593533"),Color("#32272a"),Color("#56332e"),
		Color("#472624"),Color("#573532"),Color("#352527"),Color("#56332e")]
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
	if not collision:
		return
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
	if not ghost:
		_repeat_boxes(hub,"FlushServiceLamps",Vector3(.19,.13,.07),HOSTILE_RUST,warning,.29)
	for side: float in [-1.0,1.0]:
		for x: float in [2.08,2.37]:
			_part(hub,"VerticalConduit",Vector3(.10,summit-.81,.10),Vector3(side*x,(summit-.81)*.5,8.255),Color("#80675d"))
		# One flush accent follows the broad upper front shoulder.
		var start := Vector3(side*4.05,summit*.74,8.25)
		var end := Vector3(side*19.90,summit-.77,8.25)
		var axis := (end-start).normalized()
		_part(hub,"ShoulderAccent",Vector3(.24,start.distance_to(end),.075),(start+end)*.5,HOSTILE_RUST,false,.19,Basis(Quaternion(Vector3.UP,axis)))

func _build_tower(row: Dictionary) -> void:
	var hub := StaticBody3D.new()
	hub.name = "Waypoint_%s"%row.id
	hub.collision_layer = 1
	hub.collision_mask = 0
	add_child(hub)
	hub.global_position = _center(row)
	_live[row.id]=hub
	var hostile:bool=row.id==GHOSTLIGHT
	if hostile:
		# A real landing pocket, rather than a solid apron passing through
		# the cage's platform. All four walkable edges keep the old elevation.
		_hoist_apron_piece(hub,"ApronBack",-HOIST_APRON_WIDTH*.5,HOIST_APRON_WIDTH*.5,-HOIST_APRON_END,HOIST_POCKET_REAR)
		_hoist_apron_piece(hub,"ApronFront",-HOIST_APRON_WIDTH*.5,HOIST_APRON_WIDTH*.5,HOIST_POCKET_FRONT,HOIST_APRON_END)
		_hoist_apron_piece(hub,"ApronLeft",-HOIST_APRON_WIDTH*.5,-HOIST_POCKET_SIDE,HOIST_POCKET_REAR,HOIST_POCKET_FRONT)
		_hoist_apron_piece(hub,"ApronRight",HOIST_POCKET_SIDE,HOIST_APRON_WIDTH*.5,HOIST_POCKET_REAR,HOIST_POCKET_FRONT)
		# The dock recess only needs to clear the cage's 23 cm floor.
		# A solid cradle below the entire swept car footprint prevents
		# a player from falling to raw terrain between the apron walls.
		_part(hub,"LowerHoistCradle",
			Vector3(HOIST_POCKET_SIDE*2.0,HOIST_CRADLE_DEPTH,HOIST_POCKET_FRONT-HOIST_POCKET_REAR),
			Vector3(0,HOIST_CRADLE_TOP-HOIST_CRADLE_DEPTH*.5,HOIST_Z),HOSTILE_IRON,true)
	else:
		_part(hub,"Apron",Vector3(10.3,3.4,24.2),Vector3(0,PAD_TOP-1.70,0),TRACE_TINT,true)
		_part(hub,"LandingStripe",Vector3(2.2,.028,2.0),Vector3(-3.3,PAD_TOP+.013,10.30),Color("#3c6967"))
	if hostile:
		_build_ghost_apron_stairs(hub,row)
	elif row.id in [&"basin_relay_06",&"basin_relay_23",&"basin_relay_24"]:
		_build_grounded_relay_access(hub,row)
	else:
		var pad_map: Vector2 = row.map
		var toe: float = _world._rendered_height(pad_map+Vector2(-3.03,-16.9))-float(row.ground)
		# Ordinary relays keep their authored stair width and route.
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
	_build_tower_shell(hub,summit,floors,hostile)
	if hostile:
		_build_hostile_crown(hub,summit)
		_build_ghost_hoist(hub,summit)
	else:
		_build_relay_ladder(hub,summit)
		_build_relay_crest_teeth(hub,summit)
	_build_relay_approach(hub)
	var roof := CommandArena.new()
	roof.name = "SummitArena"
	roof.seals_during_fight = row.id==GHOSTLIGHT
	roof.ghostlight_foundry = row.id==GHOSTLIGHT
	roof.position = Vector3(0,summit,ARENA_ORIGIN_Z)
	hub.add_child(roof)
	roof.build(String(row.title).to_upper(),Commander.PROFILES[int(row.profile)][2],true,
		_ordinary_roof_plan(row.id))
	_roofs[row.id] = roof
	_build_terminal(roof,row.id)
	# Terrain-lit rear lens and support frame are outside the clear crest.
	var beacon_z := ARENA_ORIGIN_Z-31.80
	_part(hub,"BeaconSpine",Vector3(.55,6.3,.56),Vector3(0,summit+2.58,beacon_z),paint,true)
	_part(hub,"Crown",Vector3(3.4,.75,2.37),Vector3(0,summit+5.72,beacon_z),TRACE_TINT,true)
	_part(hub,"BeaconLens",Vector3(2.46,.69,1.28),Vector3(0,summit+6.28,beacon_z),AMBER,false,1.65)
	# The load-bearing spine projects .28 m toward the observation deck.
	# Seat the plaque on that face, not across the middle of the spine.
	var summit_sign_z := beacon_z+.332
	_part(hub,"SummitSignBack",Vector3(5.40,.93,.10),Vector3(0,summit+1.82,summit_sign_z),TRACE_TINT)
	if not hostile:
		_part(hub,"ConsoleLamp",Vector3(1.31,.073,.43),Vector3(0,1.47,8.13),AMBER,false,.8,Basis(Vector3.RIGHT,-0.25))
		_part(hub,"RelaySignBack",Vector3(3.40,.88,.09),Vector3(0,2.35,8.38),TRACE_TINT)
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
	challenge.position = Vector3(0,summit+1.82,summit_sign_z+.066)
	challenge.pixel_size = .014
	challenge.font_size = 76
	challenge.outline_size = 10
	challenge.modulate = AMBER
	hub.add_child(challenge)
	_refresh_light(row.id)

# Visible warning posts flank, rather than cross, the original ascent.
func _build_relay_approach(hub:StaticBody3D) -> void:
	for side:float in [-1.0,1.0]:
		var x := side*2.42
		_part(hub,"RemnantWarningPost",Vector3(.63,1.64,.45),Vector3(x,PAD_TOP+.82,9.12),HOSTILE_IRON,true)
		_part(hub,"WarningPanelBacking",Vector3(.54,.86,.105),Vector3(x,PAD_TOP+1.09,9.36),HOSTILE_RUST)
		_part(hub,"WarningIndicatorL" if side<0.0 else "WarningIndicatorR",Vector3(.40,.09,.040),Vector3(x,PAD_TOP+1.35,9.43),HOSTILE_RED,false,1.25)
		var label := Label3D.new()
		label.name = "PerimeterWarning"
		label.position = Vector3(x,PAD_TOP+1.02,9.42)
		label.pixel_size = .004
		label.font_size = 27
		label.outline_size = 3
		label.modulate = Color("#f4be8d")
		hub.add_child(label,true)
	var tracks: Array[Transform3D] = []
	for side:float in [-1.0,1.0]:
		for strip in 5:
			var x := side*(1.78+float(strip)*.17)
			tracks.append(Transform3D(Basis(Vector3.UP,side*-.48),Vector3(x,PAD_TOP+.008,11.84)))
	_repeat_boxes(hub,"PerimeterFloorHatching",Vector3(.066,.010,.35),HOSTILE_RUST,tracks,.13)

func _build_relay_ladder(hub:StaticBody3D,summit:float) -> void:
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
func _build_hostile_crown(parent:Node3D,summit:float) -> void:
	# Dark blast vanes and broad oxide chevrons are readable as geometry,
	# not signs or point lights, and sit behind the fight deck.
	for side:float in [-1.0,1.0]:
		var lean:=Basis(Vector3.FORWARD,side*-.24)
		_part(parent,"HostileCrownVane",Vector3(2.62,12.8,2.05),
			Vector3(side*23.7,summit+3.6,ARENA_ORIGIN_Z-29.3),HOSTILE_IRON,false,0,lean)
		for station:float in [8.24,-41.0]:
			_part(parent,"HostileBrowSlash",Vector3(1.40,13.0,.22),
				Vector3(side*12.8,summit-4.6,station),HOSTILE_RUST,false,.18,lean)
		_part(parent,"HostileCrownMark",Vector3(1.12,4.8,.26),
			Vector3(side*24.7,summit+6.2,ARENA_ORIGIN_Z-28.2),HOSTILE_RED,false,.29,lean)

func _build_relay_crest_teeth(hub:Node3D,summit:float) -> void:
	# Shared Remnant architecture, but Ghostlight retains its unique wings
	# and cage. Fins stay outside the top combat enclosure.
	for side:float in [-1.0,1.0]:
		var lean:=Basis(Vector3.FORWARD,-side*.22)
		_part(hub,"RemnantCrestTooth",Vector3(2.05,6.1,1.76),Vector3(side*21.3,summit+2.18,ARENA_ORIGIN_Z-32.70),
			HOSTILE_IRON,false,0,lean)
		_part(hub,"RemnantOxideInset",Vector3(.92,4.2,.16),Vector3(side*21.68,summit+2.32,ARENA_ORIGIN_Z-31.77),
			HOSTILE_RUST,false,.19,lean)

func _build_grounded_relay_access(hub: StaticBody3D,row: Dictionary) -> void:
	# These three lower aprons had short, high treads; the capsule
	# repeatedly stranded on the risers even from the center approach.
	# A single solid, visible slope stays walkable and shares its exact
	# transform with the collision hull, rather than floating over stairs.
	const ACCESS_X := -3.03
	const TOE_Z := 17.7
	const TOP_Z := 12.10
	const THICKNESS := .27
	var center: Vector2 = row.map
	var y: float = _world._rendered_height(center+Vector2(ACCESS_X,-TOE_Z))-float(row.ground)
	var toe := Vector3(ACCESS_X,minf(y-.045,PAD_TOP-.045),TOE_Z)
	var landing := Vector3(ACCESS_X,PAD_TOP,TOP_Z)
	var along := (landing-toe).normalized()
	var side := Vector3.UP.cross(along).normalized()
	var normal := along.cross(side).normalized()
	var basis := Basis(side,normal,along)
	_part(hub,"ApronAccessRamp",Vector3(3.4,THICKNESS,toe.distance_to(landing)+.12),
		toe.lerp(landing,.5)-normal*THICKNESS*.5,TRACE_TINT,true,0.0,basis)


func _build_ghost_apron_stairs(hub:StaticBody3D,row:Dictionary) -> void:
	var pad_map:Vector2=row.map
	var toe_z:=HOIST_APRON_END+HOIST_STAIR_RUN
	var toe:=PAD_TOP-.09
	# Start flush at the lowest shoulder. A slight uphill side can meet
	# a later tread without creating a tall first riser on the low side.
	for x:float in [-4.95,-3.0,0.0,3.0,4.95]:
		toe=minf(toe,_world._rendered_height(pad_map+Vector2(x,-toe_z))-float(row.ground))
	var count:=maxi(6,ceili((PAD_TOP-toe)/HOIST_MAX_RISER))
	var depth:=HOIST_STAIR_RUN/float(count)
	for i in count:
		var top:=lerpf(toe,PAD_TOP,float(i+1)/float(count))
		var z:=toe_z-(float(i)+.5)*depth
		_part(hub,"FoundryApronTread%02d"%i,Vector3(HOIST_APRON_WIDTH,1.3,depth),Vector3(0,top-.65,z),TRACE_TINT,true)

static func _below_hoist_cradle(local:Vector3) -> bool:
	# This is the historic under-floor pocket, not the walkable apron
	# or the live cage. Limit recovery to the exact lower excavation.
	return absf(local.x)<HOIST_POCKET_SIDE and local.z>HOIST_POCKET_REAR \
		and local.z<HOIST_POCKET_FRONT and local.y<HOIST_CRADLE_TOP-.055 \
		and local.y>HOIST_CRADLE_TOP-HOIST_CRADLE_DEPTH


func _recover_ghost_hoist_pocket(actor:CharacterBody3D) -> void:
	if _ghost_hoist.is_empty() or not actor.active or actor.lift_passenger or actor.motorcycle_active:
		return
	var hub:Node3D=_ghost_hoist.hub
	var local:=hub.to_local(actor.global_position)
	var car:AnimatableBody3D=_ghost_hoist.car
	# The safety cradle is 25.5 cm below the apron. A player who lands
	# on it while the cage is away cannot walk through the interlock,
	# and the old recovery only detected feet below the solid cradle.
	var stranded_on_cradle:=car.position.y>PAD_TOP+.25 \
		and absf(local.x)<HOIST_POCKET_SIDE and local.z>HOIST_POCKET_REAR \
		and local.z<HOIST_POCKET_FRONT and local.y>=HOIST_CRADLE_TOP-.055 \
		and local.y<PAD_TOP-.075
	if stranded_on_cradle or _below_hoist_cradle(local):
		actor.relocate_player(_access_point(_items[GHOSTLIGHT])+Vector3.UP*.04)


func _hoist_apron_piece(hub:StaticBody3D,label:String,x0:float,x1:float,z0:float,z1:float) -> void:
	_part(hub,label,Vector3(x1-x0,3.4,z1-z0),Vector3((x0+x1)*.5,PAD_TOP-1.70,(z0+z1)*.5),TRACE_TINT,true)

func _hoist_car_door(car:AnimatableBody3D,label:String,side:float) -> Dictionary:
	var door:=Node3D.new()
	door.name=label
	car.add_child(door)
	for x:float in [-.73,-.36,0,.36,.73]:
		_part(door,"GateBar",Vector3(.075,1.92,.068),Vector3(x,.99,0),HOSTILE_IRON)
	_part(door,"Kickplate",Vector3(1.56,.34,.105),Vector3(0,.25,0),HOSTILE_RUST)
	_part(door,"Crossbar",Vector3(1.56,.115,.105),Vector3(0,1.88,0),HOSTILE_RUST)
	var guard:=CollisionShape3D.new()
	guard.name=label+"Guard"
	var shape:=BoxShape3D.new()
	shape.size=Vector3(1.57,1.92,.083)
	guard.shape=shape
	guard.position=Vector3(0,1.1,side*1.10)
	car.add_child(guard)
	return {"art":door,"guard":guard,"side":side}

func _pose_hoist_doors(front:float,back:float) -> void:
	for item:Array in [[_ghost_hoist.front_door,front],[_ghost_hoist.back_door,back]]:
		var door:Dictionary=item[0]
		var opened:float=item[1]
		var art:Node3D=door.art
		# Extend the safety lattice from the overhead frame, then fold the
		# visible sections up together into the overhead housing at each dock.
		art.position=Vector3(0,.112+1.86*opened,float(door.side)*1.10)
		art.scale.y=maxf(.06,1.0-.94*opened)
		(door.guard as CollisionShape3D).set_deferred(&"disabled",opened>.95)

func _build_ghost_hoist(hub:StaticBody3D,summit:float) -> void:
	var car:=AnimatableBody3D.new()
	car.name="GhostlightOreCage"
	car.collision_mask=0
	car.position=Vector3(0,(summit if _ghost_hoist_parked_top else PAD_TOP)-HOIST_SIZE.y*.5,HOIST_Z)
	hub.add_child(car)
	_part(car,"RivetedPlatform",HOIST_SIZE,Vector3.ZERO,HOSTILE_IRON,true)
	_part(car,"Drawbar",Vector3(1.74,.23,.14),Vector3(0,.015,1.12),HOSTILE_RUST)
	for side:float in [-1.0,1.0]:
		for z:float in [-.99,.99]:
			_part(car,"RecoveryCagePost",Vector3(.11,2.10,.11),Vector3(side*.87,1.15,z),HOSTILE_IRON)
		_part(car,"ArmoredSideKickplate",Vector3(.13,.39,2.08),Vector3(side*.87,.35,0),HOSTILE_RUST,true)
		_part(car,"UpperSideRail",Vector3(.11,.105,2.10),Vector3(side*.87,1.40,0),HOSTILE_IRON)
		_part(car,"DiagonalTensionBar",Vector3(.098,.10,2.34),
			Vector3(side*.87,1.36,0),HOSTILE_IRON,false,0,Basis(Vector3.RIGHT,.51*side))
		_part(hub,"HoistGuideRail",Vector3(.29,summit+3.25,.43),Vector3(side*1.14,(summit+3.25)*.5,HOIST_Z-.70),HOSTILE_IRON)
		# Lower cage guards keep unattended descending loads separate from
		# the waiting pad. The rear is closed only at ground level.
		_part(hub,"HoistLowerApronGuard",Vector3(.17,1.70,2.38),Vector3(side*1.09,.95,HOIST_Z),HOSTILE_IRON,true)
		_part(hub,"HoistHeadframeBrace",Vector3(.20,3.6,.26),Vector3(side*1.32,summit+1.35,HOIST_Z-.73),
			HOSTILE_RUST,false,0,Basis(Vector3.FORWARD,side*-.20))
	_part(hub,"HoistLowerRearGuard",Vector3(2.01,1.70,.15),Vector3(0,.95,9.29),HOSTILE_IRON,true)
	_part(hub,"HoistMachineryCrown",Vector3(2.82,.57,1.57),Vector3(0,summit+3.07,HOIST_Z-.28),HOSTILE_IRON)
	# The lower landing itself is the call interaction zone. The old
	# freestanding prop and its obstacle are not required by the hoist.
	_part(hub,"SummitCageThreshold",Vector3(1.92,.16,.12),Vector3(0,summit-.08,9.24),TRACE_TINT,true)
	_part(car,"DoorHeader",Vector3(1.85,.125,2.27),Vector3(0,2.17,0),HOSTILE_IRON,true)
	_part(car,"RideConsole",Vector3(.14,.42,.34),Vector3(-.843,1.00,-.22),HOSTILE_IRON)
	var ride_lever:=_part(car,"OreRideLever",Vector3(.095,.31,.09),Vector3(-.72,1.24,-.22),HOSTILE_RUST)
	_part(hub,"SummitCallPedestal",Vector3(.29,.93,.31),Vector3(1.64,summit+.465,8.54),HOSTILE_IRON,true)
	_part(hub,"SummitCallLever",Vector3(.095,.31,.09),Vector3(1.64,summit+1.05,8.54),HOSTILE_RUST,false,0,Basis(Vector3.FORWARD,.37))
	var front_door:=_hoist_car_door(car,"ApronCageDoor",1.0)
	var back_door:=_hoist_car_door(car,"SummitCageDoor",-1.0)
	var lower_gate:=_create_hoist_gate(hub,"LowerShaftGate",PAD_TOP,11.70)
	var upper_gate:=_create_hoist_gate(hub,"SummitShaftGate",summit,9.24)
	_ghost_hoist={"hub":hub,"car":car,"lower":lower_gate,"upper":upper_gate,
		"summit":summit,"top":_ghost_hoist_parked_top,"moving":false,"rider":null,"elapsed":0.0,
		"front_door":front_door,"back_door":back_door,"lever":ride_lever}
	_pose_hoist_doors(0.0 if _ghost_hoist_parked_top else 1.0,1.0 if _ghost_hoist_parked_top else 0.0)
	_sync_hoist_gates()

func _create_hoist_gate(hub:Node3D,label:String,y:float,z:float) -> StaticBody3D:
	var gate:=StaticBody3D.new()
	gate.name=label
	gate.position=Vector3(0,y,z)
	gate.collision_mask=0
	hub.add_child(gate)
	var guard:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(2.02,2.05,.16)
	guard.shape=shape
	guard.position.y=1.075
	gate.add_child(guard)
	for x:float in [-.84,-.42,0,.42,.84]:
		_part(gate,"DropGateTooth",Vector3(.12,1.95,.16),Vector3(x,1.075,0),HOSTILE_RUST)
	_part(gate,"DropGateCrosshead",Vector3(2.02,.17,.17),Vector3(0,1.98,0),HOSTILE_IRON)
	return gate

func _sync_hoist_gates() -> void:
	var lower:StaticBody3D=_ghost_hoist.lower
	var upper:StaticBody3D=_ghost_hoist.upper
	for gate:StaticBody3D in [lower,upper]:
		var shut:bool=_ghost_hoist.moving or (_ghost_hoist.top!=(gate==upper))
		gate.visible=shut
		gate.set_deferred(&"collision_layer",1 if shut else 0)

func _hoist_landing(at:Vector3) -> int:
	if _ghost_hoist.is_empty() or not is_instance_valid(_ghost_hoist.hub):
		return -1
	var local:Vector3=_ghost_hoist.hub.to_local(at)
	if absf(local.x)>3.58 or local.z<7.95 or local.z>13.3:
		return -1
	if absf(local.y-PAD_TOP)<.34 and local.z>9.34:
		return 0
	if absf(local.y-float(_ghost_hoist.summit))<.34:
		return 1
	return -1

func _inside_hoist(at:Vector3) -> bool:
	var car:AnimatableBody3D=_ghost_hoist.car
	var local:=car.to_local(at)
	return absf(local.x)<.78 and absf(local.z)<1.06 and absf(local.y-HOIST_SIZE.y*.5)<.22

func hoist_prompt(at:Vector3) -> String:
	var level:=_hoist_landing(at)
	if level<0 or _ghost_hoist.moving:
		return ""
	if _ghost_hoist.top!=(level==1):
		return "Call Ghostlight ore hoist"
	if _inside_hoist(at):
		return "Pull ore lever / descend" if level==1 else "Pull ore lever / summit"
	return "Board the ore cage"

func carrying_hoist_rider() -> bool:
	return not _ghost_hoist.is_empty() and is_instance_valid(_ghost_hoist.get("rider"))

func use_ghost_hoist(player:CharacterBody3D) -> bool:
	if not is_instance_valid(player) or not player.active or player.motorcycle_active or not player.is_on_floor() or _world.command_arena_active():
		return false
	var level:=_hoist_landing(player.global_position)
	if level<0 or _ghost_hoist.moving:
		return false
	var at_top:bool=_ghost_hoist.top
	var this_floor:=at_top==(level==1)
	if this_floor and not _inside_hoist(player.global_position):
		return false
	if not this_floor and level==0:
		var foot:Vector3=_ghost_hoist.hub.to_local(player.global_position)
		if absf(foot.x)<1.43 and absf(foot.z-HOIST_Z)<1.60:
			return false
	_ghost_hoist.rider=player if this_floor else null
	if this_floor:
		var car:AnimatableBody3D=_ghost_hoist.car
		var at:=car.to_local(player.global_position)
		_ghost_hoist.offset=Vector3(clampf(at.x,-.43,.43),HOIST_SIZE.y*.5+.015,clampf(at.z,-.68,.68))
		player.set_lift_passenger(true)
	_ghost_hoist.elapsed=0.0
	_ghost_hoist.moving=true
	_sync_hoist_gates()
	return true

func _step_hoist(delta:float) -> void:
	if _ghost_hoist.is_empty() or not _ghost_hoist.moving or not is_instance_valid(_ghost_hoist.car):
		return
	var top:float=_ghost_hoist.summit
	var travel:float=maxf(2.0,(top-PAD_TOP)/HOIST_SPEED)
	var duration:=travel+2.0*HOIST_DOOR_TIME
	var elapsed:float=minf(float(_ghost_hoist.elapsed)+delta,duration)
	var t:=smoothstep(0.0,1.0,clampf((elapsed-HOIST_DOOR_TIME)/travel,0.0,1.0))
	var at_top:bool=_ghost_hoist.top
	var car:AnimatableBody3D=_ghost_hoist.car
	var y:=lerpf(top if at_top else PAD_TOP,PAD_TOP if at_top else top,t)-HOIST_SIZE.y*.5
	# Gate locking keeps normal callers outside; additionally pause the
	# swept car if someone falls or spawns in the shaft during a recall.
	var actor:=get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	if not carrying_hoist_rider() and is_instance_valid(actor) and y<car.position.y:
		var foot:Vector3=_ghost_hoist.hub.to_local(actor.global_position)
		if absf(foot.x)<1.29 and absf(foot.z-HOIST_Z)<1.55 and foot.y<car.position.y and foot.y+1.92>=y-HOIST_SIZE.y*.5:
			return
	_ghost_hoist.elapsed=elapsed
	var departure:=1.0-smoothstep(0.0,HOIST_DOOR_TIME,elapsed)
	var arrival:=smoothstep(travel+HOIST_DOOR_TIME,duration,elapsed)
	_pose_hoist_doors(arrival if at_top else departure,departure if at_top else arrival)
	(_ghost_hoist.lever as Node3D).rotation.z=-.68*smoothstep(0.0,HOIST_DOOR_TIME,elapsed)*(1.0-arrival)
	car.position.y=y
	if carrying_hoist_rider():
		var rider:CharacterBody3D=_ghost_hoist.rider
		if rider.lift_passenger and rider.active:
			rider.global_position=car.to_global(_ghost_hoist.offset)
			rider.velocity=Vector3.ZERO
			rider._reset_view_samples()
		else:
			_release_hoist_passenger()
	if elapsed>=duration:
		_ghost_hoist.top=not at_top
		_ghost_hoist_parked_top=not at_top
		_ghost_hoist.moving=false
		_release_hoist_passenger()
		_sync_hoist_gates()

func _release_hoist_passenger() -> void:
	if carrying_hoist_rider():
		var actor:CharacterBody3D=_ghost_hoist.rider
		actor.set_lift_passenger(false)
		_ghost_hoist.rider=null

func _build_terminal(roof:Node3D,id:StringName) -> void:
	var kiosk:=StaticBody3D.new()
	kiosk.name="SummitLinkTerminal"
	kiosk.position=GHOSTLIGHT_TERMINAL_SITE if id==GHOSTLIGHT else TERMINAL_SITE
	kiosk.collision_mask=0
	roof.add_child(kiosk)
	if id==GHOSTLIGHT:
		# A wall mount meets the barrier without obstructing the deck aisle.
		_part(kiosk,"FoundryTerminalWallMount",Vector3(1.04,1.03,.43),Vector3(0,.71,-.592),HOSTILE_IRON)
	else:
		# Ordinary relay displays previously floated above the deck.
		for x:float in [-.57,.57]:
			for z:float in [-.30,.30]:
				_part(kiosk,"AnchoredBoltFoot",Vector3(.20,.13,.18),Vector3(x,.064,z),Color("#6e5351"))
	_part(kiosk,"AnchoredTerminalFoot",Vector3(1.62,.25,1.10),Vector3(0,.125,0),HOSTILE_IRON,true)
	_part(kiosk,"SealedRelayCabinet",Vector3(1.29,1.15,.78),Vector3(0,.81,0),HOSTILE_IRON,true)
	_part(kiosk,"OxideFaceBezel",Vector3(1.28,.55,.18),Vector3(0,1.34,.38),HOSTILE_RUST)
	_part(kiosk,"RecessedTerminalScreen",Vector3(1.11,.51,.040),Vector3(0,1.35,.475),TRACE_TINT)
	_part(kiosk,"RelayHandContact",Vector3(.33,.11,.24),Vector3(.38,.89,.506),HOSTILE_RUST)
	var reader := _part(kiosk,"SecurityCardReader",Vector3(.19,.070,.025),Vector3(.37,1.11,.518),AMBER,false,.6)
	var transmit := _part(kiosk,"RelayTransmitButton",Vector3(.095,.062,.032),Vector3(.37,.965,.56),MINT,false,.5)
	for x:float in [-.50,.50]:
		_part(kiosk,"CabinetReinforcement",Vector3(.115,.43,.035),Vector3(x,.53,.404),Color("#674748"))
	var vents: Array[Transform3D] = []
	for i in 5:
		vents.append(Transform3D(Basis.IDENTITY,Vector3(0,.39+float(i)*.062,.398)))
	_repeat_boxes(kiosk,"CabinetCoolingSlots",Vector3(.52,.021,.018),Color("#15171d"),vents)
	var lever:=_part(kiosk,"RelayHandshakeLever",Vector3(.14,.26,.16),Vector3(-.43,.96,.50),HOSTILE_IRON,false)
	var status:=Label3D.new()
	status.name="TerminalStatus"
	status.position=Vector3(0,1.37,.506)
	status.pixel_size=.0040
	status.font_size=34
	status.outline_size=5
	kiosk.add_child(status)
	var bars:Array[MeshInstance3D]=[]
	for i in TERMINAL_SEGMENTS:
		bars.append(_part(kiosk,"HandshakeCell",Vector3(.105,.047,.025),
			Vector3((float(i)-3.5)*.131,1.205,.503),TRACE_TINT,false))
	_terminals[id]={"site":kiosk,"status":status,"bars":bars,"lever":lever,"reader":reader,"transmit":transmit}

func _terminal_near(at:Vector3) -> StringName:
	for id:StringName in _terminals:
		var kiosk:Node3D=_terminals[id].site
		var p:=kiosk.to_local(at)
		if absf(p.x)<1.42 and absf(p.y)<.44 and p.z>.51 and p.z<2.65:
			return id
	return &""

func _card_near(at:Vector3) -> StringName:
	if _world.command_arena_active():
		return &""
	for id:StringName in _card_nodes:
		var card:=_card_nodes[id] as Node3D
		if at.distance_squared_to(card.global_position)<2.25:
			return id
	return &""

func _refresh_card(id:StringName,source := Vector3.INF) -> void:
	if _card_nodes.has(id) and not _dropped_cards.has(id):
		(_card_nodes[id] as Node3D).queue_free()
		_card_nodes.erase(id)
	if not _dropped_cards.has(id):
		return
	if not _card_nodes.has(id):
		var card:=Node3D.new()
		card.name="DroppedSecurityKeycard"
		(_roofs[id] as Node3D).add_child(card)
		_card_nodes[id]=card
		var visual := Node3D.new()
		visual.name="KeycardVisual"
		card.add_child(visual)
		_part(visual,"Card",Vector3(.31,.035,.19),Vector3(0,-.066,0),Color("#dbab58"))
		_part(visual,"ContactStripe",Vector3(.066,.004,.15),Vector3(.071,-.046,0),Color("#282e38"))
		var label:=Label3D.new()
		label.name="CardMarker"
		label.text="SECURITY KEYCARD"
		label.position.y=.66
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size=28
		label.pixel_size=.0045
		label.outline_size=6
		label.modulate=AMBER
		card.add_child(label)
		if source.is_finite():
			_animate_keycard_drop(visual,label,source-(_dropped_cards[id] as Vector3))
	(_card_nodes[id] as Node3D).position=_dropped_cards[id]


func _animate_keycard_drop(visual: Node3D, label: Label3D, start: Vector3) -> void:
	# Only the visible prop tumbles. The protected pickup and saved location
	# stay put, and reloading or streaming in never replays a defeated guard.
	visual.position=start
	label.hide()
	var flight:=visual.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	flight.tween_method(func(p:float) -> void:
		visual.position=start.lerp(Vector3.ZERO,p)+Vector3.UP*(.40*sin(PI*p))
		visual.rotation=Vector3(TAU*p,TAU*p,-.26*sin(PI*p)),
		0.0,1.0,clampf(.32+start.length()*.042,.36,.65))
	flight.tween_callback(label.show)

func terminal_prompt(at:Vector3) -> String:
	if _card_near(at)!=&"":
		return "Pick up security keycard"
	var id:=_terminal_near(at)
	if id==&"":
		return ""
	if _hacking==id:
		if _terminal_waiting():
			return TERMINAL_ACTIONS[_hack_gate]
		return "Linking relay  %d%%"%mini(99,roundi(_hack_elapsed/TERMINAL_SECONDS*100))
	if _unlocked.has(id):
		return "Relay online"
	if not _defeated_pending.has(id) or _world.command_arena_active():
		return "Terminal locked / defeat the commander"
	return "Retrieve the security keycard" if _dropped_cards.has(id) else "Swipe security keycard"

func start_terminal(player:CharacterBody3D) -> bool:
	if not is_instance_valid(player) or not player.active or player.health<=0.0 or not player.is_on_floor() or player.motorcycle_active or _world.command_arena_active():
		return false
	var card_id:=_card_near(player.global_position)
	if card_id!=&"":
		_dropped_cards.erase(card_id)
		_refresh_light(card_id)
		security_card_collected.emit(card_id)
		return true
	var id:=_terminal_near(player.global_position)
	if id==&"" or _unlocked.has(id) or not _defeated_pending.has(id) or _dropped_cards.has(id):
		return false
	if _hacking==id:
		if _terminal_waiting():
			_show_relay_hand(player,RelayHand.Action.TUNE if _hack_gate==0 else RelayHand.Action.TRANSMIT)
			_hack_gate+=1
			_refresh_terminal(id)
		return true
	_hacking=id
	_hack_elapsed=0.0
	_hack_gate=0
	_refresh_terminal(id)
	_show_relay_hand(player,RelayHand.Action.SWIPE)
	return true

func _show_relay_hand(player:CharacterBody3D,action:RelayHand.Action) -> void:
	if not is_instance_valid(player.camera):
		return
	if not is_instance_valid(_relay_hand) or _relay_hand.get_parent()!=player.camera:
		if is_instance_valid(_relay_hand):
			_relay_hand.queue_free()
		_relay_hand=RelayHand.new()
		_relay_hand.name="RelayActionHand"
		player.camera.add_child(_relay_hand)
	var terminal: Dictionary = _terminals.get(_hacking,{})
	var control_key: String = ["reader","lever","transmit"][action]
	_relay_hand.cue(player,action,terminal.get(control_key))

func _cancel_terminal() -> void:
	var old:=_hacking
	_hacking=&""
	_hack_elapsed=0.0
	_hack_gate=0
	if old!=&"":
		if is_instance_valid(_relay_hand):
			_relay_hand.clear()
		_refresh_terminal(old)

func _terminal_waiting() -> bool:
	return _hack_gate<TERMINAL_GATES.size() and _hack_elapsed>=float(TERMINAL_GATES[_hack_gate])

func _tick_terminal(delta:float,player:CharacterBody3D) -> void:
	if _hacking==&"":
		return
	if not player.active or player.health<=0.0 or player.motorcycle_active or player.lift_passenger or _terminal_near(player.global_position)!=_hacking:
		_cancel_terminal()
		return
	if _terminal_waiting():
		return
	var ceiling := float(TERMINAL_GATES[_hack_gate]) if _hack_gate<TERMINAL_GATES.size() else TERMINAL_SECONDS
	_hack_elapsed=minf(_hack_elapsed+delta,ceiling)
	if _hack_elapsed<TERMINAL_SECONDS:
		_refresh_terminal(_hacking)
		return
	var id:=_hacking
	_hacking=&""
	_hack_elapsed=0.0
	_hack_gate=0
	_defeated_pending.erase(id)
	_unlocked[id]=true
	if is_instance_valid(_relay_hand):
		_relay_hand.finish()
	_refresh_light(id)
	unlocked.emit(id)

func _refresh_terminal(id:StringName) -> void:
	if not _terminals.has(id):
		return
	var terminal:Dictionary=_terminals[id]
	var linked:=_unlocked.has(id)
	var running:=_hacking==id
	var ready:=_defeated_pending.has(id)
	var tint:=MINT if linked else (AMBER if ready else Color("#e26546"))
	var status:Label3D=terminal.status
	var next:="LINKED" if linked else ("VERIFYING LINK" if running else (("CARD REQUIRED" if _dropped_cards.has(id) else "SWIPE CARD") if ready else "GUARD LOCK"))
	var waiting := running and _terminal_waiting()
	if waiting:
		next = TERMINAL_SCREEN_ACTIONS[_hack_gate]
	if status.text!=next:
		status.text=next
		status.modulate=tint
		# The two long actions use the screen space above the progress
		# cells rather than squeezing the whole command into one row.
		status.position.y = 1.415 if waiting else 1.37
		status.line_spacing = -3.0 if waiting else 0.0
		SignFit.fit(status,TERMINAL_SCREEN_STACK if waiting else TERMINAL_SCREEN_SINGLE)
	var amount:=1.0 if linked else (_hack_elapsed/TERMINAL_SECONDS if running else 0.0)
	var lever:MeshInstance3D=terminal.lever
	lever.rotation.x=-.64*smoothstep(0.0,.17,amount)*(1.0-smoothstep(.83,1.0,amount))
	var bars:Array[MeshInstance3D]=terminal.bars
	var filled:=floori(amount*TERMINAL_SEGMENTS+.0001)
	for i in bars.size():
		var paint:=tint if i<filled else Color("#354449")
		var mesh:=_mesh(Vector3(.105,.047,.025),paint,.68 if i<filled else 0.0)
		if bars[i].mesh!=mesh:
			bars[i].mesh=mesh

func _refresh_light(id: StringName,card_source := Vector3.INF) -> void:
	var hub: StaticBody3D = _live[id]
	var lit := _unlocked.has(id)
	var challenge := hub.get_node("SummitChallenge") as Label3D
	challenge.text = "RELAY ONLINE" if lit else (("KEYCARD DROPPED" if _dropped_cards.has(id) else "TERMINAL READY") if _defeated_pending.has(id) else "◆  SUMMIT ARENA")
	_refresh_card(id,card_source)
	SignFit.fit(challenge,SUMMIT_SIGN_AREA)
	_refresh_terminal(id)
	var tint := MINT if lit else HOSTILE_RED
	for mesh:Node in hub.find_children("WarningIndicator*","MeshInstance3D",false,false):
		(mesh as MeshInstance3D).mesh = _mesh(Vector3(.40,.09,.040),tint,1.25)
	for warning:Node in hub.find_children("PerimeterWarning*","Label3D",false,false):
		var label:=warning as Label3D
		label.text = "LINKED" if lit else "GUARD\nPERIMETER"
		label.modulate = MINT if lit else Color("#f4be8d")
		SignFit.fit(label,Vector2(.46,.56))
	var top := hub.get_node("BeaconLens") as MeshInstance3D
	top.mesh = _mesh(Vector3(2.46,.69,1.28),tint,1.65)
	if id==GHOSTLIGHT:
		return
	var plate := hub.get_node("ConsoleLamp") as MeshInstance3D
	plate.mesh = _mesh(Vector3(1.31,.073,.43),tint,.8)
	var sign := hub.get_node("RelaySign") as Label3D
	sign.text = "%s  /  %02d FLOORS\n%s"%[get_title(id),_items[id].floors,"RELAY ONLINE" if lit else "BOSS AT SUMMIT: CLIMB LADDER"]
	sign.modulate = Color("#b3fff2") if lit else Color("#ffce9c")
	SignFit.fit(sign,RELAY_SIGN_AREA)
