extends Node3D
## Stream small, reproducible habitat groups without touching the enemy roster.
signal wildlife_defeated(id: StringName)

const Terrain := preload("res://scripts/open_world.gd")
const Species := preload("res://scripts/basin_fauna_species.gd")
const Wildlife := preload("res://scripts/basin_fauna_actor.gd")
# Emberback / territorial, Glasshorn / defensive, Lumawing / passive.
# Mixtures weight each habitat, not an intrusive boss-spawn schedule.
const BIOME_SPECIES := [[0,2,2],[1,1,2],[2,1,2],[1,0,1],[0,0,1],[1,2,1]]
const SPAWN_DISTANCE := 118.0
const RELEASE_DISTANCE := 157.0
const QUIET_DISTANCE := 13.5
const LIVE_LIMIT := 24
const CORPSE_HEADROOM := 4
const NEW_SPECIES_BUILDS_PER_TICK := 1
const TICK := 0.27

var _world: Node3D
var _player: Node3D
var _waypoints: Node3D
var _live: Dictionary = {}
var _defeated: Dictionary = {}
var _downed_order: Array[StringName] = []
var _sites: Dictionary = {}
var _waypoint_map: Array[Vector2] = []
var _probe_shape: SphereShape3D = SphereShape3D.new()
var _terrain_rejections: Dictionary = {}
var _clock := 0.05
var habitat_paused := false

func setup(world: Node3D,player: Node3D,waypoint_towers: Node3D) -> void:
	_world = world
	_player = player
	_waypoints = waypoint_towers
	_probe_shape.radius = .63
	_waypoint_map.clear()
	if is_instance_valid(_waypoints) and _waypoints.has_method(&"records"):
		for tower: Dictionary in _waypoints.records():
			_waypoint_map.append(tower.map)
	name = "BasinWildlife"

func defeated_ids() -> Array[StringName]:
	var rows: Array[StringName] = []
	for id: StringName in _defeated:
		rows.append(id)
	rows.sort()
	return rows

func set_defeated(ids: Array) -> void:
	_defeated.clear()
	for item: Variant in ids:
		if not (item is String or item is StringName):
			continue
		var label := String(item)
		if not label.begins_with("fauna_") or label.length()>28:
			continue
		var parts := label.split("_",false)
		if parts.size()!=4 or not parts[1].is_valid_int() or not parts[2].is_valid_int() or not parts[3].is_valid_int():
			continue
		var cell := Vector2i(int(parts[1]),int(parts[2]))
		var slot := int(parts[3])
		# A shared save must retain Windows-frontier defeats even if it is
		# opened in the compact layout. The authored grid remains bounded.
		var lo := -Terrain.EXTENSION_CELLS
		var hi := Terrain.CELLS+Terrain.EXTENSION_CELLS
		if cell.x<lo or cell.x>=hi or cell.y<lo or cell.y>=hi or slot<0 or slot>=12:
			continue
		if label!="fauna_%02d_%02d_%02d"%[cell.x,cell.y,slot]:
			continue
		_defeated[StringName(label)] = true
	for id: StringName in _live.keys():
		if _defeated.has(id):
			_retire(id)

func _remember_defeat(id: StringName) -> void:
	if _defeated.has(id):
		return
	_defeated[id]=true
	_downed_order.append(id)
	if _downed_order.size()>CORPSE_HEADROOM:
		var oldest: StringName = _downed_order.pop_front()
		if _live.has(oldest):
			_retire(oldest)
	wildlife_defeated.emit(id)

func set_habitat_paused(value: bool) -> void:
	if habitat_paused==value:
		return
	habitat_paused = value
	set_physics_process(not value)
	for actor: Node3D in _live.values():
		if is_instance_valid(actor):
			actor.set_habitat_paused(value)

func _physics_process(delta: float) -> void:
	_clock -= delta
	if _clock>0.0 or not is_instance_valid(_player):
		return
	_clock = TICK
	update_view(_player.global_position)

