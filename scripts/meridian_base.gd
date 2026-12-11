extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")
const PartyPalette := preload("res://scripts/party_palette.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
## Meridian's airborne dispatch station. All station elements share the Basin
## ground datum; the ramp has a continuous walkable surface from deck to plaza.
const Chamfer := preload("res://scripts/field_chamfer.gd")
const NEW_HUB := preload("res://scenes/meridian_twin_keels.tscn")
var _new_hub: Node3D
const RIDGE_CLEARANCE_RISE := 23.0
const NEW_HUB_OFFSET := Vector3(-91.0,RIDGE_CLEARANCE_RISE-3.2,-86.0)
const Skyway := preload("res://scripts/meridian_racetrack.gd")
const MuseumLayout := preload("res://scripts/meridian_museum.gd")
const LayoutLinks := preload("res://scripts/meridian_layout_links.gd")
var _layout_links: Node3D
const TwinBridge := preload("res://scripts/meridian_twin_skybridge.gd")
const Quarters := preload("res://scripts/meridian_quarters.gd")
const CarrierHull := preload("res://scripts/meridian_carrier_hull.gd")
const ROOM_LOOK = preload("res://scripts/meridian_look.gd")
const MAHOGANY := preload("res://shaders/meridian_mahogany.gdshader")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const SPAWN_OFFSET := Vector3(0.0,7.85+RIDGE_CLEARANCE_RISE,-17.0)
# Keep the landing on the existing plaza datum; raise the carrier, not the Basin.
const FLIGHT_RISE := 3.2
const LEGACY_RAMP_FOOT := Vector3(0.0,0.0,54.0)
const RAMP_FOOT := Vector3(0.0,-FLIGHT_RISE,65.0)
const RAMP_APRON_END := 69.0
const CHECKPOINT_EPOCH := 2
const RAMP_TOP := Vector3(0.0,7.8+RIDGE_CLEARANCE_RISE,10.0)
const RAMP_WIDTH := 11.0
const NORTH_RAMP_ENTRY := Vector3(21.33,6.0,33.0)
const NORTH_RAMP_ATRIUM := Vector3(21.33,9.0,20.30)
const DECK_TOP := 9.0
const ATRIUM_GLASS_TINT := Color("#96dce732")
const ATRIUM_DECK_HALF_X := 27.05
# The inset walking finish runs over the connector joint and ends on
# the far-room threshold rather than shedding its edge underfoot.
const SIDE_WALK_EDGES := Vector2(33.50,33.19)
const ATRIUM_BACK_WALL_Z := -19.95
# The two stacked window rails overlap by 3 cm instead of exposing a
# 6 cm line of sky at the 13.085 m mid-panel seam.
const ATRIUM_FRAME_RAIL_HEIGHT := .76
const ATRIUM_ROOF_Y := 19.26
const ATRIUM_ROOF_THICKNESS := 0.57
const ATRIUM_CEILING := ATRIUM_ROOF_Y-ATRIUM_ROOF_THICKNESS*.5
const CANOPY_LIP_Y := 16.13
const CANOPY_DIFFUSER_Y := 16.213
const FLOOR_GUIDE_LIP_Y := 9.042
const FLOOR_GUIDE_LENS_Y := 9.017
const RampSentinel := preload("res://scripts/ramp_sentinel.gd")
const ArsenalModels := preload("res://scripts/arsenal_models.gd")
const SENTRY_UPDATE_SECONDS := .067
const SENTRY_PULSE_SECONDS := .48
const SENTRY_PULSE_DAMAGE := 14.0
const SENTRY_SWIVEL_RATE := TAU*1.55
const SENTRY_PITCH_RATE := TAU*1.15
const BLUE := Color("#67ddd8")
const AMBER := Color("#ffb55e")
const INK := Color("#b5f4e8")

var _materials: Dictionary = {}
var _box_cache: Dictionary = {}
var _round_cache: Dictionary = {}
var _body: StaticBody3D
var _enemy_provider: Callable
var _turrets: Array[Dictionary] = []
var _active := false
var _time := 0.0
var _sentry_party_active:=false
var _salute_previous_age := -1.0
var _salute_number := 0
var _salute_skip_streak := 0
var _salute_selected := false
var _pulse_elapsed := 0.0
var _signal_mesh: BoxMesh
var _built := false
var _assembling := false
var _wing_lift_built := false
var _atrium_night_lights: Array[OmniLight3D] = []
var _atrium_day_colors := PackedColorArray()
var _atrium_day_energies := PackedFloat32Array()
var _atrium_steel_materials: Array[ShaderMaterial] = []

var _racetrack: Node3D
var _quarters: Node3D
var _twin_bridge: Node3D

func build(enemy_provider: Callable,stage_ship := false) -> void:
	if _built or _assembling:
		return
	_assembling = true
	_enemy_provider = enemy_provider
	_set_materials()
	_body = StaticBody3D.new()
	_body.name = "HoverStationCollision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_new_hub = NEW_HUB.instantiate()
	_new_hub.position = NEW_HUB_OFFSET
	_new_hub.arrival_drop = RIDGE_CLEARANCE_RISE
	_new_hub.defer_assembly = stage_ship
	add_child(_new_hub)
	if stage_ship:
		await get_tree().process_frame
		await _new_hub.assemble(true)
		await get_tree().process_frame
	_racetrack = _new_hub
	_quarters = Quarters.new()
	# Keep movable furniture, inventory and interactions, but none of the old
	# architectural shell, link corridors, track roof, or structural collision.
	_quarters.position = Vector3(-1.2,RIDGE_CLEARANCE_RISE-1.2,-18.0)
	add_child(_quarters)
	if stage_ship:
		await _quarters.build(_materials[&"atrium_carbon"],_materials[&"atrium_cobalt"],true,true)
		await get_tree().process_frame
	else:
		_quarters.build(_materials[&"atrium_carbon"],_materials[&"atrium_cobalt"],true)
	# Follow the actual angled starboard window rather than a retired
	# straight-wall coordinate; the original reflection resources are reused.
	for pane in _new_hub.get_node("StarboardArrival").find_children("HubGlazedWing*","MeshInstance3D",false,false):
		var window := pane as MeshInstance3D
		if window.position.x>91.0:
			_quarters.fit_mirrors_to_glazing(window)
			break
	_atrium_steel_materials.append_array(_new_hub.use_game_materials(_materials))
	_bind_rebuilt_material_envelopes()
	_new_hub.set_cabin_night(0.0)
	_new_hub.build_track_targets(Skyway.Dummy)
	var sentry_artist := ArsenalModels.new()
	_build_guard(1.0,sentry_artist)
	_build_guard(-1.0,sentry_artist)
	_flush_boxes()
	_built = true
	_assembling = false

func new_hub_zone(world_position: Vector3) -> StringName:
	return _new_hub.layout_zone(world_position) if is_instance_valid(_new_hub) else &"outside"

func new_hub_anchor(anchor: StringName) -> Vector3:
	return _new_hub.service_anchor(anchor) if is_instance_valid(_new_hub) else Vector3.INF

func layout_link_zone(world_position: Vector3) -> int:
	return 0 if new_hub_zone(world_position)==&"skybridge" else -1

func set_earned_gear_on_display(rewards: Dictionary) -> void:
	if is_instance_valid(_quarters):
		_quarters.sync_rewards(rewards)

# The old glass is separate from the live twin-keel window finishes.
# The live low-tint material is always transparent and stays weatherable.
func update_exterior_glazing(world_eye: Vector3) -> void:
	if not world_eye.is_finite() or not _built:
		return
	var at := to_local(world_eye)
	var inside := absf(at.x)<27.35 and absf(at.z)<20.30 and at.y>8.9 and at.y<ATRIUM_CEILING
	var glass := _materials[&"glass"] as StandardMaterial3D
	var mode := BaseMaterial3D.TRANSPARENCY_ALPHA if inside else BaseMaterial3D.TRANSPARENCY_DISABLED
	if glass.transparency!=mode:
		glass.transparency=mode

func racetrack_lift_prompt(world_position: Vector3) -> String:
	return _racetrack.prompt(world_position) if is_instance_valid(_racetrack) else ""

func call_racetrack_lift(player: CharacterBody3D) -> bool:
	if not is_instance_valid(_racetrack):
		return false
	return _racetrack.start_lift_for_player(player)

func racetrack_lift_in_transit() -> bool:
	return is_instance_valid(_racetrack) and _racetrack.in_transit()

func skyway_view_light_mix(world_position: Vector3) -> float:
	return _racetrack.view_light_mix(world_position) if is_instance_valid(_racetrack) else -1.0

func is_lower_lift_at(world_position: Vector3) -> bool:
	return is_instance_valid(_new_hub) and _new_hub.lift_landing(world_position)==0

func is_twin_bridge_at(world_position: Vector3) -> bool:
	return new_hub_zone(world_position)==&"skybridge"

func recover_racetrack_checkpoint(world_position: Vector3) -> Vector3:
	var recovered := world_position
	if is_instance_valid(_racetrack):
		recovered = _racetrack.recover_legacy_checkpoint(recovered)
	if is_instance_valid(_twin_bridge):
		recovered = _twin_bridge.recover_shifted_checkpoint(recovered)
	return recovered

func is_racetrack_at(world_position: Vector3) -> bool:
	return is_instance_valid(_racetrack) and _racetrack.contains_world(world_position)

func racetrack_enemies() -> Array[CharacterBody3D]:
	if not is_instance_valid(_racetrack):
		return []
	_racetrack.ensure_targets()
	return _racetrack.dummies

func reset_racetrack() -> void:
	if is_instance_valid(_racetrack):
		_racetrack.reset_targets()

func set_defense_active(enabled: bool) -> void:
	_active = enabled
	if not _active:
		for turret: Dictionary in _turrets:
			turret["beam"].hide()

func _set_materials() -> void:
	_materials[&"steel"] = ROOM_LOOK.kit("chassis")
	# Satin steel reads under the existing indoor fill without making the
	# atrium a mirror. Keep ceramics on the canopy and ceiling insets.
	var wood := ShaderMaterial.new()
	wood.shader = MAHOGANY
	_materials[&"atrium_mahogany"] = wood
	_materials[&"wall_steel"] = ROOM_LOOK.finish(Color("#a0adb4"),"brushed",.64,.37,.63,.46)
	_materials[&"wall_steel"].set_shader_parameter(&"exposed_bare_metal",true)
	SURFACES.finish(_materials[&"wall_steel"],&"meridian_steel",.73,.56)
	_materials[&"exposed_rail"] = ROOM_LOOK.finish(Color("#aab8bc"),"brushed",.74,.16,.96,.32)
	_materials[&"exposed_support"] = ROOM_LOOK.finish(Color("#8c999d"),"brushed",.64,.245,.92,.31)
	for slot: StringName in [&"exposed_rail",&"exposed_support"]:
		_materials[slot].set_shader_parameter(&"exposed_bare_metal",true)
	_materials[&"deck"] = ROOM_LOOK.kit("deck")
	_materials[&"ramp"] = ROOM_LOOK.kit("ramp")
	_materials[&"tread"] = ROOM_LOOK.kit("tread")
	_materials[&"dark"] = ROOM_LOOK.kit("recess")
	_materials[&"trim"] = ROOM_LOOK.kit("rail")
	_materials[&"porcelain"] = ROOM_LOOK.kit("ceramic")
	_materials[&"cladding"] = ROOM_LOOK.kit("cladding")
	_materials[&"oxide"] = ROOM_LOOK.finish(Color("#b9693c"),"brushed",.66,.55,.16,.29)
	SURFACES.finish(_materials[&"oxide"],&"meridian_oxide",.54,.59)
	_materials[&"atrium_celadon"] = ROOM_LOOK.finish(Color("#9fbbac"),"brushed",.15,.52,.24,.27)
	_materials[&"atrium_resin"] = ROOM_LOOK.finish(Color("#a16a43"),"brushed",.17,.56,.19,.29)
	_materials[&"atrium_bronze"] = ROOM_LOOK.finish(Color("#a1836b"),"brushed",.48,.50,.24,.32)
	SURFACES.finish(_materials[&"atrium_celadon"],&"celadon_enamel_tile",.58,.69)
	SURFACES.finish(_materials[&"atrium_resin"],&"layered_amber_resin",.63,.78)
	SURFACES.finish(_materials[&"atrium_bronze"],&"patinated_bronze",.61,.59)
	_materials[&"bone"] = ROOM_LOOK.kit("ceramic")
	_paint(&"signal", BLUE,0.52,0.04,0.72)
	_paint(&"ramp_signal", BLUE,0.52,0.04,0.72)
	_paint(&"atrium_signal", BLUE,0.52,0.04,0.72)
	_paint(&"amber", AMBER,0.48,0.03,0.75)
	_paint(&"white_lamp",Color("#d9fff5"),0.42,0.01,1.15)
	_paint(&"canopy_lamp",Color("#b4e2e5"),0.60,0.02,0.56)
	_paint(&"violet_lamp",Color("#c79cfe"),0.50,0.04,0.70)
	_paint(&"beam", Color("#9affee"),0.45,0.04,1.28)
	_paint(&"glass", ATRIUM_GLASS_TINT,0.13,0.14)
	_materials[&"glass"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[&"glass"].cull_mode = BaseMaterial3D.CULL_DISABLED
	# Smooth-tapered flame volumes with a shared world-time shader; no particles
	# are created during play and no small objects are updated on individual ticks.
	var flame := Shader.new()
	flame.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
global uniform float crackshot_basin_motion_seconds;
varying float falloff_y;
void vertex(){
	falloff_y = clamp(VERTEX.y + 0.5,0.0,1.0);
	float flutter = 1.0 + 0.055*sin(crackshot_basin_motion_seconds*20.0 + falloff_y*21.0);
	VERTEX.xz *= flutter;
}
void fragment(){
	float pulse = 0.78 + sin(crackshot_basin_motion_seconds*23.0 + falloff_y*33.0)*0.11;
	ALBEDO = mix(vec3(0.12,0.44,0.94),vec3(0.56,1.0,0.93),falloff_y);
	ALPHA = pulse * smoothstep(0.0,0.55,falloff_y) * 0.55;
}
"""
	var glow := ShaderMaterial.new()
	glow.shader = flame
	_materials[&"flame"] = glow
	_materials[&"atrium_gold_trim"] = _materials[&"trim"].duplicate()
	_materials[&"atrium_copper_panels"] = _materials[&"trim"].duplicate()
	# Finishes piggyback the existing role's surface ID and geometry.
	for variant: Array in [
		[&"atrium_adamantine",&"dark"],[&"atrium_brass",&"trim"],
		[&"atrium_cobalt",&"trim"],[&"atrium_palladium",&"porcelain"],
		[&"atrium_bismuth",&"atrium_resin"],[&"atrium_carbon",&"steel"]]:
		_materials[variant[0]] = _materials[variant[1]].duplicate()
	_materials[&"floor_guide_lip"] = _materials[&"exposed_rail"].duplicate()
	_bind_atrium_steel()
	# Alias the current guide materials so the new lenses still follow the
	# same dimming and color curves as the navigation lines.
	_materials[&"floor_guide_cyan"] = _materials[&"atrium_signal"]
	_paint(&"floor_guide_amber",Color("#323b43"),.47,.03,0.75)
	_materials[&"floor_guide_amber"].emission_energy_multiplier = 0.0
	set_atrium_night(0.0)
	_signal_mesh = BoxMesh.new()
	_signal_mesh.material = _materials[&"beam"]

func _bind_atrium_steel() -> void:
	# Instance-local render copies retain collision and sound material IDs.
	for key: StringName in _materials.keys():
		var source: Variant = _materials[key]
		if not source is ShaderMaterial or source.shader!=ROOM_LOOK.FINISH or key==&"ramp":
			continue
		var mat := source.duplicate() as ShaderMaterial
		# Third channel identifies the surface process, never a new alloy.
		var finish := Vector3(.23,.83,1.0) # straight brushed structural panels
		if key in [&"exposed_rail",&"trim",&"atrium_bronze",&"atrium_gold_trim",&"floor_guide_lip"]:
			finish = Vector3(.105,.14,2.0) # buffed metal on contact edges
		elif key in [&"deck",&"tread"]:
			finish = Vector3(.32,.46,3.0) # long machined grain and softer traffic lanes
		elif key in [&"dark",&"oxide",&"atrium_resin"]:
			finish = Vector3(.40,.18,4.0) # micro-peened housings and recesses
		elif key in [&"cladding",&"bone",&"porcelain",&"atrium_celadon"]:
			finish = Vector3(.175,.24,5.0) # crossed-line honed cladding
		mat.set_shader_parameter(&"station_all_steel",true)
		mat.set_shader_parameter(&"station_shared_steel_id",SURFACES.id(&"meridian_steel"))
		mat.set_shader_parameter(&"station_steel_finish",finish)
		mat.set_shader_parameter(&"station_finish_detail",true)
		var treatment := Color(1.0,1.0,1.0,0.0)
		if key in [&"oxide",&"atrium_resin",&"atrium_copper_panels"]:
			treatment = Color(.96,.62,.43,.79)
		elif key in [&"atrium_bronze",&"atrium_gold_trim"]:
			treatment = Color(1.0,.79,.39,.77)
		elif key in [&"wall_steel",&"cladding",&"porcelain",&"exposed_support",&"floor_guide_lip"]:
			treatment = Color(.91,.95,.99,.61)
		var effect := 0
		match key:
			&"atrium_adamantine":
				treatment = Color(.71,.49,.29,.85)
				effect = 1
			&"atrium_brass":
				treatment = Color(.89,.72,.34,.83)
				effect = 2
			&"atrium_cobalt":
				treatment = Color(.32,.52,.90,.88)
				effect = 3
			&"atrium_palladium":
				treatment = Color(.94,.91,.88,.78)
				effect = 4
			&"atrium_bismuth":
				treatment = Color(.56,.84,.87,.82)
				effect = 5
			&"atrium_carbon":
				treatment = Color(.36,.39,.44,.82)
				effect = 6
		mat.set_shader_parameter(&"station_steel_coating",effect)
		mat.set_shader_parameter(&"station_treatment_tint",treatment)
		mat.set_shader_parameter(&"station_meridian_origin",global_position)
		_materials[key] = mat
		_atrium_steel_materials.append(mat)

func _paint(key: StringName, tint: Color, rough: float, metal: float, emission: float = 0.0) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = rough
	material.metallic = metal
	material.emission_enabled = emission > 0.0
	material.emission = tint
	material.emission_energy_multiplier = emission
	_materials[key] = material

func _atrium_key(at: Vector3,color: Color,energy: float,radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = ROOM_LOOK.fixture(color)
	lamp.light_energy = energy
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.14
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 30.0
	lamp.distance_fade_length = 20.0
	_track_atrium_light(lamp)

func _track_atrium_light(lamp: OmniLight3D) -> void:
	_atrium_night_lights.append(lamp)
	_atrium_day_colors.append(lamp.light_color)
	_atrium_day_energies.append(lamp.light_energy)
	add_child(lamp)

func set_atrium_night(amount: float) -> void:
	amount=clampf(amount,0.0,1.0)
	if is_instance_valid(_quarters):
		_quarters.set_night_phase(amount)
	if is_instance_valid(_racetrack):
		_racetrack.set_cabin_night(amount)
	for mat: ShaderMaterial in _atrium_steel_materials:
		mat.set_shader_parameter(&"station_steel_night",amount)
	var amber := Color("#ffad62")
	for i in _atrium_night_lights.size():
		var lamp := _atrium_night_lights[i]
		var day_energy := _atrium_day_energies[i]
		# Horizontal paths retain distinct pools rather than a uniform orange wash.
		var scale_at_night := 0.56 if Vector2(lamp.position.x,lamp.position.z).length_squared()<64.0 else 0.78
		lamp.light_color = _atrium_day_colors[i].lerp(amber,amount)
		lamp.light_energy = lerpf(day_energy,day_energy*scale_at_night,amount)
	var guide_strip: StandardMaterial3D = _materials.get(&"atrium_signal")
	if guide_strip!=null:
		# Recessed floor lenses and architectural strips share this channel.
		# Cross-fade their teal day and warm night lamps without moving them.
		var warm := smoothstep(0.0,1.0,amount)
		var guide_tint := BLUE.lerp(amber,warm)
		guide_strip.albedo_color = guide_tint
		guide_strip.emission = guide_tint
		guide_strip.emission_energy_multiplier = lerpf(.72,.34,warm)
	var ramp_signal: StandardMaterial3D = _materials.get(&"ramp_signal")
	if ramp_signal!=null:
		var ramp_warm := smoothstep(0.0,1.0,amount)
		ramp_signal.albedo_color = BLUE.lerp(amber,ramp_warm)
		ramp_signal.emission = ramp_signal.albedo_color
		ramp_signal.emission_energy_multiplier = lerpf(.72,.42,ramp_warm)
	var floor_amber: StandardMaterial3D = _materials.get(&"floor_guide_amber")
	if floor_amber!=null:
		floor_amber.albedo_color = Color("#323b43").lerp(amber,amount)
		floor_amber.emission = amber
		floor_amber.emission_energy_multiplier = .75*amount
	var architectural_amber: StandardMaterial3D = _materials.get(&"amber")
	if architectural_amber!=null:
		architectural_amber.emission_energy_multiplier = .75*amount
	var diffuser: StandardMaterial3D = _materials.get(&"canopy_lamp")
	if diffuser!=null:
		var tint := Color("#b4e2e5").lerp(amber,amount)
		diffuser.albedo_color = tint
		diffuser.emission = tint
		diffuser.emission_energy_multiplier = lerpf(0.56,0.43,amount)

var _party_materials: Dictionary = {}

func set_radio_lighting(enabled: bool,phase: float,blend:float=1.0,night:float=0.0,red:bool=false,red_mix:float=-1.0,beat:float=1.0) -> void:
	var crossfade:=smoothstep(0.0,1.0,red_mix if red_mix>=0.0 else float(red))
	if is_instance_valid(_quarters):
		_quarters.set_show_light(enabled,phase,blend,night,crossfade,beat)
	if enabled:
		for i in _atrium_night_lights.size():
			_atrium_night_lights[i].light_color=_atrium_day_colors[i].lerp(Color("#ffad62"),night).lerp(PartyPalette.tint(phase+float(i%6)/6.0,.74).lerp(Color("#ff2424"),crossfade),blend)
			var lamp:=_atrium_night_lights[i]
			var day:=_atrium_day_energies[i]
			var night_scale:=.56 if Vector2(lamp.position.x,lamp.position.z).length_squared()<64.0 else .78
			lamp.light_energy=lerpf(day,day*night_scale,night)*beat
		var keys: Array[StringName]=[&"atrium_signal",&"ramp_signal",&"floor_guide_amber",&"amber",&"canopy_lamp"]
		for i in keys.size():
			var mat: StandardMaterial3D=_materials.get(keys[i])
			if mat==null:
				continue
			if not _party_materials.has(mat):
				_party_materials[mat]=[mat.albedo_color,mat.emission]
			var tint:=PartyPalette.tint(phase+float(i%6)/6.0,.85).lerp(Color("#ff2424"),crossfade)
			var amber:=Color("#ffad62")
			var warm:=smoothstep(0.0,1.0,night)
			var normal:Color=[BLUE.lerp(amber,warm),BLUE.lerp(amber,warm),Color("#323b43").lerp(amber,night),_party_materials[mat][0],Color("#b4e2e5").lerp(amber,night)][i]
			var normal_emission:Color=amber if i==2 else (_party_materials[mat][1] if i==3 else normal)
			mat.albedo_color=normal.lerp(tint,blend)
			mat.emission=normal_emission.lerp(tint,blend)
			var ordinary_gain:float=[lerpf(.72,.34,warm),lerpf(.72,.42,warm),.75*night,.75*night,lerpf(.56,.43,night)][i]
			mat.emission_energy_multiplier=lerpf(ordinary_gain,maxf(ordinary_gain,.85),blend)*beat
	elif not _party_materials.is_empty():
		for i in _atrium_night_lights.size():
			var lamp:=_atrium_night_lights[i]
			var day:=_atrium_day_energies[i]
			var night_scale:=.56 if Vector2(lamp.position.x,lamp.position.z).length_squared()<64.0 else .78
			lamp.light_energy=lerpf(day,day*night_scale,night)
		for mat: StandardMaterial3D in _party_materials:
			mat.albedo_color=_party_materials[mat][0]
			mat.emission=_party_materials[mat][1]
		_party_materials.clear()
		set_atrium_night(night)

func _canopy_point(angle: float, edge: Vector2) -> Vector3:
	return Vector3(sin(angle)*(9.3+edge.x),edge.y,cos(angle)*(6.8+edge.x))

func _canopy_ribbon(surface: SurfaceTool,a: float,b: float,inner: Vector2,outer: Vector2) -> void:
	var a0 := _canopy_point(a,inner)
	var a1 := _canopy_point(a,outer)
	var b0 := _canopy_point(b,inner)
	var b1 := _canopy_point(b,outer)
	for point: Vector3 in [a0,a1,b1,a0,b1,b0]:
		surface.add_vertex(point)

func _build_navigation_canopy() -> void:
	# A welded annular profile replaces twelve square bars and their broken
	# corner highlights. Its dark edge, inset diffuser and quiet guide ticks
	# are three readable layers instead of parallel floating neon loops.
	const BAYS := 64
	var profile := PackedVector2Array([
		Vector2(-.52,16.59),Vector2(-.49,16.28),Vector2(-.31,16.13),
		Vector2(.31,16.13),Vector2(.53,16.32),Vector2(.56,16.56),
		Vector2(.34,16.76),Vector2(-.32,16.76),
	])
	var passes: Array[SurfaceTool] = []
	for i in 4:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		passes.append(surface)
	for i in BAYS:
		var a := TAU*float(i)/BAYS
		var b := TAU*float(i+1)/BAYS
		for band in profile.size():
			if band==2:
				continue # The lens is visible through a cut, not a decal.
			var index := 1 if band in [1,3] else 0
			_canopy_ribbon(passes[index],a,b,profile[band],profile[(band+1)%profile.size()])
		var low_left := Vector2(-.245,CANOPY_LIP_Y)
		var low_right := Vector2(.245,CANOPY_LIP_Y)
		var lens_left := Vector2(-.188,CANOPY_DIFFUSER_Y)
		var lens_right := Vector2(.188,CANOPY_DIFFUSER_Y)
		_canopy_ribbon(passes[0],a,b,profile[2],low_left)
		_canopy_ribbon(passes[0],a,b,low_right,profile[3])
		_canopy_ribbon(passes[1],a,b,low_left,lens_left)
		_canopy_ribbon(passes[1],a,b,lens_right,low_right)
		_canopy_ribbon(passes[2],a,b,lens_left,lens_right)
		if i%16 in [0,1,2,3]:
			_canopy_ribbon(passes[3],a,b,Vector2(.227,16.158),Vector2(.201,16.199))
	var labels := ["NavigationCanopyFrame","NavigationCanopyBevel","NavigationCanopyDiffuser","NavigationCanopyGuide"]
	var paints: Array[StringName] = [&"atrium_adamantine",&"atrium_gold_trim",&"canopy_lamp",&"atrium_signal"]
	for i in passes.size():
		var surface := passes[i]
		surface.generate_normals()
		var layer := MeshInstance3D.new()
		layer.name = labels[i]
		layer.mesh = surface.commit()
		layer.material_override = _materials[paints[i]]
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(layer)
	# The raised island gives the atrium a ceiling within the shell. Vary
	# its baffle span with the oval, leaving open pockets behind each piece.
	for z: float in [-4.40,-2.93,-1.47,0.0,1.47,2.93,4.40]:
		var width := 15.4*sqrt(maxf(.0,1.0-pow(z/5.6,2.0)))
		_box(Vector3(0,17.67,z),Vector3(width+.24,.34,.94),&"dark")
		_round(Vector3(0,17.48,z),Vector3(width,.25,.83),&"cladding",.10,false)
		for side: float in [-1.0,1.0]:
			_box(Vector3(side*(width*.5-.64),17.347,z),Vector3(.35,.018,.10),&"porcelain")
	# The four drop arms meet the outer shoulder, not the open center.
	for side: float in [-1.0,1.0]:
		for edge: float in [-1.0,1.0]:
			var from := Vector3(side*7.00,16.72,edge*4.83)
			var to := Vector3(side*7.63,19.05,edge*5.30)
			_shaft(from,to,.16,&"trim")
			_box(to-Vector3.UP*.075,Vector3(.74,.14,.47),&"atrium_bronze")

func _build_atrium_finish() -> void:
	_build_navigation_canopy()
	_atrium_key(Vector3(0,14.5,0),Color("#d7f9ff"),1.32,19)
	_atrium_key(Vector3(11.6,13.2,0),Color("#ffc285"),0.82,15.6)
	_atrium_key(Vector3(-11.6,13.2,0),Color("#9bdae7"),0.88,15.6)
	_atrium_key(Vector3(0,13.1,-13.15),Color("#caa9ff"),0.75,12.2)
	_atrium_key(Vector3(0,13.8,13.25),Color("#ffe0a8"),0.83,13.4)
	for s: float in [-1.0,1.0]:
		var z := s*18.80
		var guide: StringName = &"amber" if s>0.0 else &"violet_lamp"
		for u: float in [-1.0,1.0]:
			# Fit the upright core and brass faces without filling the recessed
			# light channel or pushing collision into the two travel lanes.
			_box(Vector3(u*5.03,13.64,z+s*.075),Vector3(.41,8.83,.57),&"dark",true)
			for side: float in [-1.0,1.0]:
				_box(Vector3(u*5.03+side*.127,13.64,z-s*.285),Vector3(.156,8.83,.15),&"atrium_brass",true)
			# Inlay on the outer brass flank, clear of the navigation lens.
			# No walking surface or door width changes.
			_box(Vector3(u*5.157,12.66,z-s*.363),Vector3(.105,6.45,.042),&"atrium_mahogany")
			_box(Vector3(u*5.03,13.64,z-s*.258),Vector3(.076,7.67,.038),guide)
			_box(Vector3(u*5.03,16.0,z),Vector3(0.65,0.21,0.90),&"atrium_palladium")
		_box(Vector3(0,15.43,z+s*0.86),Vector3(9.65,1.57,.22),&"dark")
		_box(Vector3(0,14.70,z+s*0.72),Vector3(9.23,0.045,0.08),guide)
		# Details on tall side tables and behind the lower view rails.
		for i in 6:
			var x := s*(7.9+float(i)*2.67)
			for half: float in [-1.0,1.0]:
				if half<0.0 and (absf(x-Skyway.LOWER.x)<4.0 or absf(absf(x)-8.46)<3.0):
					continue # Keep the lower lift and open museum approaches clear.
				_box(Vector3(x,9.41,half*17.63),Vector3(2.53,0.69,0.43),&"dark",true)
				_box(Vector3(x,9.78,half*17.63),Vector3(2.47,0.08,0.52),&"atrium_mahogany")
				for j in 4:
					_box(Vector3(x+(j-1.5)*0.42,9.47,half*17.38),Vector3(0.25,0.083,0.035),&"amber" if i%3==0 else &"atrium_signal")
		for n in 7:
			var b := s*(10.6+float(n)*2.14)
			for t: float in [-1.0,1.0]:
				if t<0.0 and absf(b-Skyway.LOWER.x)<3.48:
					continue
				_box(Vector3(b,9.43,t*19.64),Vector3(1.74,0.498,0.18),&"atrium_bismuth" if n%3==1 else &"atrium_resin")
				_box(Vector3(b,9.66,t*19.52),Vector3(1.55,0.042,0.110),&"atrium_signal")
		# Truss framing merges the heavy modules into one visually continuous hull.
		for z_offset: float in [-9.0,9.0]:
			_shaft(Vector3(s*7.2,6.47,z_offset),Vector3(s*24.6,7.84,z_offset*1.52),0.39,&"steel")
			_shaft(Vector3(s*7.2,6.49,z_offset-0.2),Vector3(s*24.6,7.86,z_offset*1.52-0.2),0.068,&"amber")

	# Side portal liners sit on the atrium face of the existing steel
	# stakes; they never bridge into the training-room openings.
	for x_side: float in [-1.0,1.0]:
		for z_side: float in [-1.0,1.0]:
			_box(Vector3(x_side*26.534,12.39,z_side*6.85),
				Vector3(.052,6.32,.245),&"atrium_mahogany")

func floor_guide_material(key: StringName) -> Material:
	# Adjacent room batches borrow the actual Atrium channels, so a
	# junction can never drift to a different daylight or midnight tint.
	return _materials[key]

func side_portal_deck_material() -> Material:
	return _materials[&"deck"]

func side_portal_tread_material() -> Material:
	return _materials[&"tread"]

func _build_floor_lights() -> void:
	# The unbroken load-bearing deck remains below this split visual veneer.
	# The cross-shaped walking surface leaves a real slot between its edges.
	_box(Vector3(0,9.025,0),Vector3(8.76,.029,9.00),&"tread")
	for side: float in [-1.0,1.0]:
		# Local +X opens west after the station's 180-degree placement turn.
		var edge_x := SIDE_WALK_EDGES.x if side>0.0 else SIDE_WALK_EDGES.y
		_box(Vector3(side*(edge_x+4.50)*.5,9.025,0),Vector3(edge_x-4.50,.029,9.00),&"tread")
		_box(Vector3(0,9.025,side*12.081),Vector3(8.76,.029,14.838),&"tread")
		# The warmer transverse line continues all the way across the junction.
		for edge: float in [-1.0,1.0]:
			_box(Vector3(0,FLOOR_GUIDE_LIP_Y-.010,side*4.60+edge*.071),Vector3(53.0,.020,.035),&"floor_guide_lip")
		_box(Vector3(0,FLOOR_GUIDE_LENS_Y,side*4.60),Vector3(53.0,.010,.097),&"floor_guide_amber")
		for run: Vector2 in [Vector2(-19.8,-4.694),Vector2(-4.507,4.507),Vector2(4.694,19.8)]:
			var midpoint := (run.x+run.y)*.5
			var span := run.y-run.x
			for edge: float in [-1.0,1.0]:
				_box(Vector3(side*4.44+edge*.072,FLOOR_GUIDE_LIP_Y-.010,midpoint),Vector3(.035,.020,span),&"floor_guide_lip")
			_box(Vector3(side*4.44,FLOOR_GUIDE_LENS_Y,midpoint),Vector3(.099,.010,span),&"floor_guide_cyan")

func _build_deck() -> void:
	# Main atrium: a tall, unobstructed sightline across all three branches.
	_box(Vector3(0,8.67,0),Vector3(ATRIUM_DECK_HALF_X*2.0,0.66,40.30),&"deck",true)
	_box(Vector3(0,7.60,0),Vector3(52.1,1.50,38.75),&"dark",true)
	_box(Vector3(0,6.60,0),Vector3(44.80,0.54,36.20),&"trim",true)
	_roof_with_lift_cut(Vector2(54.4,40.4),ATRIUM_ROOF_Y,ATRIUM_ROOF_THICKNESS,&"cladding")
	_roof_with_lift_cut(Vector2(45.90,35.10),19.83,0.58,&"dark")
	_build_floor_lights()
	for s: float in [-1.0,1.0]:
		# True openings at center of each east/west wall. Steel never crosses
		# the connector in either silhouette, movement, or shot collision.
		for n: float in [-1.0,1.0]:
			for h: float in [11.02,15.09]:
				_frame(Vector3(s*26.92,h,n*11.1),8.06,PI*0.5)
				_frame(Vector3(s*26.92,h,n*17.78),4.97,PI*0.5)
			_box(Vector3(s*26.91,15.53,n*6.85),Vector3(0.72,13.15,0.52),&"wall_steel",true)
			_box(Vector3(s*26.98,17.68,n*13.0),Vector3(0.61,2.72,14.4),&"wall_steel",true)
		_box(Vector3(s*26.92,17.75,0),Vector3(0.69,3.36,13.42),&"trim",true)
		_box(Vector3(s*26.55,16.12,0),Vector3(0.29,0.148,12.93),&"atrium_signal")
		for m in 4:
			var x := s*(7.27+float(m)*5.62)
			for h: float in [11.02,15.09]:
				if s>0.0 and m>=2 and h<12.0:
					continue # Clear the right-hand arrival below the upper windows.
				_frame(Vector3(x,h,19.95),5.63,0)
			_box(Vector3(x,17.70,19.95),Vector3(5.80,2.77,0.55),&"wall_steel",true)

		for i in 15:
			var z := -18.75+float(i)*2.62
			var edge := Vector3(s*27.09,8.12,z)
			var paint: StringName = &"oxide" if i%4==1 else &"trim"
			_box(edge,Vector3(0.31,0.89,2.47),paint)
			_box(edge+Vector3(s*0.18,0,0),Vector3(0.11,0.30,1.65),&"dark")
			_box(edge+Vector3(s*0.25,0,0.63),Vector3(0.056,0.19,0.18),&"atrium_signal")
		_shaft(Vector3(s*22.9,7.0,-16.7),Vector3(s*22.9,7.0,16.7),0.19,&"atrium_signal")
	for i in 10:
		var x := -23.4+float(i)*5.2
		if absf(x)<7.85 or is_equal_approx(x,Skyway.LOWER.x):
			continue
		for h: float in [11.02,15.09]:
			if is_equal_approx(absf(x),TwinBridge.PORTAL_X) and h<12.0:
				# Two real portals in the lower window bays, separate from museum and elevator doors.
				for side: float in [-1.0,1.0]:
					_box(Vector3(x+side*2.39,11.02,-19.95),Vector3(.58,4.05,.58),&"wall_steel",true)
				_label("SKYBRIDGE",Vector3(x,12.82,-19.58),0.0,44,.012,INK,true,Vector2(4.10,.37))
				continue
			_frame(Vector3(x,h,-19.95),5.22,0)
	_box(Vector3(0,15.92,-19.95),Vector3(10.65,1.02,0.6),&"trim",true)
	_box(Vector3(0,16.81,-19.95),Vector3(14.68,0.76,0.6),&"steel",true)
	for side: float in [-1.0,1.0]:
		# Close the solid wing between the intentional stealth opening and
		# the first window bay, and tie the outermost bay into the side shell.
		# Skip the open center corridor; its passage width stays unchanged.
		# Open museum mouths. The real wall is split into two jamb
		# columns and an overhead lintel, rather than hidden visually.
		var museum_x := side*8.46
		var jamb_width := (4.17-Quarters.MUSEUM_HALF_OPENING*2.0)*.5
		for jamb_side: float in [-1.,1.]:
			_box(Vector3(museum_x+jamb_side*(Quarters.MUSEUM_HALF_OPENING+jamb_width*.5),12.84,-19.95),Vector3(jamb_width,7.72,.58),&"wall_steel",true)
		var opening_y := Quarters.DECK_Y+Quarters.MUSEUM_CLEAR_HEIGHT
		var wall_top := 12.84+7.72*.5
		_box(Vector3(museum_x,(opening_y+wall_top)*.5,-19.95),Vector3(Quarters.MUSEUM_HALF_OPENING*2.0,wall_top-opening_y,.58),&"wall_steel",true)
		_box(Vector3(side*26.42,12.84,-19.95),Vector3(1.49,7.72,0.60),&"wall_steel",true)
		if side>0.0:
			_box(Vector3(side*18.42,13.085,ATRIUM_BACK_WALL_Z),Vector3(16.3,0.17,0.47),&"wall_steel",true)
		else:
			_rear_around_lift(-26.57,-10.27,13.085,.17,.47,&"wall_steel")
	_rear_around_lift(-27.0,27.0,17.71,2.81,.55,&"wall_steel")
	# Deck-height windows and roofed lintel frame the north surface opening.
	_box(Vector3(0,17.60,19.95),Vector3(10.85,3.08,0.62),&"wall_steel",true)
	_box(Vector3(0,15.99,19.67),Vector3(10.47,0.16,0.27),&"atrium_signal")
	for z: float in [-15,-7.6,0,7.6,15.0]:
		_box(Vector3(0,18.91,z),Vector3(52.0,0.24,0.38),&"exposed_support",true)
		for side: float in [-1.0,1.0]:
			if side < 0.0 and z < -14.9:
				continue  # Keep the elevator shaft visually open.
			_box(Vector3(side*16.2,19.0,z),Vector3(8.2,0.22,4.20),&"cladding")
			_box(Vector3(side*16.2,18.86,z),Vector3(7.9,0.12,4.00),&"porcelain")
		if absf(z)>1.0:
			_beam_light_channel(0.0,z,12.1)
		else:
			for side: float in [-1.0,1.0]:
				_beam_light_channel(side*17.9,z,7.6)
		if absf(z)>1.0:
			var glow := OmniLight3D.new()
			glow.position = Vector3(0,15.94,z)
			glow.light_color = ROOM_LOOK.fixture(BLUE)
			glow.light_energy = 0.77
			glow.omni_range = 16.0
			_track_atrium_light(glow)
	for z: float in [9.8,13.7,17.23]:
		for s: float in [-1.0,1.0]:
			_shaft(Vector3(s*1.3,9.052,z-0.55),Vector3(0,9.052,z+0.61),0.105,&"amber")
	_label("STEALTH",Vector3(0,15.87,-19.56),0.0,47,0.015,INK,true,Vector2(10.1,.83))
	_label(ShipIdentity.ATRIUM,Vector3(0,17.48,-19.55),0.0,61,0.017,INK,false,Vector2(14.1,.62))
	_box(Vector3(0,9.035,-10),Vector3(4.6,0.034,0.18),&"atrium_signal")
	_label("SURFACE EXIT",Vector3(NORTH_RAMP_ATRIUM.x,12.68,19.48),PI,49,.012,INK,true,Vector2(8.2,.48))
	for h: float in [9.55,10.12]:
		_shaft(Vector3(-4.48,h,20.07),Vector3(4.48,h,20.07),0.14,&"exposed_rail",true)
	for x: float in [-4.33,0.0,4.33]:
		_box(Vector3(x,9.59,20.07),Vector3(.18,1.17,.18),&"steel",true)
	# Rotation turns local -X into world east and +X into world west.
	_label("TUTORIAL",Vector3(-26.45,15.36,0),PI*0.5,54,0.017,INK,true,Vector2(12.4,.64))
	_box(Vector3(26.92,12.61,0),Vector3(.58,7.24,13.42),&"wall_steel",true)
	_label("MUSEUM",Vector3(8.46,12.92,-19.58),0.0,43,.012,INK,true,Vector2(3.0,.38))
	_label("TRAINING",Vector3(-8.46,12.92,-19.58),0.0,43,.012,INK,true,Vector2(3.0,.38))

func _rear_around_lift(left: float, right: float, y: float, height: float, depth: float, paint: StringName) -> void:
	for span: Vector2 in [Vector2(left,Skyway.LOWER.x-2.60),Vector2(Skyway.LOWER.x+2.60,right)]:
		_box(Vector3((span.x+span.y)*.5,y,ATRIUM_BACK_WALL_Z),Vector3(span.y-span.x,height,depth),paint,true)

func _roof_with_lift_cut(size: Vector2, y: float, depth: float, paint: StringName) -> void:
	var shaft := Vector2(Skyway.LOWER.x,Skyway.LOWER.z)
	var clearance := 2.57
	var left := shaft.x-clearance
	var right := shaft.x+clearance
	var rx := size.x*0.5
	var rz := size.y*0.5
	var back := clampf(shaft.y-clearance,-rz,rz)
	var front := clampf(shaft.y+clearance,-rz,rz)
	for cut: Rect2 in [Rect2(-rx,-rz,left+rx,size.y),Rect2(right,-rz,rx-right,size.y),
		Rect2(left,-rz,right-left,back+rz),Rect2(left,front,right-left,rz-front)]:
		if cut.size.x<.001 or cut.size.y<.001:
			continue
		var center := cut.get_center()
		_box(Vector3(center.x,y,center.y),Vector3(cut.size.x,depth,cut.size.y),paint,true)

func _frame(at: Vector3, width: float, yaw: float) -> void:
	var flat := Basis(Vector3.UP,yaw)
	for row: float in [-1.64,1.70]:
		_box(at + Vector3.UP*row,Vector3(width+0.17,ATRIUM_FRAME_RAIL_HEIGHT,0.42),&"steel",true,flat)
	for s: float in [-1.0,1.0]:
		_box(at+flat*Vector3(s*width*0.5,0,0),Vector3(0.25,3.56,0.43),&"steel",true,flat)
	_box(at,Vector3(width-0.19,3.23,0.095),&"glass",true,flat)
	_box(at+flat*Vector3(0,-1.285,-0.24),Vector3(width-.34,0.082,0.22),&"atrium_signal",false,flat)
	_box(at+flat*Vector3(0,1.28,0.21),Vector3(width-0.72,0.065,0.08),&"trim",false,flat)

func _beam_light_channel(x: float, z: float, span: float) -> void:
	# Trim edges hang lower than the daylight guide inside the beam.
	for side: float in [-1.0,1.0]:
		_box(Vector3(x,18.769,z+side*.103),Vector3(span+.065,.067,.071),&"trim")
	_box(Vector3(x,18.775,z),Vector3(span,.014,.098),&"atrium_signal")

func _build_north_facade_relief() -> void:
	# Only dress the external face of the Atrium. Deep reveals and split
	# cladding stops at the existing window mullions. Only the two
	# exposed doorway uprights add fitted colliders outside the ramp lane.
	for side: float in [-1.0,1.0]:
		var outward := Basis(Vector3.UP,side*.135)
		for each: float in [5.65,10.09,15.71,21.33,26.88]:
			var x := side*each
			if side>0.0 and each==21.33:
				continue
			_box(Vector3(x,13.47,20.28),Vector3(.33,8.05,.67),&"atrium_carbon")
			_box(Vector3(x+side*.09,13.45,20.59),Vector3(.16,7.6,.24),&"exposed_support",false,outward)
			_box(Vector3(x,10.05,20.54),Vector3(.57,.72,.32),&"atrium_adamantine")
		for bay in 4:
			var x := side*(7.27+float(bay)*5.62)
			_box(Vector3(x,17.99,20.29),Vector3(5.32,1.37,.25),&"atrium_adamantine")
			_box(Vector3(x,18.53,20.48),Vector3(4.87,.13,.23),&"exposed_support")
			_box(Vector3(x,17.40,20.42),Vector3(4.80,.13,.16),&"atrium_copper_panels")
			for slot in 5:
				_box(Vector3(x+side*(.30+slot*.25),18.03,20.45),Vector3(.085,.26,.12),&"atrium_carbon",false,outward)
			_box(Vector3(x,13.03,20.32),Vector3(5.2,.12,.33),&"exposed_support")
			if side<0.0 or bay<2:
				_box(Vector3(x,9.29,20.38),Vector3(5.28,.26,.45),&"atrium_carbon")
		_box(Vector3(side*5.03,13.4,20.37),Vector3(.92,8.72,.74),&"atrium_adamantine",true)
		_box(Vector3(side*5.03,13.41,20.78),Vector3(.48,8.04,.23),&"exposed_support",true)
		_box(Vector3(side*5.02,13.4,20.904),Vector3(.115,7.18,.059),&"atrium_gold_trim")
	_box(Vector3(0,18.81,20.32),Vector3(53.92,.24,.80),&"atrium_carbon")
	_box(Vector3(0,18.92,20.51),Vector3(53.71,.104,.64),&"exposed_support")
	_box(Vector3(0,17.78,20.37),Vector3(9.8,1.08,.49),&"atrium_adamantine")
	_box(Vector3(0,17.24,20.55),Vector3(9.43,.11,.51),&"atrium_copper_panels")
	_label("NORTH RAMP",Vector3(NORTH_RAMP_ATRIUM.x,12.68,20.625),0.0,44,.013,INK,false,Vector2(8.4,.54))

## Local drive surface, from the south edge of the existing approach apron
## through the lower right-hull threshold to the atrium floor.
static func north_ramp_at(z: float) -> Vector3:
	var t:=clampf(inverse_lerp(RAMP_TOP.z,RAMP_FOOT.z,z),0.0,1.0)
	return Vector3(0,lerpf(RAMP_TOP.y,RAMP_FOOT.y,t),z)

## Move only saves that were actually on the former straight ramp.
func recover_north_ramp_checkpoint(world: Vector3) -> Vector3:
	var p:=to_local(world)
	if p.z<=20.3 or p.z>=64.95:
		return world
	var old_center:Vector3
	if p.z<=33.0:
		var into_hub:=clampf(inverse_lerp(33.0,20.3,p.z),0.0,1.0)
		old_center=Vector3(21.33,lerpf(6.0,9.0,into_hub),p.z)
	else:
		var into_hub:=clampf(inverse_lerp(65.0,33.0,p.z),0.0,1.0)
		old_center=Vector3(21.33*smoothstep(0.0,1.0,into_hub),lerpf(-3.2,6.0,into_hub),p.z)
	var prior_y:=lerpf(9.0,-3.2,inverse_lerp(20.0,65.0,p.z))
	if (absf(p.x-old_center.x)<4.45 and absf(p.y-old_center.y)<.75) or (absf(p.x)<4.45 and absf(p.y-prior_y)<.75):
		return to_global(SPAWN_OFFSET)
	return world

func _build_ramp() -> void:
	var surf := SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stations: Array[Vector3] = []
	for i in 25:
		stations.append(north_ramp_at(lerpf(RAMP_FOOT.z,NORTH_RAMP_ENTRY.z,float(i)/24.0)))
	for i in range(1,11):
		stations.append(north_ramp_at(lerpf(NORTH_RAMP_ENTRY.z,NORTH_RAMP_ATRIUM.z,float(i)/10.0)))
	stations.append(north_ramp_at(20.0))
	var half := RAMP_WIDTH*0.5
	for i in range(stations.size()-1):
		var a := stations[i]
		var b := stations[i+1]
		var left := Vector3.RIGHT*half
		# Clockwise from above, with a single continuous collision surface.
		for v: Vector3 in [a-left,b-left,a+left,a+left,b-left,b+left]:
			surf.set_uv(Vector2((v.x-north_ramp_at(v.z).x+half)/RAMP_WIDTH,(RAMP_FOOT.z-v.z)*0.21))
			surf.add_vertex(v)
		var tangent := (b-a).normalized()
		var incline := Basis(Vector3.UP.cross(-tangent).normalized(),(-tangent).cross(Vector3.UP.cross(-tangent)).normalized(),-tangent)
		if i%2==0:
			_box(a+Vector3.UP*.022,Vector3(7.24,.027,.115),&"trim",false,incline)
		for s: float in [-1.0,1.0]:
			var line := Vector3(s*3.92,.029,0)
			_shaft(a+line,b+line,.045,&"amber")
			var rail := Vector3(s*4.24,1.16,0)
			_shaft(a+rail,b+rail,.15,&"exposed_rail",true)
			_shaft(a+rail-Vector3.UP*.56,b+rail-Vector3.UP*.56,.09,&"exposed_support",true)
			if i%2==0:
				_box(a+Vector3(s*4.24,.59,0),Vector3(.17,1.21,.17),&"exposed_support",true)
	surf.generate_normals()
	var ramp := MeshInstance3D.new()
	ramp.name = "NorthRampDeck"
	ramp.mesh = surf.commit()
	ramp.material_override = _materials[&"ramp"]
	add_child(ramp)
	_shape(ramp.mesh.create_trimesh_shape(),Vector3.ZERO,Basis.IDENTITY,&"ramp")
	# Covered arrival tunnel rises the remaining half level, flush into
	# the right-hand edge of the original atrium floor.
	for z: float in [32.7,28.7,24.6,20.13]:
		var center := north_ramp_at(z)
		for s: float in [-1.0,1.0]:
			_box(Vector3(center.x+s*4.67,(center.y+13.05)*.5,z),Vector3(.42,13.05-center.y,.42),&"wall_steel",true)
		_box(Vector3(center.x,13.15,z),Vector3(9.76,.31,.52),&"cladding",true)
	_box(Vector3(NORTH_RAMP_ENTRY.x,13.32,26.55),Vector3(9.76,.28,13.35),&"cladding",true)
	for s: float in [-1.0,1.0]:
		for z: float in [30.7,26.65,22.38]:
			var center := north_ramp_at(z)
			_box(Vector3(center.x+s*4.67,center.y+2.82,z),Vector3(.105,2.03,3.71),&"glass",true)
		_box(RAMP_FOOT+Vector3(s*5.47,.62,.1),Vector3(0.74,1.25,1.26),&"exposed_support",true)
		_box(RAMP_FOOT+Vector3(s*5.47,1.28,.1),Vector3(0.67,0.18,1.15),&"ramp_signal")
	var apron_start := RAMP_FOOT.z-.16
	var apron_depth := RAMP_APRON_END-apron_start
	# Recess the receiver so its top follows the flat 1 cm plaza deck;
	# neither direction has a raised collision lip at motorcycle speed.
	_box(Vector3(0,RAMP_FOOT.y-.070,apron_start+apron_depth*.5),Vector3(RAMP_WIDTH,.16,apron_depth),&"dark",true)
	_box(RAMP_FOOT+Vector3(0,.022,2.15),Vector3(8.5,.018,.19),&"ramp_signal")

func _build_engines() -> void:
	# Keep the original structural collision and internal light anchors. The
	# obsolete small engine meshes have been replaced by four outboard nacelles.
	for s: float in [-1.0,1.0]:
		for z: float in [-10.2,8.8]:
			var at := Vector3(s*22.35,6.54,z)
			_engine_box_collision(at+Vector3.UP*0.93,Vector3(5.1,2.32,5.1),&"oxide")
			_engine_bell_collision(at-Vector3.UP*0.35,2.75,2.1,1.13,&"exposed_support")
			_engine_bell_collision(at-Vector3.UP*1.02,2.30,1.98,0.31,&"exposed_rail")
			for i in 6:
				var angle := TAU*float(i)/6.0
				var offset := Vector3(cos(angle),0,sin(angle))*2.18
				_engine_box_collision(at+offset+Vector3.UP*0.42,Vector3(0.82,1.46,0.69),&"dark",Basis(Vector3.UP,-angle))
			var light := OmniLight3D.new()
			light.position = at-Vector3.UP*3.1
			light.light_color = BLUE
			light.light_energy = 0.68
			light.omni_range = 11.0
			add_child(light)

func _engine_box_collision(at: Vector3,size: Vector3,paint: StringName,basis := Basis.IDENTITY) -> void:
	var shell := BoxShape3D.new()
	shell.size = size
	_shape(shell,at,basis,paint)

func _engine_bell_collision(at: Vector3,upper: float,lower: float,height: float,paint: StringName) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = upper
	tube.bottom_radius = lower
	tube.height = height
	tube.radial_segments = 12
	tube.rings = 1
	_shape(tube.create_convex_shape(),at,Basis.IDENTITY,paint)

func add_wing_lift() -> void:
	# Arena rotates the station after construction. Refresh world-space
	# finish volumes using its final transform without adding old engines.
	_bind_rebuilt_material_envelopes()

func _bind_rebuilt_material_envelopes() -> void:
	if not is_instance_valid(_new_hub):
		return
	for mat:ShaderMaterial in _atrium_steel_materials:
		mat.set_shader_parameter(&"station_boundary_blend",.30)
		mat.set_shader_parameter(&"station_twin_keels",true)
		mat.set_shader_parameter(&"station_port_center",_new_hub.to_global(Vector3(-91,17,-7)))
		mat.set_shader_parameter(&"station_starboard_center",_new_hub.to_global(Vector3(91,13.1,-7)))
		mat.set_shader_parameter(&"station_bridge_center",_new_hub.to_global(Vector3(0,13.6,0)))

func _lift_batch(holder: Node3D,label: String,mesh: Mesh,poses: Array) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = poses.size()
	for i in poses.size():
		multi.set_instance_transform(i,poses[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.multimesh = multi
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(batch)

func _build_guard(s: float,artist: RefCounted) -> void:
	var at := Vector3(s*7.09,north_ramp_at(25.1).y+.27,25.1)
	var new_lip := at.y-6.35
	# Integrated load-bearing nose sponson instead of a leg to ground.
	_box(Vector3(at.x,6.36+new_lip,20.10),Vector3(4.10,1.30,6.60),&"steel",true)
	_box(Vector3(at.x,5.75+new_lip,23.83),Vector3(3.50,0.95,3.20),&"dark",true)
	_box(Vector3(at.x,6.21+new_lip,24.22),Vector3(2.83,0.46,2.32),&"trim",true)
	_box(Vector3(at.x,6.45+new_lip,25.39),Vector3(2.45,0.10,0.15),&"amber")
	_tube(at-Vector3.UP*0.29,0.99,1.18,0.45,&"oxide",true)
	var pivot := Node3D.new()
	pivot.name = "RampSentinelLeft" if s < 0.0 else "RampSentinelRight"
	pivot.position = at
	pivot.rotation.y = PI
	add_child(pivot)
	var turret := RampSentinel.build(pivot,artist,BLUE)
	var beam := MeshInstance3D.new()
	beam.mesh = _signal_mesh
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.hide()
	add_child(beam)
	# A separate purely decorative aurora accent for the music show.
	# It has no physics, damage, targeting or ordinary pulse state.
	var aurora:=MeshInstance3D.new()
	aurora.name="SentryFestivalAurora"
	var jewel:=SphereMesh.new()
	jewel.radius=.22
	jewel.height=.44
	jewel.radial_segments=12
	jewel.rings=6
	aurora.mesh=jewel
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color("#ffeab5")
	aurora.material_override=ink
	aurora.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aurora,true)
	aurora.hide()
	var flare := MeshInstance3D.new()
	flare.name = "SentrySkySalute"
	var trail := CylinderMesh.new()
	trail.top_radius=.13
	trail.bottom_radius=.022
	trail.height=1.0
	trail.radial_segments=8
	flare.mesh=trail
	flare.material_override=ink
	flare.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flare,true)
	flare.hide()
	turret["sky_salute"]=flare
	turret.merge({"beam":beam,"last":-1.05-float(_turrets.size())*0.22,"flash_to":0.0,"pulses":0,"festival_aurora":aurora})
	_turrets.append(turret)

# Choreograph only the rendered arms and shells. Collision and ordinary
# sentry behavior remain in the original physics update.
func update_sentry_party(phase: float,strength: float) -> void:
	_sentry_party_active=strength>0.0
	var gain := smoothstep(0.0,1.0,strength)
	for i in _turrets.size():
		var sentry := _turrets[i]
		var model: Node3D = sentry["party_model"]
		var rest: Vector3 = sentry["party_pose"]
		var home: Vector3 = sentry["party_position"]
		var local_gain := 0.0 if sentry["beam"].visible else gain
		var phrase := fposmod(phase,1.0)*6.0
		var beat := phrase*PI
		var side := -1.0 if i%2==0 else 1.0
		var sway := sin(beat)*side
		var nod := cos(beat*2.0)*.5+.5
		# Three motifs share an even beat grid and blend at phrase edges:
		# mirrored sway, a double dip, and a rolling figure-eight.
		var dip_mix := smoothstep(1.35,1.85,phrase)*(1.0-smoothstep(3.15,3.70,phrase))
		var roll_mix := smoothstep(3.45,4.00,phrase)*(1.0-smoothstep(5.30,5.90,phrase))
		var orbit := cos(beat)*side
		var dip := pow(nod,2.0)
		var travel := Vector3(sway*.25,-nod*.09,nod*.05)
		travel=travel.lerp(Vector3(orbit*.07,-dip*.24,-dip*.14),dip_mix)
		travel=travel.lerp(Vector3(orbit*.28,sin(beat*2.0)*.12,absf(sway)*.20),roll_mix)*local_gain
		var pose := Vector3(-.16*nod,sway*.32,sway*.12)
		pose=pose.lerp(Vector3(-.27*dip,orbit*.11,-orbit*.14),dip_mix)
		pose=pose.lerp(Vector3(sin(beat*2.0)*.15,orbit*.29,-sway*.23),roll_mix)
		var roll := lerpf(sway*.34,orbit*.48,roll_mix)*local_gain
		sentry["dance_travel"] = travel
		sentry["dance_roll"] = roll
		sentry["dance_pose"] = rest+pose*local_gain
		model.rotation = sentry["dance_pose"]
		var local_travel := model.get_parent_node_3d().basis.inverse()*travel
		model.position = home+local_travel
		sentry["saddle"].position = sentry["saddle_position"]+local_travel
		RampSentinel.pose_arm(sentry["articulated_arm"],travel,roll)
		# Two shared accents per musical phrase. Animate only a luminous
		# ornament above the model, independent of the ordinary beam.
		var aurora:MeshInstance3D=sentry["festival_aurora"]
		var accent_phase:=fposmod(phrase,3.0)
		var active_accent:=local_gain>.05 and accent_phase<.48
		if active_accent:
			var accent_t:=accent_phase/.48
			var amplitude:=maxf(.01,sin(accent_t*PI)*local_gain)
			aurora.position=to_local(model.global_position)+Vector3.UP*(1.0+accent_t*3.0)
			aurora.scale=Vector3(amplitude,amplitude*3.0,amplitude)
			aurora.show()
		elif aurora.visible:
			aurora.hide()

# A celebratory display only: no projectile, impact or combat pulse.
func update_sentry_sky_salute(age: float) -> void:
	if age>=0.0 and (_salute_previous_age<0.0 or age<_salute_previous_age-.10):
		_salute_number += 1
		# Select a varied subset of the authored beats. Latch the selection
		# for the whole cue, always accept the first, and cap long gaps.
		var variation := ((_salute_number*1103515245+12345)>>16)&7
		_salute_selected = _salute_number==1 or _salute_skip_streak>=2 or variation>=3
		_salute_skip_streak = 0 if _salute_selected else _salute_skip_streak+1
	_salute_previous_age = age
	var show_pair := age>=0.0 and _salute_selected
	# A game-action visual has priority; avoid one dancing while the
	# other drops out mid-cue. Neither physics rig is changed here.
	for sentry: Dictionary in _turrets:
		if sentry["beam"].visible:
			show_pair = false
	for i in _turrets.size():
		var sentry := _turrets[i]
		var flare: MeshInstance3D = sentry["sky_salute"]
		if not show_pair:
			flare.hide()
			continue
		var side := -1.0 if i==0 else 1.0
		var model: Node3D = sentry["party_model"]
		# Layer the gesture onto the current dance instead of restarting the
		# elbow and wrist from their neutral pose at each cue boundary.
		var lift := smoothstep(0.0,.112,age)*(1.0-smoothstep(.21,.44,age))
		var shoulder := (.08+.025*float(_salute_number%3))*lift
		var roll := side*.19*lift
		var lifted := Vector3(side*shoulder,.17*lift,-.05*lift)
		var dance_travel: Vector3 = sentry.get("dance_travel",Vector3.ZERO)
		var blended_travel := dance_travel+lifted
		var local_travel := model.get_parent_node_3d().basis.inverse()*blended_travel
		model.position = sentry["party_position"]+local_travel
		sentry["saddle"].position = sentry["saddle_position"]+local_travel
		RampSentinel.pose_arm(sentry["articulated_arm"],blended_travel,float(sentry.get("dance_roll",0.0))+roll)
		var pose: Vector3 = sentry.get("dance_pose",sentry["party_pose"])
		pose.x = lerpf(pose.x,1.12,lift)
		pose.z += roll
		model.rotation=pose
		# The burst becomes visible only after the readable lift beat.
		# Every displayed burst has its pose freshly applied first.
		if age<.085 or age>=.385:
			flare.hide()
			continue
		var tip := to_local(model.to_global(Vector3(sentry["tip"])/RampSentinel.SCALE))
		var bloom := clampf((age-.085)/.30,0.0,1.0)
		var envelope := smoothstep(.085,.135,age)*(1.0-smoothstep(.30,.385,age))
		var length_m := lerpf(2.10,3.4,sin(bloom*PI))*envelope
		var width := maxf(.01,(1.0-bloom*.8)*envelope)
		flare.position=tip+Vector3.UP*(bloom*11.5+length_m*.5+1.7)
		flare.scale=Vector3(width,maxf(.01,length_m),width)
		flare.show()

func _physics_process(delta: float) -> void:
	if not _built:
		return
	_time += delta
	for turret: Dictionary in _turrets:
		if turret["beam"].visible and _time >= float(turret["flash_to"]):
			turret["beam"].hide()
		if _active and not _sentry_party_active and turret.get("idle_motion",true):
			_update_sentry_idle(turret,delta)
	if not _active or not _enemy_provider.is_valid():
		return
	_pulse_elapsed += delta
	if _pulse_elapsed < SENTRY_UPDATE_SECONDS:
		return
	var step := minf(_pulse_elapsed,.15)
	_pulse_elapsed = 0.0
	var targets: Array = _enemy_provider.call()
	var state := get_world_3d().direct_space_state
	# A bounded fantasy energy pulse that requires an unobstructed exterior
	# enemy in the ramp zone. It never targets the player or training dummies.
	for turret: Dictionary in _turrets:
		var pivot: Node3D = turret["pivot"]
		var pitch: Node3D = turret["pitch"]
		var point := Vector3.ZERO
		var nearest: Node3D
		var d_best := 42.0*42.0
		for candidate: Variant in targets:
			if not is_instance_valid(candidate) or not candidate is Node3D:
				continue
			if not bool(candidate.get("enabled")) or not bool(candidate.get("exterior_creature")):
				continue
			if candidate.is_queued_for_deletion() or not candidate.has_method(&"aim_point") or not candidate.has_method(&"take_damage"):
				continue
			var local := to_local(candidate.global_position)
			if absf(local.x) > 26.0 or local.z < 22.0 or local.z > 74.0:
				continue
			var aim: Vector3 = candidate.call(&"aim_point")
			var d := pitch.global_position.distance_squared_to(aim)
			if d >= d_best:
				continue
			var query := PhysicsRayQueryParameters3D.create(pitch.global_position+(aim-pitch.global_position).normalized()*0.64,aim,1,[turret["casing"].get_rid()])
			if not state.intersect_ray(query).is_empty():
				continue
			nearest = candidate
			point = aim
			d_best = d
		turret["idle_motion"] = not is_instance_valid(nearest)
		if turret["idle_motion"]:
			continue
		var local := to_local(point)-to_local(pitch.global_position)
		var run := Vector2(local.x,local.z).length()
		if run<.18:
			continue
		# Track with separate deck-yaw and head-pitch joints, so the arm
		# does not tilt off its seat when a Remnant moves down the ramp.
		var wanted_yaw := atan2(-local.x,-local.z)
		var wanted_pitch := clampf(atan2(local.y,run),-1.40,1.40)
		pivot.rotation.y = rotate_toward(pivot.rotation.y,wanted_yaw,SENTRY_SWIVEL_RATE*step)
		pitch.rotation.x = move_toward(pitch.rotation.x,wanted_pitch,SENTRY_PITCH_RATE*step)
		if absf(angle_difference(pivot.rotation.y,wanted_yaw))>.10 or absf(pitch.rotation.x-wanted_pitch)>.10:
			continue
		if _time - float(turret["last"]) < SENTRY_PULSE_SECONDS:
			continue
		var world_from := pitch.to_global(turret["tip"])
		var beam: MeshInstance3D = turret["beam"]
		var v := point-world_from
		if v.length_squared() <= 0.001:
			continue
		beam.global_transform = Transform3D(Basis(Quaternion(Vector3.UP,v.normalized())).scaled_local(Vector3(0.052,v.length(),0.052)),(point+world_from)*0.5)
		turret["flash_to"] = _time+0.065
		turret["last"] = _time
		turret["pulses"] = int(turret["pulses"])+1
		beam.show()
		nearest.call(&"take_damage",SENTRY_PULSE_DAMAGE)

func _update_sentry_idle(turret:Dictionary,step:float) -> void:
	# A slow readable look-around using the same existing joints. This
	# branch has no target, pulse, or change to the secured ramp area.
	var pivot:Node3D=turret["pivot"]
	var pitch:Node3D=turret["pitch"]
	var side:=signf(pivot.position.x)
	var phase:=_time*.70+side*.96
	var yaw:=PI+side*.20+.36*sin(phase)
	var angle:=.045+.095*cos(phase*.73)
	pivot.rotation.y=rotate_toward(pivot.rotation.y,yaw,minf(.78*step,SENTRY_SWIVEL_RATE*step))
	pitch.rotation.x=move_toward(pitch.rotation.x,angle,minf(.61*step,SENTRY_PITCH_RATE*step))

# Use the existing transparent glazing material and shared hub wear clock;
# no extra pane, draw pass, or change to glass collision.
func update_glass_wear(factor: float) -> void:
	if is_instance_valid(_new_hub):
		_new_hub.update_finish_wear(factor)
	var glass := _materials.get(&"glass") as StandardMaterial3D
	if glass==null:
		return
	var wear := clampf(factor,0.0,1.0)
	glass.albedo_color = ATRIUM_GLASS_TINT.lerp(Color("#aab8b958"),wear)
	glass.roughness = lerpf(.13,.40,wear)

func _shape(shape: Shape3D, at: Vector3, basis: Basis, paint: StringName = &"") -> void:
	var fixture := CollisionShape3D.new()
	fixture.shape = shape
	fixture.transform = Transform3D(basis,at)
	if _materials.get(paint) is ShaderMaterial:
		var surface: Variant = _materials[paint].get_shader_parameter(&"surface_material_id")
		if surface is int and surface>=0:
			fixture.set_meta(&"crackshot_surface_id",surface)
	elif paint==&"glass":
		fixture.set_meta(&"crackshot_surface_id",SURFACES.id(&"glass_clean"))
	if paint==&"glass":
		fixture.set_meta(&"hub_polish_kind",&"window")
	elif paint in [&"wall_steel",&"steel"]:
		fixture.set_meta(&"hub_polish_kind",&"wall")
	_body.add_child(fixture)

func _box(at: Vector3, size: Vector3, paint: StringName, solid: bool=false, basis: Basis=Basis.IDENTITY) -> void:
	if not _box_cache.has(paint):
		_box_cache[paint] = []
	_box_cache[paint].append(Transform3D(basis.scaled_local(size),at))
	if solid:
		var block := BoxShape3D.new()
		block.size = size
		_shape(block,at,basis,paint)

func _round(at: Vector3,size: Vector3,paint: StringName,edge: float,solid: bool) -> void:
	# Equal rounded shapes may be different finishes (for example adjacent
	# copper and cobalt backs). Preserve both without making them nodes per seat.
	var key := [paint,size,edge]
	if not _round_cache.has(key):
		var shell := Chamfer.make_sized(size,edge)
		shell.surface_set_material(0,_materials[paint])
		var fitted := shell.create_convex_shape(true,false)
		fitted.margin=.002
		_round_cache[key]=[shell,fitted,[]]
	_round_cache[key][2].append(Transform3D(Basis.IDENTITY,at))
	if solid:
		_shape(_round_cache[key][1],at,Basis.IDENTITY,paint)

func _shaft(a: Vector3,b: Vector3,width: float,paint: StringName,solid: bool=false) -> void:
	var v := b-a
	_box((a+b)*0.5,Vector3(width,v.length(),width),paint,solid,Basis(Quaternion(Vector3.UP,v.normalized())))

func _tube(at: Vector3,upper: float,lower: float,height: float,paint: StringName,solid: bool=false) -> MeshInstance3D:
	var tube := CylinderMesh.new()
	tube.top_radius = upper
	tube.bottom_radius = lower
	tube.height = height
	tube.radial_segments = 12
	tube.rings = 1
	tube.material = _materials[paint]
	var instance := MeshInstance3D.new()
	instance.mesh = tube
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	if solid:
		_shape(tube.create_convex_shape(),at,Basis.IDENTITY,paint)
	return instance

func _label(words: String,at: Vector3,yaw: float,font_px: int,scale_px: float,ink: Color,one_sided := false,safe_area := Vector2.ZERO) -> void:
	var sign := Label3D.new()
	sign.text = words
	sign.position = at
	sign.rotation.y = yaw
	sign.font_size = font_px
	sign.pixel_size = scale_px
	sign.modulate = ink
	sign.outline_size = 4
	sign.outline_modulate = Color("#101a20")
	sign.uppercase = true
	sign.double_sided = not one_sided
	add_child(sign)
	if safe_area.x>0.0 and safe_area.y>0.0:
		SignFit.fit(sign,safe_area)

func _flush_boxes() -> void:
	for row: Array in _round_cache.values():
		var set_of_seats := MultiMesh.new()
		set_of_seats.transform_format=MultiMesh.TRANSFORM_3D
		set_of_seats.mesh=row[0]
		set_of_seats.instance_count=row[2].size()
		for i in row[2].size():
			set_of_seats.set_instance_transform(i,row[2][i])
		var view := MultiMeshInstance3D.new()
		view.name="AtriumFittedSeating"
		view.multimesh=set_of_seats
		view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(view,true)
	_round_cache.clear()
	for paint: StringName in _box_cache:
		var transforms: Array = _box_cache[paint]
		# Independent glass panes avoid sorting the entire building as one quad.
		if paint == &"glass":
			for transform: Transform3D in transforms:
				var glass := MeshInstance3D.new()
				var panel := BoxMesh.new()
				panel.material = _materials[paint]
				glass.mesh = panel
				glass.transform = transform
				glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(glass)
			continue
		var mesh := BoxMesh.new()
		mesh.material = _materials[paint]
		var mult := MultiMesh.new()
		mult.transform_format = MultiMesh.TRANSFORM_3D
		mult.mesh = mesh
		mult.instance_count = transforms.size()
		for i in transforms.size():
			mult.set_instance_transform(i,transforms[i])
		var group := MultiMeshInstance3D.new()
		group.name = "Station_%s" % paint
		group.multimesh = mult
		if paint==&"atrium_mahogany":
			group.set_meta(&"mahogany_placements",transforms.duplicate())
		if String(paint).begins_with("floor_guide_"):
			# Retain the authored placements for CPU-only structural checks;
			# the dummy renderer cannot read instance buffers back.
			group.set_meta(&"floor_guide_placements",transforms.duplicate())
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
	_box_cache.clear()