func update_view(at: Vector3) -> void:
	if habitat_paused or not is_instance_valid(_world) or not is_instance_valid(_player) or not at.is_finite():
		return
	var locals: Vector3 = _world.to_local(at)
	var place := Vector2(locals.x,Terrain.NORTH-locals.z)
	var center: Vector2i = _world._cell(place)
	var nearby := 0
	for id: StringName in _live.keys():
		var actor: Node3D = _live[id]
		if not is_instance_valid(actor):
			_live.erase(id)
			_downed_order.erase(id)
			continue
		var lost := at.distance_squared_to(actor.global_position)>RELEASE_DISTANCE*RELEASE_DISTANCE
		if lost or (_defeated.has(id) and (not actor.visible or _live.size()>LIVE_LIMIT+CORPSE_HEADROOM)):
			_retire(id)
		elif not _defeated.has(id):
			nearby += 1
	for key: Vector2i in _sites.keys():
		var distance := (key-center).abs()
		if maxi(distance.x,distance.y)>2:
			_sites.erase(key)
			_terrain_rejections.erase(key)
	if nearby>=LIVE_LIMIT or not _world.contains_position(locals):
		return
	if _world.fort_index_at(place)>=0 or place.distance_squared_to(Terrain.HUB_MAP)<165.0*165.0:
		return
	var contenders: Array[Dictionary] = []
	for x in range(-1,2):
		for y in range(-1,2):
			var key := center+Vector2i(x,y)
			if not _world.colliders.has(key):
				continue
			if not _sites.has(key):
				_sites[key]=_plan_tile(key)
				_terrain_rejections[key]={}
			for row: Dictionary in _sites[key]:
				if _live.has(row.id) or _defeated.has(row.id) or _terrain_rejections[key].has(row.id):
					continue
				var dist := place.distance_squared_to(row.map)
				if dist>SPAWN_DISTANCE*SPAWN_DISTANCE or dist<QUIET_DISTANCE*QUIET_DISTANCE:
					continue
				var actual: Vector3 = _world.to_global(Vector3(row.map.x,row.height,Terrain.NORTH-row.map.y))
				if absf(at.y-actual.y)>33.0:
					continue
				contenders.append({"tile":key,"row":row,"distance":dist,"at":actual})
	contenders.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a.distance)<float(b.distance))
	var room := mini(LIVE_LIMIT-nearby,LIVE_LIMIT+CORPSE_HEADROOM-_live.size())
	var cold_species := 0
	for candidate in contenders:
		if room<=0:
			break
		var position_on_map: Vector3 = candidate.at
		var row: Dictionary = candidate.row
		var cold := int(row.species)>=Species.FIRST and not Wildlife.has_visual_cache(int(row.species))
		if cold and cold_species>=NEW_SPECIES_BUILDS_PER_TICK:
			continue
		if not _straddle_clear(position_on_map):
			_terrain_rejections[candidate.tile][row.id]=true
			continue
		_spawn(row,position_on_map+Vector3.UP*.12)
		cold_species += int(cold)
		room -= 1

func _retire(id: StringName) -> void:
	_downed_order.erase(id)
	var actor: Node3D = _live[id]
	_live.erase(id)
	if is_instance_valid(actor):
		actor.queue_free()

func _excluded(p: Vector2,key: Vector2i) -> bool:
	if p.distance_squared_to(Terrain.HUB_MAP)<192.0*192.0 or _world.fort_index_at(p)>=0 or _world._in_tunnel(p,21.0):
		return true
	if _world._trail_distance(p,key)<13.5:
		return true
	for i in Terrain.POIS.size():
		var point: Vector2 = _world.site_map(i)
		if i in Terrain.FORT_IDS:
			var offset := (p-point).abs()
			if maxf(offset.x,offset.y)<Terrain.FORT_HALF+32.0:
				return true
		elif p.distance_squared_to(point)<62.0*62.0:
			return true
	for feature: Vector2 in _world._route_bins.get(key,[]):
		if p.distance_squared_to(feature)<33.0*33.0:
			return true
	for pos in _waypoint_map:
		if p.distance_squared_to(pos)<26.0*26.0:
			return true
	return false

func _plan_tile(key: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _world._valid_cell(key):
		return out
	var low: Vector2 = _world._origin(key)
	# Keep the original core plan and IDs; deep frontier tiles must use
	# actual terrain extents instead of clipping at the old 40-mile edge.
	var high := Vector2(minf(low.x+Terrain.CELL,Terrain.HALF),minf(low.y+Terrain.CELL,Terrain.SIDE_METERS))
	if not _world._core_key(key):
		high = low+Vector2(_world._cell_extent(key))
	if high.x-low.x<36.0 or high.y-low.y<36.0:
		return out
	var r := RandomNumberGenerator.new()
	r.seed = 293834 + key.x*91327 + key.y*32231
	for group in 2:
		var center := low.lerp(high,0.35 if group==0 else 0.67) + Vector2(r.randf_range(-21.0,21.0),r.randf_range(-21.0,21.0))
		center = center.clamp(low+Vector2.ONE*19.0,high-Vector2.ONE*19.0)
		var biome: int = _world.biome_at(center)
		var species_choices: Array = BIOME_SPECIES[biome]
		var species := int(species_choices[r.randi_range(0,species_choices.size()-1)])
		# Independent roll leaves all legacy site coordinates, group size,
		# save IDs and seed consumption unchanged when new species enter the pool.
		var adaptation := RandomNumberGenerator.new()
		adaptation.seed = key.x*84499 + key.y*21701 + group*47743 + 73007
		if adaptation.randf()<.69:
			var native: Array = Species.BIOMES[biome]
			species = int(native[adaptation.randi_range(0,native.size()-1)])
		var pivot_angle := r.randf_range(0,TAU)
		for member in r.randi_range(2,4):
			for attempt in 3:
				var radius := 5.2+float(attempt)*3.4
				var turn := pivot_angle+member*1.61+attempt*.67
				var p := center+Vector2(cos(turn),sin(turn))*radius
				if _excluded(p,key):
					continue
				var height: float = _world._rendered_height(p)
				if height<Terrain.WATER_LEVEL+1.3:
					continue
				var clear := true
				for v: Vector2 in [Vector2(1.25,0),Vector2(-1.25,0),Vector2(0,1.25),Vector2(0,-1.25)]:
					if absf(float(_world._rendered_height(p+v))-height)>0.58:
						clear = false
				for row in out:
					var q: Vector2 = row.map
					if q.distance_squared_to(p)<3.6*3.6:
						clear = false
				if clear:
					out.append({"id":StringName("fauna_%02d_%02d_%02d"%[key.x,key.y,group*6+member]),"species":species,"map":p,"height":height})
					break
	# A timid Lumawing group off the northern Meridian trail introduces
	# wildlife quickly without interrupting the base or its defenses.
	var nursery := [Vector2(50,188),Vector2(62,188),Vector2(50,201)]
	for i in nursery.size():
		var p: Vector2 = Terrain.HUB_MAP+nursery[i]
		if _world._cell(p)!=key or _excluded(p,key):
			continue
		var height: float = _world._rendered_height(p)
		if height>=Terrain.WATER_LEVEL+1.3:
			var slot: int = [4,5,10][i]
			out.append({"id":StringName("fauna_%02d_%02d_%02d"%[key.x,key.y,slot]),"species":2,"map":p,"height":height})
	return out

func _straddle_clear(at: Vector3) -> bool:
	var state := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe_shape
	query.collision_mask = 1
	query.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*.77)
	if not state.intersect_shape(query,1).is_empty():
		return false
	var ground := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.62,at-Vector3.UP*.64,1)
	var hit := state.intersect_ray(ground)
	return not hit.is_empty() and absf(Vector3(hit.position).y-at.y)<.39 and Vector3(hit.normal).y>.69

func _spawn(row: Dictionary,at: Vector3) -> void:
	var critter := Wildlife.new()
	var id: StringName = row.id
	critter.name = "BasinCritter_"+String(id)
	critter.set_meta(&"habitat_id",id)
	critter.configure(row.species,at,_player)
	critter.set_habitat_paused(habitat_paused)
	add_child(critter)
	critter.global_position = at
	critter.defeated.connect(_remember_defeat.bind(id),CONNECT_ONE_SHOT)
	critter.disturbed.connect(_share_disturbance.bind(critter,id))
	_live[id] = critter

func _herd_key(id: StringName) -> String:
	var parts := String(id).split("_",false)
	if parts.size()!=4 or not parts[3].is_valid_int():
		return ""
	return "%s_%s_%d"%[parts[1],parts[2],floori(float(parts[3].to_int())/6.0)]

func _share_disturbance(point: Vector3, _hit: bool, source: Node3D, id: StringName) -> void:
	if habitat_paused or not is_instance_valid(source):
		return
	var herd := _herd_key(id)
	if herd.is_empty():
		return
	for other_id: StringName in _live:
		if other_id==id or _herd_key(other_id)!=herd:
			continue
		var other = _live[other_id]
		if is_instance_valid(other) and other.species==source.species and other.global_position.distance_squared_to(source.global_position)<=32.0*32.0:
			other.react_to_disturbance(point,true)

func report_projectile_pass(start: Vector3, finish: Vector3) -> void:
	if habitat_paused or _live.is_empty() or not start.is_finite() or not finish.is_finite():
		return
	var ray := finish-start
	var length_sq := ray.length_squared()
	if length_sq<0.01:
		return
	var state := get_world_3d().direct_space_state
	for other: Node3D in _live.values():
		if not is_instance_valid(other) or not other.enabled:
			continue
		var ear: Vector3 = other.aim_point()
		var cue := start+ray*clampf((ear-start).dot(ray)/length_sq,0.,1.)
		if ear.distance_squared_to(cue)>4.2*4.2:
			continue
		var query := PhysicsRayQueryParameters3D.create(ear,cue,1,[other.get_rid(),_player.get_rid()])
		if state.intersect_ray(query).is_empty():
			other.react_to_disturbance(cue,false)
