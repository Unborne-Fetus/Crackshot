extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")
const PartyPalette := preload("res://scripts/party_palette.gd")
## The Pressure Hall: collision is kept simple; repeated non-interactive dressing is batched.
const Chamfer := preload("res://scripts/field_chamfer.gd")
const FieldAudio := preload("res://scripts/field_audio.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const Prop = preload("res://scripts/arena_prop.gd")
const Guard = preload("res://scripts/enemy.gd")
const World = preload("res://scripts/open_world.gd")
const ROOM_LOOK = preload("res://scripts/meridian_look.gd")
const SURFACE_BOOK = preload("res://scripts/surface_catalog.gd")
const BASIN_SKY_SHADER = preload("res://shaders/basin_sky.gdshader")
const BASIN_PLANET_DETAIL = preload("res://art/basin_planet_detail.png")
const BASIN_CLOUD_PROJECTION = preload("res://art/basin_cloud_projection.png")
const BASIN_CLOUD_DETAIL_PROJECTION = preload("res://art/basin_cloud_detail.png")
const MERIDIAN_BASE = preload("res://scripts/meridian_base.gd")

const ROOF_UNDERSIDE := 12.8
const LAB_ROOF_Y := 6.75
const LAB_ROOF_THICKNESS := 0.36
const FLOOR_WIDTH := 48.0
const FLOOR_LENGTH := 66.0
const FLOOR_CENTER_Z := -19.5
const PRESSURE_HALL_X := -47.0
const PORT_TRAINING_DEPTH := 42.0
const MERIDIAN_ROOMS_EPOCH := 3
const WEST_LINK_HALL_X := -34.1
const WEST_LINK_ATRIUM_X := -26.65
const LINK_CANOPY_Y := 6.69
const LINK_CANOPY_THICKNESS := 0.37
const LINK_CANOPY_WIDTH := 13.8
const SLIDE_UNDERSIDE := 1.09
# The open north ramp is visible from both sides of the room threshold.
# Blend its environment over the approach, not at the HUD zone boundary.
const SURFACE_PORTAL_INNER := 16.4
const SURFACE_PORTAL_OUTER := 27.0
const BASIN_FOG_HEIGHT_DENSITY := 0.011
const STANDARD_SHADOW_PANCAKE := 20.0
const CARRIER_SHADOW_PANCAKE := 120.0
const CARRIER_SHADOW_CORE := 330.0
const CARRIER_SHADOW_FALLOFF := 430.0
# Twenty minutes per Basin day. Presentation only; no combat schedule depends on this.
const BASIN_DAY_SECONDS := 1200.0
const BASIN_INITIAL_PHASE := 12.5 / 24.0
const BASIN_SKY_UPDATE := 0.25

const FOUNDRY_THRESHOLD := 14.5
const FOUNDRY_IMPACT_WITNESS_RADIUS := 17.5
const PORT_SHUTTER_DRIVE_REACH := 14.0
const TUTORIAL_THRESHOLD := -52.4
const TUTORIAL_SCOUT_WAKE_Z := -92.35
const TUTORIAL_SQUAD_WAKE_Z := -112.35
const TUTORIAL_END_Z := -149.80
const TUTORIAL_RETURN_HALF_WIDTH := 3.2
const TUTORIAL_RETURN_FRONT := 6.5
const EXTERIOR_THRESHOLD := -136.25
const EXTERIOR_SQUAD_Z := -162.0
const EXTERIOR_END_Z := -191.5

## Keep the retired zone's numeric slot for stable range indices.
enum RangeId { PLATES, ROBOTS, TUTORIAL, EXTERIOR, WORLD, ATRIUM, STEALTH, RACETRACK }

class LiftDoor:
	var body: AnimatableBody3D
	var garage_foley := false
	var garage_header: StaticBody3D
	var garage_drive: AudioStreamPlayer3D
	var closed_y: float
	var lift_travel := 5.25
	var open_amount := 0.0
	var hold := 0.0

class WorldSign:
	var label: Label3D
	var near_distance: float
	var clear_distance: float
	var ink: Color
	var outline: Color

signal target_down
signal enemy_down
signal wall_opened

var spawn_point := Vector3(0.0, 0.08, 8.0)
var built := false
var enemy: CharacterBody3D
var enemies: Array[CharacterBody3D] = []
var enemy_count := 0
var target_count := 0
var targets: Array[StaticBody3D] = []
var tutorial_targets: Array[StaticBody3D] = []
var tutorial_enemies: Array[CharacterBody3D] = []
var foundry_door: AnimatableBody3D
var tutorial_door: AnimatableBody3D
var exterior_door: AnimatableBody3D
var open_world: Node3D
var hall_room: Node3D
var foundry_room: Node3D
var tutorial_room: Node3D
var _deck_origin := Vector3.ZERO
var exterior_enemies: Array[CharacterBody3D] = []
var _doors: Array[LiftDoor] = []
# Hinges ride separate horizontal rails; the whole scoring mesh and
# hitbox share one physics transform.
var _pressure_runners: Array[Dictionary] = []
var _pressure_runner_seconds := 0.0
var _room_parent: Node3D
var _room_transform := Transform3D.IDENTITY
var _ai_requested := false
var _foundry_live := false
var _foundry_doorway_listeners: Array[CharacterBody3D] = []
var _tutorial_phase := 0
const PORT_MANTLE_BLOCK := Vector3(-2.9,.775,-3.25)
const PORT_MANTLE_BIT := 1<<5
const PORT_MOVEMENT_MASK := 63
var _tutorial_practice_flags := 0
var _tutorial_practice: Label3D
const TUTORIAL_OPTICS_ZOOM := 1<<4
const TUTORIAL_FIELD_MASK := (1<<5)-1
var _tutorial_field_flags := 0
var _tutorial_field_practice: Label3D
var _tutorial_controls_flags := 0
var _tutorial_touch_controls_flags := 0
var _tutorial_controls_practice: Label3D
var _tutorial_relay_stage := 0
var _tutorial_relay_voice: AudioStreamPlayer3D
var _tutorial_relay_display: Label3D
const TUTORIAL_RELAY_LOCAL := Vector3(1.10,1.12,-9.61)
const TUTORIAL_LIGHT_PANEL := Vector3(7.20,1.17,-9.60)
const TUTORIAL_LIGHT_MARK := TUTORIAL_LIGHT_PANEL+Vector3(-1.33,0,.09)
const TUTORIAL_LIGHT_DWELL := .40
var _tutorial_light_focus := 0.0
var _tutorial_light_done := false
var _tutorial_light_display: Label3D
var _tutorial_light_hint: Label3D
const TUTORIAL_ATLAS_PANEL := Vector3(-6.0,1.17,-9.60)
var _tutorial_atlas_stage := 0
var _tutorial_atlas_display: Label3D
var _tutorial_atlas_hint: Label3D
const PORT_LOW_BAR := Vector3(3.5,1.32,-5.7)
const PORT_LADDER_AT := Vector3(-9.8,.04,6.75)
const PORT_LADDER_RISE := 1.75
var _port_ladder: Marker3D
var _port_ladder_caption: Label3D
var _port_ladder_stage := 0
var _exterior_phase := 0
var _player: Node3D
var _atmosphere: Environment
var _applied_outdoor_mix := -1.0
var _basin_fog_density := 0.0
var _crown_approach_mix := 0.0
var _wilderness_light_mix := 0.0
var wilderness_light_enabled := true
var _crown_sun_bias := .1
var _crown_sun_normal_bias := 2.0
var _interior_sky: Sky
var _basin_sky: Sky
# Opt-in for the actual game; test Arenas remain frozen and reproducible.
var sky_cycle_enabled := false
var _basin_sky_material: ShaderMaterial
var _basin_overcast_target := 0.0
var _radio_party := false
var _radio_kickstart := false
var _radio_storm := false
var _radio_party_phase := 0.0
var _radio_party_strength := 0.0
var _radio_lighting_strength := 0.0
var _radio_lighting_red := false
var _radio_red_mix := 0.0
var _radio_heartbeat_clock := 0.0
var _basin_overcast := 0.0
var _ramp_bounce: OmniLight3D
var _environment_motion_active := true
var _environment_motion_seconds := 0.0
var _leaf_brush: Vector4 = Vector4.ZERO
var _leaf_brush_tail: Vector4 = Vector4.ZERO
var _basin_clock := 0.0
var _party_sky_offset := 0.0
var _basin_clock_tick := 0.0
var _basin_sky_anchor := 0.0
var _basin_cycle_phase := BASIN_INITIAL_PHASE
var _key_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _meridian_night := 0.0
var _interior_lights: Array[OmniLight3D] = []
var _interior_light_colors := PackedColorArray()
var _interior_light_energies := PackedFloat32Array()
var _training_steel_materials: Array[ShaderMaterial] = []
var _signs_suspended := false
var _tutorial_clear_label: Label3D
var barriers: Array[StaticBody3D] = []
var mats: Dictionary = {}
var _box_batches: Dictionary = {}
var _pipe_batches: Dictionary = {}
var _bevel_cache: Dictionary = {}
var _signs: Array[WorldSign] = []
# Keep the platform default in play; isolated checks may request one topology.
var _basin_layout_override := -1
const MAIN_FORTRESS := preload("res://scripts/main_objective_fortress.gd")
var main_fortress: MAIN_FORTRESS

func build(yield_frames: bool=false,stage_ship := false) -> void:
	if built:
		return
	built = true
	preload("res://scripts/surface_catalog.gd").apply_render_atlases()
	_room_parent = self
	_materials()
	_lighting()
	if yield_frames:
		print("CRACKSHOT WEB BOOT: mapped facility surfaces")
		await get_tree().process_frame
	open_world = World.new()
	open_world.expansion_mode = _basin_layout_override
	open_world.name = "AshfallBasin"
	open_world.defer_initialization = yield_frames
	add_child(open_world)
	if yield_frames:
		print("CRACKSHOT WEB BOOT: indexing the Basin")
		await open_world.initialize(true,stage_ship)
		print("CRACKSHOT WEB BOOT: Basin indexed")
		await get_tree().process_frame
	open_world.connect(&"enemy_down", func(): enemy_down.emit())
	if not open_world.legacy_overworld_structures:
		main_fortress = MAIN_FORTRESS.new()
		open_world.add_child(main_fortress)
		main_fortress.setup(open_world)
		open_world.set_wilderness_ground_exclusion(main_fortress.footprint)
		var clouds := preload("res://scripts/ridge_clouds.gd").new()
		clouds.name = "RidgeClouds"
		open_world.add_child(clouds)
		clouds.build(open_world,main_fortress)
	# The base mesh is authored looking up its local +Z exit, then turned
	# north to align it explicitly with the world and field atlas.
	open_world.base.rotation.y = PI
	open_world.sync_meridian_festival_origins()
	open_world.base.add_wing_lift()
	spawn_point = open_world.spawn_at_base()
	var origin: Vector3 = to_local(open_world.base.global_position)
	_deck_origin = origin + Vector3.UP * (open_world.base.DECK_TOP + 0.04)
	_build_surface_ramp_bounce()
	_bind_training_steel()
	for channel: String in ["floor_guide_lip","floor_guide_amber","floor_guide_cyan"]:
		mats[channel] = open_world.base.floor_guide_material(StringName(channel))
	if yield_frames:
		await get_tree().process_frame
	# Author gameplay fixtures inside the new shell; never instantiate the
	# old extended corridors, wall plates, or southern stealth course.
	hall_room = _section("PressureHall",0.0,to_local(open_world.base.new_hub_anchor(&"TrainingPlates"))-Vector3.UP*.05)
	for i in 12:
		var x := -5.8+float(i%4)*3.3
		var z := -8.8+floorf(float(i)/4.0)*3.2
		_plate(Vector3(x,1.1+float(i%3)*.31,z),Color("#81ede1"),75.0+float(i)*2.0)
	_pressure_runner(Vector3(0,3.5,-7.5),5.1,3.5,.18,Color("#74f0e4"),"01  /  SWEEP")
	_pressure_runner(Vector3(0,3.8,-3.2),5.6,2.72,3.27,Color("#f6b476"),"02  /  TRACK")
	_pressure_runner(Vector3(0,4.2,2.2),5.4,2.35,1.03,Color("#cb9cff"),"03  /  LEAD")
	_tick_pressure_runners(0)
	_label("TARGET PRACTICE  /  PLATE DRILL",Vector3(-7,3.7,-9.0),"#f6dfbd",37,.012)
	foundry_room = _section("SentryFoundry",0.0,to_local(open_world.base.new_hub_anchor(&"TrainingFoundry"))-Vector3.UP*.05)
	# Alternate between short cover and taller route blockers. The left
	# edge approach and the return dogleg stay clear.
	_cover(Vector3(2.3,1.08,1.6),Vector3(-3.4,.54,-3.7),"mint",true)
	_cover(Vector3(1.6,1.72,2.5),Vector3(3.9,.86,-4.7),"orange",true)
	_cover(Vector3(2.0,.82,1.5),Vector3(-5.5,.41,4.9),"mint",true)
	# Break the old tight grid across the full live floor, away from
	# the crate footprints, bench and the tutorial link.
	var live_spawns: Array[Vector2] = [
		Vector2(-9.6,-7.9),Vector2(-5.5,-6.1),Vector2(.4,-7.1),
		Vector2(7.1,-7.45),Vector2(9.1,-3.6),Vector2(-8.8,-1.4),
		Vector2(-2.8,.2),Vector2(-7.7,6.9),Vector2(6.45,7.35),Vector2(9.1,3.2),
	]
	for spot: Vector2 in live_spawns:
		_spawn_robot(Vector3(spot.x,.06,spot.y))
		var guard: CharacterBody3D = enemies.back()
		guard.arena_min_z=foundry_room.global_position.z-8.4
		guard.arena_max_z=foundry_room.global_position.z+8.4
	_label("COMBAT SIM  /  LIVE DRILL",Vector3(-7,3.7,-9.0),"#f6dfbd",37,.012)
	tutorial_room = _section("PortTutorial",0.0,to_local(open_world.base.new_hub_anchor(&"TrainingTutorial"))-Vector3.UP*.05)
	_solid("Reinforced cargo cube",Vector3(1.7,1.55,1.44),PORT_MANTLE_BLOCK,"slate",Vector3.ZERO,true,.085)
	var mantle_caption := _label(_port_mantle_text(),PORT_MANTLE_BLOCK+Vector3(0,.48,.726),
		"#f6dfbd",22,.009,Vector2(1.54,.18))
	mantle_caption.name = "PortMantleCaption"
	_solid("Movement drill block",Vector3(1.7,.68,2.0),Vector3(3.5,.34,-3.2),"slate")
	_solid("Movement drill low bar",Vector3(2.2,.28,.8),PORT_LOW_BAR,"slate")
	for near: bool in [true,false]:
		var face := _label(_port_crouch_text(),PORT_LOW_BAR+Vector3(0,0,.407 if near else -.407),
			"#f6dfbd",22,.009,Vector2(1.96,.19))
		face.name = "PortLowBarNearCaption" if near else "PortLowBarFarCaption"
		face.rotation.y = 0.0 if near else PI
		_signs.back().near_distance = 0.0
		_signs.back().clear_distance = .68
	# Static practice targets belong in the plate drill. Make this side
	# of the connected sim a movement exercise around the live dummies.
	_solid("Tutorial low cover north",Vector3(2.55,.78,1.25),Vector3(-7.3,.39,.1),"slate",Vector3.ZERO,true,.07)
	_solid("Tutorial offset cover south",Vector3(1.36,1.12,1.55),Vector3(4.85,.56,1.65),"slate",Vector3.ZERO,true,.07)
	var tutorial_spawn_points:=[Vector3(2.6,.07,5.5),Vector3(-7.15,.07,-5.9),Vector3(-6.25,.07,5.9),Vector3(6.35,.07,-6.20),Vector3(8.35,.07,6.70)]
	for i in tutorial_spawn_points.size():
		_spawn_tutorial_robot(tutorial_spawn_points[i],80.0+i*13.0,5.0+i*.4,-8.,8.,14.0)
		var scout: CharacterBody3D = tutorial_enemies.back()
		scout.arena_min_z=tutorial_room.global_position.z-8.4
		scout.arena_max_z=tutorial_room.global_position.z+8.4
	_build_port_tutorial_guide()
	_build_port_tutorial_practice()
	_build_port_tutorial_field_practice()
	_build_port_tutorial_controls_practice()
	_build_port_tutorial_relay_practice()
	_build_port_tutorial_light_practice()
	_build_port_tutorial_atlas_practice()
	_build_port_ladder()
	_tutorial_clear_label = _label("CLEAR THE LIVE-FIRE DRILL",Vector3(-6,3.8,7.5),"#defff3",36,.012)
	# The return pad and the physical exit are separate destinations.
	_label("BACK TO HUB",Vector3(8.2,2.7,5.0),"#f6dfbd",36,.012)
	# Mount the return cue on the inside of the real doorway transom.
	# The hub is half-turned relative to this world-aligned room,
	# so the indoor-facing direction here is local +X.
	var tutorial_exit := _label("ATRIUM EXIT",Vector3(-14.72,3.84,1.0),"#f6dfbd",36,.012,Vector2(2.82,.36))
	tutorial_exit.name = "TutorialExitCaption"
	tutorial_exit.rotation.y = PI*.5
	_room_parent = self
	_room_transform = Transform3D.IDENTITY
	_flush_batches()
	tutorial_door = null
	_mount_port_garage("TargetPracticeGarageShutter",Vector3(-87.0,11.0,-35.0),PI*.5)
	_mount_port_garage("CenterBaySideGarageShutter",Vector3(-100.0,11.0,24.0),0.0,true)

const PORT_GUIDE_TITLES := ["01 / MOVEMENT","02 / CONTROLS","03 / COMBAT SIM",
	"04 / NAVIGATION","05 / FIELD GEAR","06 / PLAYTEST"]
const PORT_GUIDE_DESKTOP := [
	"WASD MOVE   SHIFT RUN   Q DASH\nSPACE DOUBLE JUMP / HOLD CLIMB\nCTRL / C CROUCH; RUN THEN SLIDE",
	"LMB FIRE   RMB AIM   R RELOAD\nI INSPECT   Z CYCLE SCOPE ZOOM\n1–4 EQUIP; HOLD MIDDLE FOR WHEEL",
	"F CLOSE-RANGE ACTION\nG HOLD / RELEASE; DOUBLE G ROLL\nCHARGE SUPER IN COMBAT; TAB USE",
	"M ATLAS: PIN OR FAST TRAVEL\nX INTERACT: DOORS, LIFTS, RELAYS\nPRACTICE: ATLAS AND RELAY PANELS",
	"E TAP TO USE; HOLD FOR TOOLS\nH BINOCULARS   Z OPTICS ZOOM\nJ SKIP RADIO   B KIT   V USE GEAR",
	"N TAP TO MARK; HOLD TO REPORT\nESC TO PAUSE AND OPEN SETTINGS\nRETURN PAD SENDS YOU TO ATRIUM",
]
const PORT_GUIDE_TOUCH := [
	"LEFT STICK MOVE   RIGHT DRAG LOOK\nRUN / DASH   JUMP TWICE / HOLD TO CLIMB\nHOLD SLIDE TO CROUCH OR SLIDE",
	"TOUCH FIRE   AIM   LOAD\nTAP SWAP TO CYCLE EQUIPMENT\nZOOM APPEARS WITH A SCOPE",
	"TAP MELEE FOR CLOSE ACTION\nHOLD / RELEASE NADE\nCHARGE IN COMBAT; TAP SUPER",
	"TAP MAP; TAP WAYPOINT TO SELECT\nUSE: DOORS, LIFTS AND RELAYS\nPRACTICE: ATLAS AND RELAY PANELS",
	"TOOLS: TAP / HOLD   HOLD KIT\nOPTICS THEN ZOOM   SKIP RADIO\nGEAR USE WHEN UNLOCKED",
	"PAUSE: PLAYTEST REPORT\nOPEN SETTINGS IN THE PAUSE MENU\nRETURN PAD SENDS YOU TO ATRIUM",
]
var _port_touch_guide := false
var _port_crouch_toggle := false

func set_port_crouch_toggle(enabled: bool) -> void:
	if _port_crouch_toggle==enabled:
		return
	_port_crouch_toggle = enabled
	set_port_touch_guide(_port_touch_guide)

func _port_guide_card(index: int) -> String:
	var guide := PORT_GUIDE_TOUCH if _port_touch_guide else PORT_GUIDE_DESKTOP
	var instruction: String = guide[index]
	if index==0 and _port_crouch_toggle:
		if _port_touch_guide:
			return instruction.replace("HOLD SLIDE TO CROUCH OR SLIDE","TAP SLIDE TO TOGGLE CROUCH")
		return instruction.replace("CTRL / C CROUCH","CTRL / C TOGGLE CROUCH")
	return instruction

func set_port_touch_guide(enabled: bool) -> void:
	_port_touch_guide = enabled
	_update_port_tutorial_controls_practice()
	_update_port_tutorial_field_practice()
	_update_port_tutorial_relay_practice()
	_update_port_tutorial_atlas_practice()
	_update_port_light_hint()
	_update_port_ladder_caption()
	if not is_instance_valid(tutorial_room):
		return
	for i in PORT_GUIDE_TITLES.size():
		var card := tutorial_room.get_node_or_null("CoreTutorialBody%d"%i) as Label3D
		if card!=null:
			card.text = _port_guide_card(i)
			SignFit.fit(card,Vector2(3.45,.68))
	for id: String in ["PortLowBarNearCaption","PortLowBarFarCaption"]:
		var face := tutorial_room.get_node_or_null(id) as Label3D
		if face!=null:
			face.text = _port_crouch_text()
			SignFit.fit(face,Vector2(1.96,.19))

	var ledge := tutorial_room.get_node_or_null("PortMantleCaption") as Label3D
	if ledge!=null:
		ledge.text = _port_mantle_text()
		SignFit.fit(ledge,Vector2(1.54,.18))

func _port_mantle_text() -> String:
	return "STICK FORWARD + HOLD JUMP" if _port_touch_guide else "HOLD JUMP + FORWARD TO TOP OUT"

func _port_crouch_text() -> String:
	if _port_crouch_toggle:
		return "TAP SLIDE TO TOGGLE CROUCH" if _port_touch_guide else "CTRL / C TO TOGGLE CROUCH"
	return "HOLD SLIDE TO CROUCH" if _port_touch_guide else "CTRL / C TO CROUCH"

# The same fitted plaques describe the active controls without changing
# the floor, obstacles, spawn, doorway, paths or progression.
func _build_port_tutorial_guide() -> void:
	for i in PORT_GUIDE_TITLES.size():
		var x := -10.0+float(i)*4.0
		var center := Vector3(x,2.30,-9.71)
		_trim(Vector3(3.75,1.32,.10),center,"dark")
		_trim(Vector3(3.65,.044,.04),center+Vector3(0,.64,.056),"foundation")
		var title := _label(PORT_GUIDE_TITLES[i],center+Vector3(0,.388,.075),"#f6dfbd",34,.012,Vector2(3.45,.34))
		var body := _label(_port_guide_card(i),center+Vector3(0,-.19,.075),"#def8ee",25,.012,Vector2(3.45,.68))
		title.name = "CoreTutorialTitle%d"%i
		body.name = "CoreTutorialBody%d"%i


# Feedback observes completed moves, never intercepts inputs or locks exits.
func _build_port_tutorial_practice() -> void:
	var at := Vector3(-8.0,3.55,-9.70)
	_trim(Vector3(6.65,.70,.10),at,"dark")
	var label := _label("",at+Vector3(0,0,.083),"#f6dfbd",29,.012,Vector2(6.35,.46))
	label.name = "PortMovementPractice"
	_tutorial_practice = label
	_update_port_tutorial_practice()

func _update_port_tutorial_practice() -> void:
	if not is_instance_valid(_tutorial_practice):
		return
	var entries := PackedStringArray()
	var labels := ["AIR JUMP", "DASH", "SLIDE", "CLIMB", "CROUCH", "TOP OUT"]
	for i in labels.size():
		entries.append(("%s ✓" if (_tutorial_practice_flags & (1<<i))!=0 else "%s ○") % labels[i])
	_tutorial_practice.text = "PRACTICE  /  "+"   ".join(entries)
	SignFit.fit(_tutorial_practice,Vector2(6.28,.44))

func _track_port_tutorial_practice(at: Vector3,zone: int) -> void:
	if zone!=RangeId.TUTORIAL or _tutorial_practice_flags==PORT_MOVEMENT_MASK or not (_player is CharacterBody3D):
		return
	if not ("active" in _player and "_air_jumps_used" in _player and _player.active) or _player.motorcycle_active:
		return
	# The board tracks moves made on the live Port Tutorial floor or
	# against its climbable blocks, not elsewhere on the carrier.
	var local := tutorial_room.to_local(at)
	if local.y<-.15 or local.y>5.2:
		return
	var next := _tutorial_practice_flags
	if _player._air_jumps_used>0 and not _player.is_on_floor():
		next |= 1
	if _player._dash_remaining>0.0:
		next |= 2
	if _player.is_sliding and _player.is_on_floor():
		next |= 4
	if _player.is_wall_climbing:
		next |= 8
	# Count the fitted bar itself, not an unrelated crouch or slide.
	if _player.is_crouched and not _player.is_sliding and _player.is_on_floor() and absf(local.y)<.14 \
		and absf(local.x-PORT_LOW_BAR.x)<.76 and absf(local.z-PORT_LOW_BAR.z)<.29:
		next |= 16
	if next!=_tutorial_practice_flags:
		_tutorial_practice_flags=next
		_update_port_tutorial_practice()


# Credit the landmark only once the real traversal has reached solid footing.
func record_port_mantle(at: Vector3) -> void:
	if not is_instance_valid(tutorial_room) or (_tutorial_practice_flags & PORT_MANTLE_BIT)!=0 \
			or zone_at(at)!=RangeId.TUTORIAL:
		return
	var local := tutorial_room.to_local(at)
	if absf(local.x-PORT_MANTLE_BLOCK.x)>.81 or absf(local.z-PORT_MANTLE_BLOCK.z)>.68 \
			or absf(local.y-PORT_MANTLE_BLOCK.y*2.0)>.09:
		return
	_tutorial_practice_flags |= PORT_MANTLE_BIT
	_update_port_tutorial_practice()


func _build_port_tutorial_field_practice() -> void:
	var at := Vector3(1.0,3.55,-9.70)
	_trim(Vector3(8.65,.70,.10),at,"dark")
	_tutorial_field_practice = _label("",
		at+Vector3(0,0,.083),"#f6dfbd",29,.012,Vector2(8.35,.46))
	_tutorial_field_practice.name = "PortFieldPractice"
	_update_port_tutorial_field_practice()

func record_port_field_practice(at: Vector3,flags: int) -> void:
	if flags==0 or _tutorial_field_flags==TUTORIAL_FIELD_MASK or zone_at(at)!=RangeId.TUTORIAL:
		return
	var next := _tutorial_field_flags | (flags & TUTORIAL_FIELD_MASK)
	if next!=_tutorial_field_flags:
		_tutorial_field_flags=next
		_update_port_tutorial_field_practice()

func _update_port_tutorial_field_practice() -> void:
	if not is_instance_valid(_tutorial_field_practice):
		return
	var entries := PackedStringArray()
	var labels := ["ATLAS", "GEAR WHEEL", "TOOLS", "BINOCS", "OPTICS ZOOM"]
	if _port_touch_guide:
		labels = ["MAP", "HOLD KIT", "TOOLS", "OPTICS", "ZOOM"]
	for i in labels.size():
		entries.append(("%s ✓" if (_tutorial_field_flags & (1<<i))!=0 else "%s ○") % labels[i])
	_tutorial_field_practice.text = "FIELD LAB  /  "+"     ".join(entries)
	SignFit.fit(_tutorial_field_practice,Vector2(8.35,.46))


func _build_port_tutorial_controls_practice() -> void:
	var at := Vector3(9.31,3.55,-9.70)
	_trim(Vector3(7.52,.70,.10),at,"dark")
	_tutorial_controls_practice = _label("",at+Vector3(0,0,.083),"#f6dfbd",29,.012,Vector2(7.22,.46))
	_tutorial_controls_practice.name = "PortControlsPractice"
	_update_port_tutorial_controls_practice()

func record_port_controls_practice(at: Vector3,flags: int) -> void:
	if flags==0 or zone_at(at)!=RangeId.TUTORIAL:
		return
	if _port_touch_guide:
		var touch_next := _tutorial_touch_controls_flags | (flags & 7)
		if touch_next!=_tutorial_touch_controls_flags:
			_tutorial_touch_controls_flags=touch_next
			_update_port_tutorial_controls_practice()
	else:
		var desktop_next := _tutorial_controls_flags | (flags & 7)
		if desktop_next!=_tutorial_controls_flags:
			_tutorial_controls_flags=desktop_next
			_update_port_tutorial_controls_practice()

func _update_port_tutorial_controls_practice() -> void:
	if not is_instance_valid(_tutorial_controls_practice):
		return
	var entries := PackedStringArray()
	var labels := ["SWAP", "AIM", "LOAD"] if _port_touch_guide else ["WHEEL", "AIM", "INSPECT"]
	var flags := _tutorial_touch_controls_flags if _port_touch_guide else _tutorial_controls_flags
	for i in labels.size():
		entries.append(("%s ✓" if (flags & (1<<i))!=0 else "%s ○") % labels[i])
	_tutorial_controls_practice.text = "HANDLING  /  "+"     ".join(entries)
	SignFit.fit(_tutorial_controls_practice,Vector2(7.22,.46))

# A wall-mounted rehearsal only: no relay IDs, inventory, saves or network.
func _build_port_tutorial_relay_practice() -> void:
	var at := TUTORIAL_RELAY_LOCAL
	_trim(Vector3(3.30,.76,.11),at,"dark")
	_trim(Vector3(.034,.62,.03),at+Vector3(-1.58,0,.062),"foundation")
	_trim(Vector3(.034,.62,.03),at+Vector3(1.58,0,.062),"foundation")
	var title := _label("RELAY PRACTICE  /  SIMULATION",at+Vector3(0,.177,.080),"#f6dfbd",27,.012,Vector2(3.0,.25))
	title.name = "PortRelayPracticeTitle"
	# Practice is read from arm's length, unlike the oversized plaques.
	_signs.back().near_distance = 0.0
	_signs.back().clear_distance = .66
	_tutorial_relay_display = _label("",at+Vector3(0,-.146,.080),"#defff3",23,.012,Vector2(3.0,.23))
	_tutorial_relay_display.name = "PortRelayPracticeDisplay"
	_signs.back().near_distance = 0.0
	_signs.back().clear_distance = .66
	_update_port_tutorial_relay_practice()

func port_tutorial_relay_prompt(feet: Vector3, look: Vector3) -> String:
	if _tutorial_relay_stage>=2 or not is_instance_valid(_tutorial_relay_display) or zone_at(feet)!=RangeId.TUTORIAL:
		return ""
	var standing := tutorial_room.to_local(feet)
	var approach := Vector2(TUTORIAL_RELAY_LOCAL.x-standing.x,TUTORIAL_RELAY_LOCAL.z-standing.z)
	if standing.y<-.2 or standing.y>1.0 or approach.y>-.38 or approach.length_squared()>5.76:
		return ""
	var horizontal_look := Vector2(look.x,look.z)
	var toward := tutorial_room.global_basis*Vector3(approach.x,0,approach.y)
	if horizontal_look.normalized().dot(Vector2(toward.x,toward.z).normalized())<.71:
		return ""
	return "Tune training relay" if _tutorial_relay_stage==0 else "Transmit practice signal"

func use_port_tutorial_relay(feet: Vector3, look: Vector3) -> bool:
	if port_tutorial_relay_prompt(feet,look).is_empty():
		return false
	_tutorial_relay_stage += 1
	_update_port_tutorial_relay_practice()
	_play_port_tutorial_relay_cue()
	return true

func _stop_port_tutorial_relay_cue() -> void:
	if is_instance_valid(_tutorial_relay_voice):
		_tutorial_relay_voice.stop()
		_tutorial_relay_voice.queue_free()
		_tutorial_relay_voice = null

func _play_port_tutorial_relay_cue() -> void:
	_stop_port_tutorial_relay_cue()
	var cue := &"practice_relay_tune" if _tutorial_relay_stage==1 else &"practice_relay_ack"
	var at := tutorial_room.to_global(TUTORIAL_RELAY_LOCAL+Vector3.BACK*.12)
	_tutorial_relay_voice = FieldAudio.spatial(tutorial_room,cue,at,-14.0,6.0)
	if is_instance_valid(_tutorial_relay_voice):
		_tutorial_relay_voice.unit_size = 1.4

func _update_port_tutorial_relay_practice() -> void:
	if not is_instance_valid(_tutorial_relay_display):
		return
	var use := "TAP USE" if _port_touch_guide else "PRESS X"
	_tutorial_relay_display.text = ["OFFLINE  /  %s TO TUNE"%use,
		"LINK TUNED  /  %s TO SEND"%use,"PRACTICE SIGNAL ACKNOWLEDGED"][clampi(_tutorial_relay_stage,0,2)]
	SignFit.fit(_tutorial_relay_display,Vector2(3.0,.23))

# This wall target listens to the real light; it never changes the
# equipped utility, saves a result, or imposes another completion gate.
func _build_port_tutorial_light_practice() -> void:
	var at := TUTORIAL_LIGHT_PANEL
	_trim(Vector3(3.36,.80,.10),at,"dark")
	_trim(Vector3(.38,.38,.035),TUTORIAL_LIGHT_MARK+Vector3.FORWARD*.016,"slate",Vector3(0,0,PI*.25))
	_trim(Vector3(.22,.22,.022),TUTORIAL_LIGHT_MARK,"foundation",Vector3(0,0,PI*.25))
	var caption := at+Vector3(.29,0,.077)
	var title := _label("FIELD LIGHT  /  PRACTICE",caption+Vector3.UP*.215,"#f6dfbd",23,.012,Vector2(2.55,.23))
	title.name = "PortLightPracticeTitle"
	_signs.back().near_distance = 0.0
	_signs.back().clear_distance = .66
	_tutorial_light_hint = _label("",caption+Vector3.UP*.006,"#defff3",20,.012,Vector2(2.55,.20))
	_tutorial_light_hint.name = "PortLightPracticeHint"
	_update_port_light_hint()
	_signs.back().near_distance = 0.0
	_signs.back().clear_distance = .66
	_tutorial_light_display = _label("",caption-Vector3.UP*.216,"#defff3",20,.012,Vector2(2.55,.20))
	_tutorial_light_display.name = "PortLightPracticeDisplay"
	_signs.back().near_distance = 0.0
	_signs.back().clear_distance = .66
	_update_port_tutorial_light_practice()

func _update_port_light_hint() -> void:
	if not is_instance_valid(_tutorial_light_hint):
		return
	_tutorial_light_hint.text = "HOLD TOOLS: SELECT FLASHLIGHT" if _port_touch_guide else "HOLD E: SELECT FLASHLIGHT"
	SignFit.fit(_tutorial_light_hint,Vector2(2.55,.20))


func track_port_tutorial_light(delta: float, light: SpotLight3D, walker: CharacterBody3D, permitted: bool) -> void:
	if _tutorial_light_done or not is_instance_valid(_tutorial_light_display):
		return
	if not permitted or not is_instance_valid(light) or not light.is_visible_in_tree() \
			or not is_instance_valid(walker) or zone_at(walker.global_position)!=RangeId.TUTORIAL:
		_tutorial_light_focus = 0.0
		return
	var target := tutorial_room.to_global(TUTORIAL_LIGHT_MARK+Vector3.BACK*.015)
	var offset := target-light.global_position
	var distance := offset.length()
	# Nearby only, with the beam actually centered on the physical disc.
	# Just toggling a light on somewhere in the room is not completion.
	if distance<.30 or distance>minf(7.0,light.spot_range) or (-light.global_basis.z).normalized().dot(offset/distance)<.993:
		_tutorial_light_focus = 0.0
		return
	var query := PhysicsRayQueryParameters3D.create(light.global_position,target,1,[walker.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		_tutorial_light_focus = 0.0
		return
	_tutorial_light_focus += minf(delta,.10)
	if _tutorial_light_focus>=TUTORIAL_LIGHT_DWELL:
		_tutorial_light_focus = 0.0
		_tutorial_light_done = true
		_update_port_tutorial_light_practice()

func _update_port_tutorial_light_practice() -> void:
	if not is_instance_valid(_tutorial_light_display):
		return
	_tutorial_light_display.text = "MARK CONFIRMED" if _tutorial_light_done else "TAP TOOLS; LIGHT THE MARK"
	SignFit.fit(_tutorial_light_display,Vector2(2.55,.20))

func _build_port_tutorial_atlas_practice() -> void:
	var at := TUTORIAL_ATLAS_PANEL
	_trim(Vector3(3.36,.80,.10),at,"dark")
	var title := _label("ATLAS  /  PRACTICE",at+Vector3(0,.215,.077),"#f6dfbd",23,.012,Vector2(3.02,.23))
	title.name = "PortAtlasPracticeTitle"
	_signs.back().near_distance = 0.0
	_signs.back().clear_distance = .66
	_tutorial_atlas_hint = _label("",at+Vector3(0,.006,.077),"#defff3",20,.012,Vector2(3.02,.20))
	_tutorial_atlas_hint.name = "PortAtlasPracticeHint"
	_signs.back().near_distance = 0.0
	_signs.back().clear_distance = .66
	_tutorial_atlas_display = _label("",at+Vector3(0,-.216,.077),"#defff3",20,.012,Vector2(3.02,.20))
	_tutorial_atlas_display.name = "PortAtlasPracticeDisplay"
	_signs.back().near_distance = 0.0
	_signs.back().clear_distance = .66
	_update_port_tutorial_atlas_practice()

func can_practice_port_atlas(at: Vector3) -> bool:
	if _tutorial_atlas_stage>=2 or not is_instance_valid(_tutorial_atlas_display) or zone_at(at)!=RangeId.TUTORIAL:
		return false
	var local := tutorial_room.to_local(at)
	var offset := Vector2(local.x-TUTORIAL_ATLAS_PANEL.x,local.z-TUTORIAL_ATLAS_PANEL.z)
	return local.y>=-.2 and local.y<=1.0 and offset.y>=.40 and offset.length_squared()<=9.0

func record_port_atlas_practice(at: Vector3, closing: bool, permitted: bool) -> void:
	if _tutorial_atlas_stage>=2 or not is_instance_valid(_tutorial_atlas_display):
		return
	var near_panel := permitted and can_practice_port_atlas(at)
	var next := _tutorial_atlas_stage
	if closing:
		if next==1:
			next = 2 if near_panel else 0
	elif near_panel:
		next = 1
	if next!=_tutorial_atlas_stage:
		_tutorial_atlas_stage = next
		_update_port_tutorial_atlas_practice()

func _update_port_tutorial_atlas_practice() -> void:
	if not is_instance_valid(_tutorial_atlas_display):
		return
	if is_instance_valid(_tutorial_atlas_hint):
		_tutorial_atlas_hint.text = "TAP MAP, THEN TAP A WAYPOINT" if _port_touch_guide else "PRESS M, THEN LEFT OR RIGHT"
		SignFit.fit(_tutorial_atlas_hint,Vector2(3.02,.20))
	var finish := "TAP CLOSE" if _port_touch_guide else "PRESS M AGAIN"
	_tutorial_atlas_display.text = ["HIGHLIGHT A WAYPOINT", "%s  /  NO TRAVEL"%finish,
		"WAYPOINT FOUND"][clampi(_tutorial_atlas_stage,0,2)]
	SignFit.fit(_tutorial_atlas_display,Vector2(3.02,.20))


func _build_port_ladder() -> void:
	_solid("PortLadderLanding",Vector3(1.80,.24,2.44),PORT_LADDER_AT+Vector3(0,PORT_LADDER_RISE-.12,-1.63),"slate")
	for side: float in [-1.0,1.0]:
		_trim(Vector3(.066,2.0,.078),PORT_LADDER_AT+Vector3(.44*side,1.0,-.16),"dark")
		for brace: float in [.39,1.42]:
			_trim(Vector3(.10,.075,.33),PORT_LADDER_AT+Vector3(.44*side,brace,-.28),"dark")
	for i in 8:
		_trim(Vector3(.86,.044,.086),PORT_LADDER_AT+Vector3(0,.26+float(i)*.27,-.16),"foundation")
	for side: float in [-1.0,1.0]:
		_trim(Vector3(.06,.12,2.13),PORT_LADDER_AT+Vector3(.84*side,PORT_LADDER_RISE,-1.64),"foundation")
	_port_ladder = Marker3D.new()
	_port_ladder.name = "PortPracticeLadder"
	_port_ladder.position = PORT_LADDER_AT
	_port_ladder.set_meta(&"rise",PORT_LADDER_RISE)
	_port_ladder.set_meta(&"north_approach_only",true)
	_port_ladder.set_meta(&"mount_half_width",.46)
	_port_ladder.set_meta(&"rung_origin",Vector3(0,.26,-.16))
	_port_ladder.set_meta(&"rung_spacing",.27)
	_port_ladder.set_meta(&"rung_count",8)
	tutorial_room.add_child(_port_ladder)
	_port_ladder.add_to_group(&"relay_ladder")
	_port_ladder_caption = _label("",PORT_LADDER_AT+Vector3(0,2.55,-.39),"#defff3",28,.012,Vector2(2.68,.24))
	_port_ladder_caption.name = "PortLadderPracticeCaption"
	_signs.back().near_distance = 0.0
	_signs.back().clear_distance = .66
	_update_port_ladder_caption()

func _update_port_ladder_caption() -> void:
	if not is_instance_valid(_port_ladder_caption):
		return
	var start := "PUSH LEFT STICK UP" if _port_touch_guide else "HOLD W"
	var moving := "KEEP STICK UP" if _port_touch_guide else "KEEP HOLDING W"
	_port_ladder_caption.text = ["LADDER  /  "+start,"CLIMBING  /  "+moving,"LANDING REACHED"][_port_ladder_stage]
	SignFit.fit(_port_ladder_caption,Vector2(2.68,.24))

func _set_port_ladder_stage(value: int) -> void:
	if value!=_port_ladder_stage:
		_port_ladder_stage = value
		_update_port_ladder_caption()

func _track_port_ladder(at: Vector3,zone: int) -> void:
	if _port_ladder_stage>=2 or not is_instance_valid(_port_ladder) or not _player.has_method(&"relay_ladder_for_pose"):
		return
	if zone!=RangeId.TUTORIAL or not bool(_player.get(&"active")) or bool(_player.get(&"motorcycle_active")):
		_set_port_ladder_stage(0)
		return
	var mount: Marker3D = _player.call(&"relay_ladder_for_pose")
	if mount==_port_ladder:
		_set_port_ladder_stage(1)
	elif _port_ladder_stage==1 and not bool(_player.get(&"is_ladder_climbing")) and (_player as CharacterBody3D).is_on_floor():
		var local := tutorial_room.to_local(at)-PORT_LADDER_AT
		if absf(local.y-PORT_LADDER_RISE)<.14 and absf(local.x)<.76 and local.z<-.60 and local.z>-2.65:
			_set_port_ladder_stage(2)
		elif local.y<.28 or absf(local.x)>1.1 or local.z<-2.95 or local.z>.85:
			_set_port_ladder_stage(0)


func _mount_port_garage(shutter_name: String, mount_at: Vector3, yaw: float, full_header:=false) -> AnimatableBody3D:
	var mount := Node3D.new()
	mount.name = shutter_name+"Mount"
	mount.position = mount_at
	mount.rotation.y = yaw
	open_world.base._new_hub.get_node("PortTraining").add_child(mount)

	# The fixed header conceals the raised leaf below the existing lintel
	# and roof. Leave a 3.2 m clear opening instead of filling the tall bay.
	var header := StaticBody3D.new()
	header.name = shutter_name+"Header"
	header.position.y = 5.02 if full_header else 4.53
	header.collision_layer = 1
	header.collision_mask = 0
	mount.add_child(header)
	var header_shape := BoxShape3D.new()
	header_shape.size = Vector3(10.12,3.65 if full_header else 2.67,.63)
	var header_collision := CollisionShape3D.new()
	header_collision.shape = header_shape
	header.add_child(header_collision)
	# Use the same clean steel as the shutter, not the weathered foundation.
	_door_mesh(header,header_shape.size,Vector3.ZERO,"garage_clean_steel")
	# Close the narrow seam above the original fixed lintel (17.56 m)
	# up to the room roof underside (17.74 m). Keep the moving leaf clear.
	if not full_header:
		var top:=StaticBody3D.new()
		top.name=shutter_name+"UpperClosure"
		top.position.y=6.65
		top.collision_layer=1
		top.collision_mask=0
		mount.add_child(top)
		var top_shape:=BoxShape3D.new()
		# The structural lintel cap behind this clean trim is .45m deep.
		# A distinct 2cm face on either side avoids coplanar steel and
		# ambiguous equal-distance physics hits without lowering the opening.
		top_shape.size=Vector3(10.12,.20,.49)
		var top_collision:=CollisionShape3D.new()
		top_collision.shape=top_shape
		top.add_child(top_collision)
		_door_mesh(top,top_shape.size,Vector3.ZERO,"garage_clean_steel")

	var leaf := AnimatableBody3D.new()
	leaf.name = shutter_name
	leaf.position.y = 1.60
	leaf.collision_layer = 1
	leaf.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(10.025,3.23,.25)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	leaf.add_child(hit)
	mount.add_child(leaf)
	_door_mesh(leaf,shape.size,Vector3.ZERO,"garage_clean_steel")
	for index in 6:
		_door_mesh(leaf,Vector3(9.95,.045,.267),Vector3(0,-1.25+index*.5,0),"garage_dark_seam")
	for x: float in [-4.68,4.68]:
		_door_mesh(leaf,Vector3(.075,3.14,.28),Vector3(x,0,0),"orange_paint")
	_door_mesh(leaf,Vector3(9.95,.075,.28),Vector3(0,-1.54,0),"garage_clean_steel")
	var lift := LiftDoor.new()
	lift.body = leaf
	lift.closed_y = leaf.position.y
	lift.lift_travel = 3.28
	lift.garage_foley = true
	lift.garage_header = header
	_doors.append(lift)
	return leaf

func _section(label_text: String,yaw: float,at: Vector3) -> Node3D:
	var section := Node3D.new()
	section.name = label_text
	_room_transform = Transform3D(Basis(Vector3.UP,yaw),at)
	section.transform = _room_transform
	add_child(section)
	_room_parent = section
	return section

func _recessed_floor_guide(at: Vector3,length: float,along_x: bool,channel: String) -> void:
	# Match the Atrium profile: narrow floating-free lens between two
	# higher steel lips. These are visuals, never collision geometry.
	var rim_width := .035
	var lens_width := .097 if channel=="floor_guide_amber" else .099
	var offset := MERIDIAN_BASE.DECK_TOP+.04
	for edge: float in [-1.0,1.0]:
		var rim_at := at+Vector3(0,MERIDIAN_BASE.FLOOR_GUIDE_LIP_Y-offset-.010,0)
		rim_at += Vector3(0,0,edge*.071) if along_x else Vector3(edge*.071,0,0)
		_trim(Vector3(length,.020,rim_width) if along_x else Vector3(rim_width,.020,length),rim_at,"floor_guide_lip")
	var lens_at := at+Vector3(0,MERIDIAN_BASE.FLOOR_GUIDE_LENS_Y-offset,0)
	_trim(Vector3(length,.010,lens_width) if along_x else Vector3(lens_width,.010,length),lens_at,channel)

func _join_deck(a: float,b: float,deck: Vector3,label_text: String) -> void:
	var span := b-a
	var x := (a+b)*0.5
	var z := deck.z
	var y := deck.y
	var link_floor := _solid("Pressurized link deck",Vector3(span,0.38,13.5),Vector3(x,y-0.23,z),"floor_alt")
	if not label_text.is_empty():
		# Keep the overlapping walkable volumes, but give the two coplanar
		# floor surfaces a shared edge so they never fight for the same pixel.
		var wall_edge := signf(x-deck.x)*MERIDIAN_BASE.ATRIUM_DECK_HALF_X+deck.x
		var hall_edge := deck.x+PRESSURE_HALL_X+FLOOR_CENTER_Z+FLOOR_LENGTH*.5
		var mesh_start := wall_edge if x>deck.x else maxf(a,hall_edge)
		var mesh_end := b if x>deck.x else wall_edge
		var visual := link_floor.get_child(1) as MeshInstance3D
		(visual.mesh as BoxMesh).size.x = mesh_end-mesh_start
		visual.position.x = (mesh_start+mesh_end)*.5-x
		# The station finish is world-projected, so grain and shading
		# continue through the seam until the far room's own threshold.
		visual.material_override = (open_world.base.side_portal_tread_material() if x<deck.x
			else open_world.base.side_portal_deck_material())
	_solid("Pressurized link canopy",Vector3(span,LINK_CANOPY_THICKNESS,LINK_CANOPY_WIDTH),Vector3(x,y+LINK_CANOPY_Y,z),"slate")
	for side: float in [-1.0,1.0]:
		_solid("Pressurized link outer frame",Vector3(span,0.92,0.36),Vector3(x,y+0.46,z+side*6.7),"slate")
		_solid("Pressurized link upper frame",Vector3(span,0.46,0.36),Vector3(x,y+6.37,z+side*6.7),"slate")
		_solid("Pressurized link guard glass",Vector3(span,5.26,0.16),Vector3(x,y+3.55,z+side*6.7),"window")
		# Start at the finished Atrium deck channel, not the hidden
		# collision overlap at the edge of either room.
		var guide_a := a
		var guide_b := b
		if label_text.begins_with("WEST"):
			guide_a = deck.x+PRESSURE_HALL_X+13.5
			guide_b = deck.x-26.5
		elif label_text.begins_with("EAST"):
			guide_a = deck.x+26.5
			guide_b = deck.x+33.19
		else:
			guide_a = a+.35
			guide_b = b-.35
		_recessed_floor_guide(Vector3((guide_a+guide_b)*.5,y,z+side*4.60),guide_b-guide_a,true,"floor_guide_amber")
		if label_text.is_empty():
			_trim(Vector3(span,.087,.28),Vector3(x,y+1.0,z+side*6.48),"mint")
			_trim(Vector3(span,.033,.25),Vector3(x,y+6.40,z+side*1.28),"lum")
		else:
			# Kick strips share the entry jamb's .48 m datum instead of
			# stopping halfway up the glazing when the rooms meet.
			_trim(Vector3(span,.16,.22),Vector3(x,y+.48,z+side*6.57),"foundation")
			_trim(Vector3(span,.052,.038),Vector3(x,y+.48,z+side*6.445),"mint")
	if not label_text.is_empty():
		var branch := signf(x-deck.x)
		var landing := Vector3(deck.x+branch*31.72,y,z)
		# Continue an actual ceiling service run through the opening. Its
		# enclosure belongs to both rooms; no canopy or collider is moved.
		_pressure_service_run(Vector3(deck.x+branch*31.67,y,z),11.60,PI*.5,6.27)
		_pressure_link_header(landing,PI*.5*branch)
	_omni(Vector3(x,y+5.15,z),Color("#c2ffef"),0.65,10.5)

# Two identical recessed diffuser channels with one steel housing each.
# The geometries use existing Shell batches and the existing day/night lens.
func _pressure_service_run(center: Vector3, length: float, yaw: float, height: float) -> void:
	var across := Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var angles := Vector3(0,yaw,0)
	for side: float in [-1.0,1.0]:
		var track := center+across*side*1.28+Vector3.UP*height
		_trim(Vector3(.44,.17,length),track+Vector3.UP*.142,"slate",angles)
		for rim: float in [-1.0,1.0]:
			_trim(Vector3(.087,.045,length),track+across*rim*.153,"foundation",angles)
		_trim(Vector3(.118,.016,length-.045),track+Vector3.UP*.028,"lum",angles)

func _pressure_link_header(center: Vector3, yaw: float) -> void:
	var angles := Vector3(0,yaw,0)
	var ahead := Vector3.BACK.rotated(Vector3.UP,yaw)
	var face := center+Vector3.UP*5.87
	_trim(Vector3(5.48,.52,.35),face,"slate",angles)
	_trim(Vector3(5.48,.035,.36),face-Vector3.UP*.215,"foundation",angles)
	# The large Atrium-facing portals already identify their destinations.
	# The connector needs a sign only for players coming back.
	var back := _label("ATRIUM",face+ahead*.181,"#e4fff6",36,.012,Vector2(5.15,.40))
	back.name = "PressureLinkAtrium"
	back.rotation.y = yaw

func surface_portal_light_mix(world_position: Vector3, _zone: int) -> float:
	if not is_instance_valid(open_world) or not is_instance_valid(open_world.base):
		return -1.0
	var base:Node3D=open_world.base
	var hub:Node3D=base._new_hub
	if not is_instance_valid(hub):
		return -1.0
	var local:=hub.to_local(world_position)
	# The exposed port roof shoulder and the two inboard race supports
	# overlap the lower deck's rectangular HUD zone. A recorded descent
	# from the roof onto the z=18 support briefly inherited indoor light.
	# Use a bounded spatial blend independent of that HUD classification.
	var truss_z:=absf(absf(local.z)-18.0)
	if local.x>=-71.0 and local.x<=-57.0 and truss_z<4.5 and local.y>=14.0 and local.y<=24.0:
		var zone_mix:=1.0 if _zone in [RangeId.EXTERIOR,RangeId.WORLD,RangeId.RACETRACK] else 0.0
		var influence:=smoothstep(-71.0,-68.0,local.x)*(1.0-smoothstep(2.0,4.5,truss_z))*smoothstep(14.0,15.5,local.y)
		var exposed:=maxf(smoothstep(-69.0,-66.5,local.x),smoothstep(17.5,18.65,local.y))
		return lerpf(zone_mix,exposed,influence)
	# The starboard truss foot crosses the 65.38 m lower keel rim at the
	# height of the recorded lighting snap. Fade across exposed air into
	# the sheltered deck without using its binary HUD boundary at that seam.
	if local.x>62.0 and local.x<72.0 and truss_z<4.0 and local.y>11.9 and local.y<18.8:
		var zone_mix:=1.0 if _zone in [RangeId.EXTERIOR,RangeId.WORLD,RangeId.RACETRACK] else 0.0
		var weight:float=(1.0-smoothstep(2.0,4.0,truss_z))*smoothstep(11.9,13.3,local.y)
		weight*=smoothstep(62.0,63.5,local.x)*(1.0-smoothstep(70.75,72.0,local.x))
		weight*=1.0-smoothstep(17.5,18.8,local.y)
		var shelter:=smoothstep(63.75,69.0,local.x)*(1.0-smoothstep(15.7,17.4,local.y))
		return lerpf(zone_mix,1.0-shelter,weight)
	# The moving glass car rises from the sheltered port deck into open air.
	# Its HUD zone can be WORLD mid-ride; use the actual shaft and landing
	# instead of that zone or the old binary lift-floor interaction radius.
	if (local.x>=-92.05 and local.x<=-84.40 and absf(local.z)<=4.65
			and local.y>=10.70 and local.y<29.0):
		return .94*smoothstep(11.25,24.70,local.y)
	# The upper deck is open. Finish the remaining blend on the actual
	# apron before the ring road, retaining the same level over small jumps.
	if local.x>=-84.90 and local.x<=-63.0 and absf(local.z)<4.25 and local.y>=24.45 and local.y<29.0:
		var shaft_mix := .94*smoothstep(11.25,24.70,local.y)
		return lerpf(shaft_mix,1.0,smoothstep(-84.40,-64.0,local.x))
	var lift_mix:float=base.skyway_view_light_mix(world_position)
	if lift_mix>=0.0:
		return lift_mix
	# Both physical arrival ramps begin at the same deck height, but the
	# port slope is 70 m rather than 55 m. Match each ramp's actual grade
	# so the longer port approach cannot jump directly to outdoor light.
	var port:=local.x<0.0
	var x:=absf(local.x-(-91.0 if port else 91.0))
	var foot_z:=166.0 if port else 151.0
	if x<13.0 and local.z>=96.0 and local.z<=foot_z:
		var road_y:=lerpf(11.0,-hub.arrival_drop,(local.z-96.0)/(foot_z-96.0))
		var height:=local.y-road_y
		var along:=smoothstep(96.0,foot_z,local.z)
		var side:=smoothstep(5.7,13.0,x)
		var over:=smoothstep(5.2,9.0,height)
		var under:=1.0-smoothstep(-4.0,-.45,height)
		return 1.0-(1.0-along)*(1.0-side)*(1.0-over)*(1.0-under)
	return -1.0

func suppress_ramp_reflection_switch(world_position: Vector3) -> bool:
	if not is_instance_valid(open_world) or not is_instance_valid(open_world.base) or not is_instance_valid(open_world.base._new_hub):
		return false
	var local: Vector3 = open_world.base._new_hub.to_local(world_position)
	# Keep a single reflection mode across the truss and its blend, rather
	# than toggling at the first fully outdoor sample inside the crossing.
	if local.x>=61.0 and local.x<=73.0 and absf(absf(local.z)-18.0)<=4.5 and local.y>=11.75 and local.y<=19.0:
		return true
	# Reflection source is discrete. Keep one mode throughout the physical
	# ramp and its immediate approach, not at the 99→100% light boundary.
	var port:=local.x<0.0
	var center_x:float=-91.0 if port else 91.0
	var approach_end:float=191.0 if port else 176.0
	return absf(local.x-center_x)<=27.0 and local.z>=93.5 and local.z<=approach_end

func set_outdoor_view(value: bool, atrium_windows := false, portal_mix: float = -1.0, suppress_sky_reflection := false, view_at: Vector3 = Vector3.INF) -> void:
	if not is_instance_valid(_atmosphere):
		return
	# Authored bays can request the same Basin sky through their openings
	# without replacing the room's separate indoor illumination profile.
	var sky := _basin_sky if value or atrium_windows else _interior_sky
	var mix := clampf(portal_mix,0.0,1.0) if portal_mix>=0.0 else (1.0 if value else 0.0)
	var reflection := Environment.REFLECTION_SOURCE_SKY if mix>=1.0 and not suppress_sky_reflection else Environment.REFLECTION_SOURCE_DISABLED
	var approach := 0.0 # The Crown presentation is not part of this release.
	var wilderness := _wilderness_light_weight(view_at) if mix>0.0001 else 0.0
	if _atmosphere.sky==sky and is_equal_approx(_applied_outdoor_mix,mix) and _atmosphere.reflected_light_source==reflection \
			and is_equal_approx(approach,_crown_approach_mix) and is_equal_approx(wilderness,_wilderness_light_mix):
		return
	_crown_approach_mix = approach
	_wilderness_light_mix = wilderness
	var entering_basin := _atmosphere.sky!=_basin_sky and sky==_basin_sky
	_applied_outdoor_mix = mix
	# A varying portal blend does not require rebinding the same sky or
	# toggling discrete fog/reflection modes on every rendered frame.
	if _atmosphere.sky!=sky:
		_atmosphere.sky = sky
	if entering_basin and sky_cycle_enabled:
		_sync_basin_sky(false)
	var fog_on := mix>0.0001
	if _atmosphere.fog_enabled!=fog_on:
		_atmosphere.fog_enabled = fog_on
	_atmosphere.fog_height_density = BASIN_FOG_HEIGHT_DENSITY*mix
	# Reflection source is discrete; keep the bound mode around the ramp.
	if _atmosphere.reflected_light_source!=reflection:
		_atmosphere.reflected_light_source = reflection
	_apply_basin_illumination(mix)

func _wilderness_light_weight(at: Vector3) -> float:
	if not wilderness_light_enabled or not at.is_finite() or not is_instance_valid(main_fortress):
		return 0.0
	var q: Vector2=open_world._map(at)
	var keep := main_fortress.footprint
	var margin := maxf(maxf(keep.position.x-q.x,q.x-keep.end.x),maxf(keep.position.y-q.y,q.y-keep.end.y))
	var outside_keep := smoothstep(108.0,254.0,margin)
	var outside_hub := smoothstep(265.0,440.0,q.distance_to(open_world.site_map(open_world.HUB_SITE)))
	return snappedf(outside_keep*outside_hub,1.0/64.0)

func _apply_basin_illumination(mix: float) -> void:
	var ambient := Color("#a5c4d1")
	var sunlight := Color("#ffe4c6")
	var fog := Color("#96b9c3")
	var fill := Color("#8cb9e0")
	var ambient_energy := 0.49
	var key_energy := 1.01
	var fill_energy := 0.19
	var indoor_basis := Basis.from_euler(Vector3(-53,-30,0)*PI/180.0)
	var solar_basis := Basis.from_euler(Vector3(-40,22,0)*PI/180.0)
	if sky_cycle_enabled and mix>0.0001:
		# Keep the same apparent light travel as the visual sun. When the
		# sun has set, retain a separate soft, fixed moon key so exterior
		# collision and navigation remain legible rather than black.
		var angle := (_basin_cycle_phase-0.25)*TAU
		var sun := Vector3(0.18*sin(angle)-0.93*cos(angle),sin(angle)*0.78,0.81*sin(angle)+0.37*cos(angle)).normalized()
		var daylight := smoothstep(-0.085,0.32,sun.y)
		var twilight := exp(-absf(sun.y)*6.9)
		var warm := Color("#f2a792").lerp(Color("#f2a872"),smoothstep(-0.38,0.38,-cos(angle)))
		ambient = Color("#8493c4").lerp(ambient,daylight).lerp(warm,twilight*0.29)
		fog = Color("#65729e").lerp(fog,daylight).lerp(warm,twilight*0.45)
		sunlight = Color("#8299cf").lerp(sunlight,daylight).lerp(warm,twilight*0.63)
		fill = Color("#7887bd").lerp(fill,daylight)
		ambient_energy = lerpf(0.24,0.49,daylight)
		key_energy = lerpf(0.14,1.01,daylight)
		fill_energy = lerpf(0.09,0.19,daylight)
		var incoming := Vector3(-0.42,0.42,-0.79).normalized().lerp(sun,smoothstep(-0.085,0.055,sun.y)).normalized()
		solar_basis = Basis.looking_at(-incoming,Vector3.UP)
	# Only the outdoor endpoint changes; the interior rig remains intact.
	ambient = ambient.lerp(Color("#a2a8ad"),_basin_overcast*.70)
	fog = fog.lerp(Color("#8e989e"),_basin_overcast*.72)
	sunlight = sunlight.lerp(Color("#c1c6cb"),_basin_overcast*.84)
	fill = fill.lerp(Color("#adb6bd"),_basin_overcast*.60)
	key_energy *= 1.0-_basin_overcast*.53
	ambient_energy *= 1.0-_basin_overcast*.12
	# Contrast comes from cool ambient and warmer glancing light,
	# rather than an across-the-board brightness filter. Fade before
	# either authored structure; leave the sky and sun angle alone.
	var outdoor_wild := _wilderness_light_mix * (0.0 if _radio_party or _radio_kickstart else 1.0)
	var dry_day := outdoor_wild*smoothstep(.24,.77,key_energy)*(1.0-_basin_overcast*.83)
	var blue_evening := outdoor_wild*(1.0-smoothstep(.18,.49,key_energy))*(1.0-_basin_overcast*.42)
	ambient=ambient.lerp(Color("#98b4cc"),dry_day*.45).lerp(Color("#a0a9cb"),blue_evening*.18)
	ambient_energy *= 1.0-dry_day*.13+blue_evening*.21
	sunlight=sunlight.lerp(Color("#ffdbb2"),dry_day*.51)
	key_energy *= 1.0-dry_day*.049
	fill=fill.lerp(Color("#afc9df"),dry_day*.31)
	fill_energy += dry_day*.019+blue_evening*.012
	fog=fog.lerp(Color("#a3b9be"),dry_day*.28)
	# Keep the sun direction tied to the actual sky clock. Coherent warm/cool
	# contrast and atmospheric depth are local to the Gatehouse approach.
	var crown_day := _crown_approach_mix * smoothstep(.20,.72,key_energy) * (1.0-_basin_overcast*.72)
	sunlight = sunlight.lerp(Color("#ffc08d"),crown_day*.73)
	key_energy *= 1.0+crown_day*.19
	ambient = ambient.lerp(Color("#96bce5"),crown_day*.76)
	ambient_energy = lerpf(ambient_energy,maxf(.30,ambient_energy*.75),crown_day)
	fill = fill.lerp(Color("#a1c9ed"),crown_day*.69)
	fill_energy += crown_day*.033
	_key_light.shadow_bias = lerpf(_crown_sun_bias,maxf(_crown_sun_bias,.24),_crown_approach_mix) + outdoor_wild*.055
	_key_light.shadow_normal_bias = lerpf(_crown_sun_normal_bias,maxf(_crown_sun_normal_bias,3.25),_crown_approach_mix) + outdoor_wild*.54
	fog = fog.lerp(Color("#8da4c2"),_crown_approach_mix*.57)
	_atmosphere.fog_density = _basin_fog_density*mix*(1.0+_crown_approach_mix*.42+outdoor_wild*.11)
	_atmosphere.ambient_light_color = Color("#c1cdda").lerp(Color("#cdb5a2"),_meridian_night).lerp(ambient,mix)
	_atmosphere.ambient_light_energy = lerpf(lerpf(0.67,0.23,_meridian_night),ambient_energy,mix)
	_atmosphere.fog_light_color = Color("#96b9c3").lerp(fog,mix)
	_key_light.light_color = Color("#daeaf0").lerp(Color("#c9b4a5"),_meridian_night).lerp(sunlight,mix)
	_key_light.light_energy = lerpf(lerpf(0.72,0.17,_meridian_night),key_energy,mix)
	# Preserve the authored portal light rotation for static fixtures.
	_key_light.basis = indoor_basis.slerp(solar_basis,mix) if sky_cycle_enabled else Basis.from_euler(
		Vector3(-53,-30,0).lerp(Vector3(-40,22,0),mix)*PI/180.0)
	_fill_light.light_color = Color("#e6e4da").lerp(Color("#ffbf8e"),_meridian_night).lerp(fill,mix)
	_fill_light.light_energy = lerpf(lerpf(0.22,0.10,_meridian_night),fill_energy,mix)
	if sky_cycle_enabled and mix>.001:
		var sun_vec := solar_basis.z.normalized()
		RenderingServer.global_shader_parameter_set(&"crackshot_basin_water_sun",Vector4(
			sun_vec.x,sun_vec.y,sun_vec.z,clampf(key_energy,.08,1.28)))
		RenderingServer.global_shader_parameter_set(&"crackshot_basin_water_sky",Vector4(ambient.r,ambient.g,ambient.b,1.0))
	elif not sky_cycle_enabled:
		RenderingServer.global_shader_parameter_set(&"crackshot_basin_water_sky",Vector4(.63,.79,.88,0.0))

func _advance_basin_sky(delta: float) -> void:
	if not sky_cycle_enabled or not is_instance_valid(_basin_sky_material):
		return
	if _radio_party or _radio_kickstart:
		# The sun clock locks to night; clouds and celestial bodies retain
		# independent continuous visual motion, even after the song ends.
		_party_sky_offset=fposmod(_party_sky_offset+maxf(0.0,delta)/BASIN_DAY_SECONDS,1.0)
		_basin_sky_material.set_shader_parameter(&"party_motion",_party_sky_offset)
		# Approach 22:00 by the shortest arc, not through a full day
		# when the recording starts after midnight. Snap exactly once
		# the remaining step fits, eliminating wraparound drift.
		var goal:=fposmod(22.0/24.0-BASIN_INITIAL_PHASE,1.0)*BASIN_DAY_SECONDS
		var remaining:=fposmod(goal-_basin_clock+BASIN_DAY_SECONDS*.5,BASIN_DAY_SECONDS)-BASIN_DAY_SECONDS*.5
		var step:=maxf(0.0,delta)*90.0
		_basin_clock=goal if absf(remaining)<=maxf(step,.001) else fposmod(_basin_clock+signf(remaining)*step,BASIN_DAY_SECONDS)
	else:
		_basin_clock = fposmod(_basin_clock+delta,BASIN_DAY_SECONDS)
	_basin_clock_tick += delta
	if _basin_clock_tick<BASIN_SKY_UPDATE:
		if _atmosphere.sky==_basin_sky:
			# A global scalar buffer update moves only the visible sky on
			# render frames. Keep local cubemap/lighting samples at 4 Hz.
			var substep := fposmod(_basin_clock-_basin_sky_anchor,BASIN_DAY_SECONDS)/BASIN_DAY_SECONDS
			RenderingServer.global_shader_parameter_set(&"crackshot_basin_sky_substep",substep)
		return
	_basin_clock_tick = fmod(_basin_clock_tick,BASIN_SKY_UPDATE)
	_sync_basin_sky()

func basin_rest_target() -> String:
	var hour := fposmod(BASIN_INITIAL_PHASE+_basin_clock/BASIN_DAY_SECONDS,1.0)*24.0
	return "DUSK" if hour>=6.5 and hour<18.5 else "DAWN"

func skip_basin_rest(chosen := "") -> void:
	if _radio_party or _radio_kickstart:
		return
	var period := chosen if chosen in ["DAWN","DUSK"] else basin_rest_target()
	var target := 19.0 if period=="DUSK" else 7.0
	_basin_clock = fposmod(target/24.0-BASIN_INITIAL_PHASE,1.0)*BASIN_DAY_SECONDS
	_basin_clock_tick = 0.0
	_sync_basin_sky()

func set_radio_environment(party: bool,storm: bool,delta: float,kickstart:bool=false) -> void:
	var previous:=_radio_lighting_strength>0.0
	_radio_party=party
	_radio_kickstart=kickstart and not party
	var dt:=clampf(delta,0.0,.1)
	# Settlement fireworks and the rainbow bike headlamp still belong only
	# to YMCA. Station fixture color has its own show blend.
	_radio_party_strength=move_toward(_radio_party_strength,1.0 if party else 0.0,dt/1.8)
	if party or _radio_kickstart:
		_radio_lighting_red=_radio_kickstart
	_radio_red_mix=move_toward(_radio_red_mix,1.0 if _radio_lighting_red else 0.0,dt/1.2)
	_radio_lighting_strength=move_toward(_radio_lighting_strength,1.0 if party or _radio_kickstart else 0.0,dt/1.8)
	var blend:=smoothstep(0.0,1.0,_radio_lighting_strength)
	_radio_heartbeat_clock=fposmod(_radio_heartbeat_clock+dt,135.0)
	var beat:=lerpf(1.0,PartyPalette.heartbeat(_radio_heartbeat_clock),_radio_red_mix*blend)
	_radio_storm=storm and not party and not _radio_kickstart
	if party or _radio_party_strength>0.0:
		_radio_party_phase=fposmod(_radio_party_phase+dt*PartyPalette.PHASE_RATE,1.0)
	else:
		_radio_party_phase=0.0
	if party or _radio_kickstart or _radio_lighting_strength>0.0:
		for i in _interior_lights.size():
			var normal:=_interior_light_colors[i].lerp(Color("#ffaf69"),_meridian_night)
			_interior_lights[i].light_color=normal.lerp(PartyPalette.tint(_radio_party_phase+float(i%6)/6.0,.74).lerp(Color("#ff2424"),smoothstep(0.0,1.0,_radio_red_mix)),blend)
			_interior_lights[i].light_energy=lerpf(_interior_light_energies[i],_interior_light_energies[i]*.79,_meridian_night)*beat
		for i in 3:
			var key: String=["mint","window","lum"][i]
			var mat: StandardMaterial3D=mats.get(key)
			if mat!=null:
				var tint:=PartyPalette.tint(_radio_party_phase+float(i%6)/6.0,.85).lerp(Color("#ff2424"),smoothstep(0.0,1.0,_radio_red_mix))
				var normal:Color=[Color("#74f4d9").lerp(Color("#ffaf69"),smoothstep(0.0,1.0,_meridian_night)),Color("#254756"),Color("#d9ffee").lerp(Color("#ffaf69"),_meridian_night)][i]
				var normal_emission:=normal.lerp(Color("#ffaf69"),smoothstep(0.0,1.0,_meridian_night)) if i==1 else normal
				mat.albedo_color=normal.lerp(tint,blend)
				mat.emission=normal_emission.lerp(tint,blend)
				var warm:=smoothstep(0.0,1.0,_meridian_night)
				var ordinary_gain:float=[lerpf(.54,.34,warm),lerpf(.13,.07,warm),lerpf(.92,.60,_meridian_night)][i]
				mat.emission_energy_multiplier=lerpf(ordinary_gain,maxf(ordinary_gain,.85),blend)*beat
		if is_instance_valid(open_world) and is_instance_valid(open_world.base):
			open_world.base.set_radio_lighting(true,_radio_party_phase,blend,_meridian_night,_radio_lighting_red,_radio_red_mix,beat)
	elif previous:
		_radio_lighting_red=false
		_radio_red_mix=0.0
		if is_instance_valid(open_world) and is_instance_valid(open_world.base):
			open_world.base.set_radio_lighting(false,0.0,0.0,_meridian_night)
		_update_meridian_fixtures()

func set_rain_overcast(intensity: float) -> void:
	# The weather controller already ramps the visual rain intensity.
	# Sample at the existing radiance cadence instead of every frame.
	_basin_overcast_target = smoothstep(0.0,.65,clampf(intensity,0.0,1.0))

func _sync_basin_sky(apply_illumination: bool = true) -> void:
	_basin_overcast = _basin_overcast_target
	_basin_sky_anchor = _basin_clock
	RenderingServer.global_shader_parameter_set(&"crackshot_basin_sky_substep",0.0)
	_basin_cycle_phase = fposmod(BASIN_INITIAL_PHASE+_basin_clock/BASIN_DAY_SECONDS,1.0)
	# Interior fixtures keep following the clock even in windowless wings.
	var angle := (_basin_cycle_phase-0.25)*TAU
	var sun := Vector3(0.18*sin(angle)-0.93*cos(angle),sin(angle)*0.78,0.81*sin(angle)+0.37*cos(angle)).normalized()
	var night := 1.0-smoothstep(-0.19,0.07,sun.y)
	var changed := not is_equal_approx(night,_meridian_night)
	if changed:
		_meridian_night = night
		_update_meridian_fixtures()
		if _radio_party or _radio_kickstart or _radio_lighting_strength>0.0:
			set_radio_environment(_radio_party,_radio_storm,0.0,_radio_kickstart)
	if _atmosphere.sky==_basin_sky:
		_basin_sky_material.set_shader_parameter(&"cycle_phase",_basin_cycle_phase)
		_basin_sky_material.set_shader_parameter(&"cloud_phase",_basin_clock/BASIN_DAY_SECONDS)
		_basin_sky_material.set_shader_parameter(&"party_motion",_party_sky_offset)
		_basin_sky_material.set_shader_parameter(&"rain_overcast",_basin_overcast)
		_basin_sky_material.set_shader_parameter(&"radio_storm",1.0 if _radio_storm else 0.0)
	if apply_illumination and (changed or _applied_outdoor_mix>0.0001):
		_apply_basin_illumination(clampf(_applied_outdoor_mix,0.0,1.0))

func _build_surface_ramp_bounce() -> void:
	# Soft reflected light from the pale ground onto the station's steel
	# underside. The sun still casts its real shadow; this one small, local
	# light keeps that shadow from looking like a blue material boundary.
	_ramp_bounce = OmniLight3D.new()
	_ramp_bounce.name = "NorthRampGroundBounce"
	_ramp_bounce.position = _deck_origin+Vector3(33.5,-3.6,-19.8)
	_ramp_bounce.light_color = Color("#e7d0b4")
	_ramp_bounce.light_energy = 1.56
	_ramp_bounce.light_specular = 0.0
	_ramp_bounce.omni_range = 29.0
	_ramp_bounce.omni_attenuation = 1.16
	_ramp_bounce.shadow_enabled = false
	_ramp_bounce.distance_fade_enabled = true
	_ramp_bounce.distance_fade_begin = 38.0
	_ramp_bounce.distance_fade_length = 15.0
	add_child(_ramp_bounce)

func _update_meridian_fixtures() -> void:
	if is_instance_valid(_ramp_bounce):
		# Retain real darkness at midnight. The amber fixtures, not the
		# reflected daylight, remain the source of the night look.
		_ramp_bounce.light_energy = lerpf(1.56,.045,_meridian_night)
	for mat: ShaderMaterial in _training_steel_materials:
		mat.set_shader_parameter(&"station_steel_night",_meridian_night)
	var amber := Color("#ffaf69")
	# The same authored light cycle drives enclosed teaching spaces, even
	# when no Basin sky is visible. Leave hazard panels orange as paint.
	# Route guides and luminous glazing were using fixed teal channels.
	# Follow the Atrium phase, retaining the window's non-luminous glass tint.
	var warm := smoothstep(0.0,1.0,_meridian_night)
	var route_guides: StandardMaterial3D = mats.get("mint")
	if route_guides!=null:
		var fixture_tint := Color("#74f4d9").lerp(amber,warm)
		route_guides.albedo_color = fixture_tint
		route_guides.emission = fixture_tint
		route_guides.emission_energy_multiplier = lerpf(.54,.34,warm)
	var window_glow: StandardMaterial3D = mats.get("window")
	if window_glow!=null:
		# The party changes the diffuse color as well as emission. Restore
		# the original window material when normal lighting resumes.
		window_glow.albedo_color = Color("#254756")
		window_glow.emission = Color("#254756").lerp(amber,warm)
		window_glow.emission_energy_multiplier = lerpf(.13,.07,warm)
	var room_lens: StandardMaterial3D = mats.get("lum")
	if room_lens!=null:
		var active_tint := Color("#d9ffee").lerp(amber,_meridian_night)
		room_lens.albedo_color = active_tint
		room_lens.emission = active_tint
		room_lens.emission_energy_multiplier = lerpf(.92,.60,_meridian_night)
	var hazard_paint: StandardMaterial3D = mats.get("orange")
	if hazard_paint!=null:
		hazard_paint.emission_energy_multiplier = .31*_meridian_night
	var warm_guides: StandardMaterial3D = mats.get("ember")
	if warm_guides!=null:
		warm_guides.emission_energy_multiplier = .60*_meridian_night
	for i in _interior_lights.size():
		var lamp := _interior_lights[i]
		lamp.light_color = _interior_light_colors[i].lerp(amber,_meridian_night)
		lamp.light_energy = lerpf(_interior_light_energies[i],_interior_light_energies[i]*0.79,_meridian_night)
	if is_instance_valid(open_world) and is_instance_valid(open_world.base):
		open_world.base.set_atrium_night(_meridian_night)

func zone_at(world_position: Vector3) -> int:
	if not is_instance_valid(open_world) or not is_instance_valid(open_world.base):
		return RangeId.WORLD
	if is_instance_valid(open_world.base._quarters) and open_world.base._quarters.museum_corridor_at(world_position)>=0:
		return RangeId.ATRIUM
	match open_world.base.new_hub_zone(world_position):
		&"skybridge", &"hub", &"museum", &"port_deck":
			return RangeId.ATRIUM
		&"track", &"track_access":
			return RangeId.RACETRACK
		&"arrival_ramp":
			return RangeId.EXTERIOR
		&"tutorial":
			return RangeId.TUTORIAL
		&"pressure_hall":
			return RangeId.PLATES
		&"sentry_foundry":
			return RangeId.ROBOTS
	return RangeId.ATRIUM if open_world.base.is_lower_lift_at(world_position) else RangeId.WORLD

func recover_meridian_room_checkpoint(world_position: Vector3) -> Vector3:
	var base: Node3D = open_world.base
	var p := base.to_local(world_position)
	# Previous builds could save in either aft wing, the removed stealth
	# section, the old track or the interior. Outdoor Basin data is untouched.
	if p.y>=6.0 and p.y<56.0:
		var legacy := absf(p.x)<27.35 and absf(p.z)<21.6
		legacy = legacy or (p.z>-66.8 and p.z<-19.2 and absf(p.x)<155.0)
		legacy = legacy or (absf(p.x)<15.0 and p.z>-82.9 and p.z<-20.0)
		legacy = legacy or (p.y>24.0 and absf(p.x)<90.0 and absf(p.z)<86.0)
		if legacy:
			return spawn_point
	return world_position

func tutorial_dummies_remaining() -> int:
	var remaining := 0
	for dummy: CharacterBody3D in tutorial_enemies:
		if is_instance_valid(dummy) and dummy.enabled:
			remaining += 1
	if is_instance_valid(_tutorial_clear_label):
		var label_ := "DRILLS COMPLETE" if remaining==0 else "CLEAR THE LIVE-FIRE DRILL  /  %d LEFT"%remaining
		if _tutorial_clear_label.text!=label_:
			_tutorial_clear_label.text=label_
	return remaining


func at_tutorial_return(world_position: Vector3) -> bool:
	if not is_instance_valid(tutorial_room):
		return false
	var at := tutorial_room.to_local(world_position)
	return at.x>=7.0 and at.x<10.2 and absf(at.z-4.4)<2.0 and at.y>=-.20 and at.y<2.8

func at_tutorial_return_pad(world_position: Vector3) -> bool:
	return at_tutorial_return(world_position) and tutorial_room.to_local(world_position).y<.60

func zone_targets(zone: int) -> Array[StaticBody3D]:
	if zone == RangeId.PLATES:
		return targets
	if zone == RangeId.TUTORIAL:
		return tutorial_targets
	return []

func zone_enemies(zone: int) -> Array[CharacterBody3D]:
	if zone == RangeId.ROBOTS:
		return enemies
	if zone == RangeId.TUTORIAL:
		return tutorial_enemies
	if zone == RangeId.EXTERIOR:
		return exterior_enemies
	if zone==RangeId.RACETRACK and is_instance_valid(open_world.base):
		return open_world.base.racetrack_enemies()
	if zone == RangeId.WORLD and is_instance_valid(open_world):
		return open_world.enemies
	return []

func zone_barriers(zone: int) -> Array[StaticBody3D]:
	var result: Array[StaticBody3D] = []
	for barrier in barriers:
		if zone_at(barrier.global_position) == zone:
			result.append(barrier)
	return result

func set_environment_motion_active(active: bool) -> void:
	if _environment_motion_active and not active:
		for door in _doors:
			_stop_port_garage_drive(door)
	_environment_motion_active = active

# Track the body, not the bobbing camera. Keep one short damped wake so
# a frond springs back after the player's trailing shoulder clears it.
func _update_leaf_brush(feet: Vector3, height: float, delta: float) -> void:
	var last := Vector3(_leaf_brush.x,_leaf_brush.y,_leaf_brush.z)
	var tail := Vector3(_leaf_brush_tail.x,_leaf_brush_tail.y,_leaf_brush_tail.z)
	if _leaf_brush.w <= 0.0 or feet.distance_squared_to(last) > 16.0 or height <= 0.0:
		tail = feet
	else:
		tail = tail.lerp(feet,1.0-exp(-11.0*delta))
		tail = feet + (tail-feet).limit_length(1.1)
	var body_point := Vector4(feet.x,feet.y,feet.z,height)
	var wake_point := Vector4(tail.x,tail.y,tail.z,smoothstep(.04,.92,feet.distance_to(tail)))
	if _leaf_brush != body_point:
		_leaf_brush = body_point
		RenderingServer.global_shader_parameter_set(&"crackshot_leaf_brush_body",_leaf_brush)
	if _leaf_brush_tail != wake_point:
		_leaf_brush_tail = wake_point
		RenderingServer.global_shader_parameter_set(&"crackshot_leaf_brush_tail",_leaf_brush_tail)

# One short bounded visual impulse, no per-leaf CPU or collision.
var _leaf_shot_origin:=Vector3.ZERO
var _leaf_shot_end:=Vector3.ZERO
var _leaf_shot_remaining:=0.0
# Independent of the short shake: the cosmetic puncture remains visible
# after the bent leaf settles. Only the latest local contact is retained.
const LEAF_PUNCTURE_SECONDS := 2.4
var _leaf_puncture_remaining := 0.0
var _leaf_shot_start_sent := Vector4.ZERO
var _leaf_shot_end_sent := Vector4.ZERO

func pulse_leaf_shot(origin:Vector3, end:Vector3) -> void:
	if not _environment_motion_active or not origin.is_finite() or not end.is_finite() or origin.distance_squared_to(end)<.01:
		return
	_leaf_shot_origin=origin
	_leaf_shot_end=origin+(end-origin).limit_length(48.0)
	_leaf_shot_remaining=.34
	_leaf_puncture_remaining=LEAF_PUNCTURE_SECONDS
	_write_leaf_shot()

func _write_leaf_shot(force_clear := false) -> void:
	var strength := smoothstep(0.0,.34,_leaf_shot_remaining)
	var start := Vector4(_leaf_shot_origin.x,_leaf_shot_origin.y,_leaf_shot_origin.z,strength)
	var finish := Vector4(_leaf_shot_end.x,_leaf_shot_end.y,_leaf_shot_end.z,
		smoothstep(0.0,.36,_leaf_puncture_remaining))
	# After foliage settles, an unchanged mark needs no renderer updates.
	if force_clear or start!=_leaf_shot_start_sent:
		RenderingServer.global_shader_parameter_set(&"crackshot_leaf_shot_origin",start)
		_leaf_shot_start_sent=start
	if force_clear or finish!=_leaf_shot_end_sent:
		RenderingServer.global_shader_parameter_set(&"crackshot_leaf_shot_end",finish)
		_leaf_shot_end_sent=finish

func _tick_leaf_shot(delta:float) -> void:
	if _leaf_shot_remaining<=0.0 and _leaf_puncture_remaining<=0.0:
		return
	_leaf_shot_remaining=maxf(0.0,_leaf_shot_remaining-delta) if _environment_motion_active else 0.0
	_leaf_puncture_remaining=maxf(0.0,_leaf_puncture_remaining-delta) if _environment_motion_active else 0.0
	_write_leaf_shot()

func _exit_tree() -> void:
	_leaf_shot_remaining=0.0
	_leaf_puncture_remaining=0.0
	_write_leaf_shot(true)
	# No stale touch point in menu/workshop fallback scenes.
	RenderingServer.global_shader_parameter_set(&"crackshot_leaf_brush_body",Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"crackshot_leaf_brush_tail",Vector4.ZERO)

func _process(delta: float) -> void:
	_tick_leaf_shot(delta)
	if _environment_motion_active:
		if not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node3D
		if is_instance_valid(_player):
			_update_leaf_brush(_player.global_position,1.08 if _player.get(&"is_crouched")==true else 1.82,delta)
		elif _leaf_brush.w > 0.0:
			_update_leaf_brush(Vector3.ZERO,0.0,delta)
		_environment_motion_seconds += delta
		RenderingServer.global_shader_parameter_set(&"crackshot_basin_motion_seconds",_environment_motion_seconds)
		_advance_basin_sky(delta)
	# Label3D color alpha also works in the Compatibility renderer used by Web.
	# Fade the rendering of the sign, never its mount or gameplay collision.
	var camera := get_viewport().get_camera_3d()
	var far_from_facility := is_instance_valid(camera) and camera.global_position.distance_squared_to(spawn_point) > 280.0 * 280.0
	if far_from_facility:
		if not _signs_suspended:
			for entry in _signs:
				if is_instance_valid(entry.label):
					entry.label.hide()
			_signs_suspended = true
		return
	_signs_suspended = false
	for entry in _signs:
		var sign := entry.label
		if not is_instance_valid(sign):
			continue
		var opacity := 1.0
		if is_instance_valid(camera):
			var distance := camera.global_position.distance_to(sign.global_position)
			opacity = smoothstep(entry.near_distance, entry.clear_distance, distance)
		var ink_alpha := entry.ink.a * opacity
		if not is_equal_approx(sign.modulate.a, ink_alpha):
			sign.modulate = Color(entry.ink, ink_alpha)
			sign.outline_modulate = Color(entry.outline, entry.outline.a * opacity)
		sign.visible = opacity > 0.001

# An open training shutter is a local acoustic exception, not a room change.
# Use the actual collision aperture, so closed door, jambs and solid cover
# never wake targets in the neighboring Foundry.
func report_foundry_doorway_shot(origin: Vector3, reach: float) -> void:
	if not _ai_requested or reach <= 0.0 or not is_instance_valid(_player) or not _on_foundry_approach(_player.global_position):
		return
	var limit := minf(reach,24.0)
	var space := get_world_3d().direct_space_state
	for bot in enemies:
		if not is_instance_valid(bot) or not bot.enabled or not bot.is_visible_in_tree():
			continue
		var recipient := bot.global_position + Vector3.UP * 1.35
		if origin.distance_squared_to(recipient) > limit * limit:
			continue
		var local := foundry_door.to_local(recipient)
		if local.z >= -0.25:
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin,recipient,1)
		if _player is CollisionObject3D:
			ray.exclude = [_player.get_rid()]
		if not space.intersect_ray(ray).is_empty():
			continue
		_activate_foundry_doorway_listener(bot)
		bot.hear_gunshot(origin,_player)

func _wake_foundry_impact_witnesses(victim: CharacterBody3D, impact: Vector3) -> void:
	if not _ai_requested or not is_instance_valid(_player) or not _on_foundry_approach(_player.global_position):
		return
	if foundry_door.to_local(impact).z >= -0.25 or victim not in enemies:
		return
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return
	var exclusions: Array[RID] = []
	if _player is CollisionObject3D:
		exclusions.append(_player.get_rid())
	var space := get_world_3d().direct_space_state
	# Even an impact generated by a penetrating round must not activate this
	# room across a closed shutter or from the side of its frame.
	var aperture_ray := PhysicsRayQueryParameters3D.create(camera.global_position,impact,1,exclusions)
	aperture_ray.hit_from_inside = true
	if not space.intersect_ray(aperture_ray).is_empty():
		return
	for bot in enemies:
		if not is_instance_valid(bot) or bot.active or not bot.enabled or not bot.is_visible_in_tree():
			continue
		var ear := bot.global_position + Vector3.UP * 1.35
		if ear.distance_squared_to(impact) > FOUNDRY_IMPACT_WITNESS_RADIUS * FOUNDRY_IMPACT_WITNESS_RADIUS:
			continue
		var sound_path := PhysicsRayQueryParameters3D.create(ear,impact,1,exclusions)
		sound_path.hit_from_inside = true
		if space.intersect_ray(sound_path).is_empty():
			_activate_foundry_doorway_listener(bot)

func _activate_foundry_doorway_listener(bot: CharacterBody3D) -> void:
	if not _foundry_doorway_listeners.has(bot):
		_foundry_doorway_listeners.append(bot)
	bot.active = true

func _on_foundry_approach(at: Vector3) -> bool:
	if not is_instance_valid(foundry_door) or zone_at(at) != RangeId.PLATES:
		return false
	var local := foundry_door.to_local(at)
	return absf(local.x) < 6.5 and absf(local.z) < 6.5

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if not is_instance_valid(_player):
		for door in _doors:
			_stop_port_garage_drive(door)
		return
	var at := _player.global_position
	if _player is CharacterBody3D and "motorcycle_active" in _player and "active" in _player:
		open_world.update_water_disturbance(delta,at,_player.motorcycle_active,_player.active)
	var zone := zone_at(at)
	_track_port_tutorial_practice(at,zone)
	_track_port_ladder(at,zone)
	if zone==RangeId.PLATES and _environment_motion_active:
		_tick_pressure_runners(delta)
	var foundry_active := _ai_requested and zone == RangeId.ROBOTS
	if foundry_active != _foundry_live:
		_foundry_live = foundry_active
		for bot in enemies:
			bot.active = foundry_active
	if not _foundry_doorway_listeners.is_empty() and (foundry_active or not _ai_requested or not _on_foundry_approach(at)):
		if not foundry_active:
			for bot in _foundry_doorway_listeners:
				if is_instance_valid(bot):
					bot.active = false
		_foundry_doorway_listeners.clear()
	var phase := 0
	var drill_depth := tutorial_room.to_local(at).x
	if _ai_requested and zone == RangeId.TUTORIAL and drill_depth > -.65:
		phase = 2 if drill_depth > 3.2 else 1
	if phase != _tutorial_phase:
		_tutorial_phase = phase
		for i in tutorial_enemies.size():
			tutorial_enemies[i].active = phase >= (1 if i == 0 else 2)
	open_world.update_view(at, _ai_requested and zone!=RangeId.RACETRACK)
	for door in _doors:
		var local := door.body.to_local(at)
		var close := absf(local.x) < 7.6 and absf(local.z) < 6.5
		var bike_approaching := absf(local.y) < 9.0 and not close and _player.has_method(&"approaching_gate") \
			and bool(_player.call(&"approaching_gate",door.body.global_basis,local,4.9))
		if absf(local.y) < 9.0 and (close or bike_approaching):
			door.hold = 1.15
		else:
			door.hold = maxf(0.0, door.hold - delta)
		var desired := 1.0 if door.hold > 0.0 else 0.0
		var before := door.open_amount
		if not is_equal_approx(door.open_amount, desired):
			door.open_amount = move_toward(door.open_amount, desired, delta * (4.8 if desired > 0.0 else 0.93))
			door.body.position.y = door.closed_y + smoothstep(0.0, 1.0, door.open_amount) * door.lift_travel
			if door.garage_foley and _environment_motion_active and door.open_amount==desired:
				_play_port_garage_stop(door,at,desired==1.0)
		if door.garage_foley:
			var moving := not is_equal_approx(before,door.open_amount) and not is_equal_approx(door.open_amount,desired)
			_sync_port_garage_drive(door,at,moving,desired==1.0)


func _stop_port_garage_drive(door: LiftDoor) -> void:
	if is_instance_valid(door.garage_drive) and door.garage_drive.playing:
		door.garage_drive.stop()


func _sync_port_garage_drive(door: LiftDoor, listener: Vector3, moving: bool, opening: bool) -> void:
	if not moving or not _environment_motion_active or not is_instance_valid(door.garage_header):
		_stop_port_garage_drive(door)
		return
	# The drive sits in the fixed header, not on the moving bottom rail.
	var motor_mount := Vector3(0,-.72,0)
	var at := door.garage_header.to_global(motor_mount)
	if at.distance_squared_to(listener)>=PORT_SHUTTER_DRIVE_REACH*PORT_SHUTTER_DRIVE_REACH:
		_stop_port_garage_drive(door)
		return
	if DisplayServer.get_name()=="headless" and not FieldAudio.allow_headless_preview:
		return
	if not is_instance_valid(door.garage_drive):
		var voice := AudioStreamPlayer3D.new()
		voice.name = "PortShutterDrive"
		voice.bus = &"SFX"
		voice.stream = FieldAudio.elevator_drive_sample()
		voice.unit_size = 3.5
		voice.max_distance = PORT_SHUTTER_DRIVE_REACH
		voice.position = motor_mount
		door.garage_header.add_child(voice)
		door.garage_drive = voice
	var drive := door.garage_drive
	drive.pitch_scale = 1.19 if opening else .73
	drive.volume_db = lerpf(-29.,-24.,sin(PI*door.open_amount))
	if not drive.playing:
		drive.play()


func _play_port_garage_stop(door: LiftDoor, listener: Vector3, opening: bool) -> void:
	# A local metal stop at the bottom rail, not a HUD sound or a loop.
	const REACH := 15.0
	var at := door.body.to_global(Vector3(0,-1.55,0))
	if at.distance_squared_to(listener)>=REACH*REACH:
		return
	var voice := FieldAudio.spatial(door.body,&"lift_latch",at,-21.0 if opening else -18.0,REACH)
	if is_instance_valid(voice):
		voice.unit_size = 4.0
		voice.pitch_scale = 1.12 if opening else .78


func reset_arena() -> void:
	respawn_targets_and_enemies()
	for barrier in barriers:
		barrier.call("restore")
	for door in _doors:
		_stop_port_garage_drive(door)
		door.hold = 0.0
		door.open_amount = 0.0
		door.body.position.y = door.closed_y

func reset_zone(zone: int) -> void:
	respawn_targets_and_enemies(zone)
	for barrier in zone_barriers(zone):
		barrier.call("restore")

func respawn_targets_and_enemies(zone: int = -1) -> void:
	if zone == -1 or zone == RangeId.PLATES:
		for plate in targets:
			plate.call("restore")
		_pressure_runner_seconds = 0.0
		_tick_pressure_runners(0.0)
	if zone == -1 or zone == RangeId.TUTORIAL:
		_tutorial_practice_flags = 0
		_tutorial_field_flags = 0
		_update_port_tutorial_practice()
		_update_port_tutorial_field_practice()
		_tutorial_controls_flags = 0
		_tutorial_touch_controls_flags = 0
		_update_port_tutorial_controls_practice()
		_tutorial_relay_stage = 0
		_stop_port_tutorial_relay_cue()
		_update_port_tutorial_relay_practice()
		_tutorial_light_focus = 0.0
		_port_ladder_stage = 0
		_update_port_ladder_caption()
		_tutorial_atlas_stage = 0
		_update_port_tutorial_atlas_practice()
		_tutorial_light_done = false
		_update_port_tutorial_light_practice()
		for plate in tutorial_targets:
			plate.call("restore")
		for bot in tutorial_enemies:
			bot.call("reset_enemy")
	if zone == -1 or zone == RangeId.ROBOTS:
		for bot in enemies:
			bot.call("reset_enemy")
	if zone == -1 or zone == RangeId.EXTERIOR:
		for bot in exterior_enemies:
			bot.call("reset_enemy")
	if (zone == -1 or zone == RangeId.WORLD) and is_instance_valid(open_world):
		open_world.reset_encounters()

func set_ai_active(value: bool) -> void:
	_ai_requested = value
	if not value:
		_foundry_doorway_listeners.clear()
		_foundry_live = false
		_tutorial_phase = 0
		for bot in enemies:
			bot.active = false
		for bot in tutorial_enemies:
			bot.active = false
		_exterior_phase = 0
		for bot in exterior_enemies:
			bot.active = false

func _bind_training_steel() -> void:
	# Use the Atrium alloy and coating recipes on the actual teaching-room
	# structures, not on ghosts, targets, labels, or instructions.
	mats["training_bismuth"] = mats["slate"]
	mats["training_copper"] = mats["foundation"]
	mats["training_gold"] = mats["rail"]
	var finishes := {
		"training_bismuth":[Vector3(.21,.31,1.0),Color(.56,.84,.87,.80),5],
		"training_copper":[Vector3(.25,.64,1.0),Color(.96,.62,.43,.75),0],
		"training_gold":[Vector3(.13,.23,2.0),Color(1.0,.79,.39,.73),0],
		"floor":[Vector3(.34,.46,3.0),Color(.91,.95,.99,.38),0],
		"floor_alt":[Vector3(.39,.18,4.0),Color(.34,.38,.43,.49),6],
		"concrete":[Vector3(.24,.73,1.0),Color(.91,.95,.99,.43),0],
		"foundation":[Vector3(.30,.60,1.0),Color(.69,.51,.31,.54),1],
		"slate":[Vector3(.26,.69,1.0),Color(.41,.56,.89,.51),3],
		"rail":[Vector3(.14,.22,2.0),Color(.89,.72,.34,.65),2],
		"shell":[Vector3(.22,.24,5.0),Color(.94,.91,.88,.61),4],
		"dark":[Vector3(.41,.22,4.0),Color(.37,.41,.46,.60),6]
	}
	for key: String in finishes:
		var recipe: Array = finishes[key]
		var mat := mats[key].duplicate() as ShaderMaterial
		mat.set_shader_parameter(&"station_training_steel",true)
		mat.set_shader_parameter(&"station_shared_steel_id",SURFACE_BOOK.id(&"meridian_steel"))
		mat.set_shader_parameter(&"station_steel_finish",recipe[0])
		mat.set_shader_parameter(&"station_finish_detail",true)
		mat.set_shader_parameter(&"station_treatment_tint",recipe[1])
		mat.set_shader_parameter(&"station_steel_coating",recipe[2])
		mat.set_shader_parameter(&"station_meridian_origin",to_global(_deck_origin))
		mats[key]=mat
		_training_steel_materials.append(mat)

func _materials() -> void:
	mats["foundation"] = ROOM_LOOK.kit("chassis")
	mats["floor"] = ROOM_LOOK.kit("deck")
	mats["floor_alt"] = ROOM_LOOK.kit("tread")
	mats["concrete"] = ROOM_LOOK.kit("cladding")
	mats["slate"] = ROOM_LOOK.kit("chassis")
	mats["garage_clean_steel"] = _mat("#354249",0.0,.52)
	mats["garage_dark_seam"] = _mat("#161e23",0.0,.22)
	mats["rail"] = ROOM_LOOK.kit("rail")
	mats["shell"] = ROOM_LOOK.kit("ceramic")
	mats["orange"] = _mat("#ec8958", 0.31)
	mats["orange"].emission_energy_multiplier = 0.0
	mats["mint"] = _mat("#74f4d9", 0.54)
	mats["lum"] = _mat("#d9ffee", 0.92)
	mats["slip"] = _mat("#cf9e42", 0.08)
	mats["dark"] = ROOM_LOOK.kit("recess")
	mats["violet"] = _mat("#c09afa", 0.23)
	mats["window"] = _mat("#254756", 0.13, 0.10)
	mats["void"] = _mat("#111d23")
	mats["orange_paint"] = _mat("#a7593e")
	mats["teal_paint"] = _mat("#447973")
	mats["ash"] = _tex("#766e60", "ceramic", Vector3(0.32, 0.32, 0.32), 0.98, 0.0, 0.28)
	mats["basalt"] = _tex("#49454a", "ceramic", Vector3(0.54, 0.54, 0.54), 0.94, 0.0, 0.42)
	mats["dust"] = _mat("#8c7868")
	mats["ember"] = _mat("#ff9e54", 0.60)
	mats["ember"].emission_energy_multiplier = 0.0

func _art_range(kind: int) -> void:
	# Each room has a lower key light, overhead baffles and luminous services
	# in the right transformed room (the old lamps were left at world origin).
	var max_x := 22.53 if kind==0 else 19.0
	var accent := "mint" if kind==0 else "ember"
	var lamp_color := Color("#c7faff") if kind==0 else Color("#ffbc88")
	var z_values := PackedFloat32Array([-44,-33,-22,-11,0.0] if kind==0 else [-31,-21,-11,-1,8])
	for z in z_values:
		_trim(Vector3(max_x * 2.03,0.30,1.27),Vector3(0,10.94,z),"dark")
		_trim(Vector3(max_x * 1.87,0.135,0.51),Vector3(0,10.71,z),"slate")
		for x: float in [-max_x*0.59,max_x*0.59]:
			_trim(Vector3(5.97,0.16,0.53),Vector3(x,10.75,z-0.22),"training_gold")
			_trim(Vector3(5.76,0.046,0.26),Vector3(x,10.65,z-0.22),"lum")
			_trim(Vector3(2.0,0.027,0.074),Vector3(x,10.623,z+0.47),accent)
			_omni(Vector3(x,8.48,z-0.43),lamp_color,0.76,13.0)
	for d: float in [-1.0,1.0]:
		var x := d*max_x
		_pipe(0.163,43.0,Vector3(x,7.13,-13.35),Vector3(PI*0.5,0,0),"slate")
		_pipe(0.081,43.0,Vector3(x-d*0.19,7.39,-13.35),Vector3(PI*0.5,0,0),"rail")
		for z in z_values:
			_trim(Vector3(0.39,0.79,0.64),Vector3(x,7.13,z),"training_copper")
			_trim(Vector3(0.41,0.071,0.62),Vector3(x,7.48,z),accent)
			for i in 3:
				_trim(Vector3(0.087,0.083,0.50),Vector3(x-d*0.23,5.02+float(i)*0.18,z-0.19),"training_bismuth")
			_trim(Vector3(0.34,1.17,0.93),Vector3(x,4.73,z-1.0),"foundation")
			_trim(Vector3(0.065,0.84,0.11),Vector3(x-d*0.171,4.73,z-0.71),accent)

func _art_training() -> void:
	var reach := 6.58
	var accent := "mint"
	var shell := PackedFloat32Array([-60,-74,-88,-102,-116,-129,-143])
	var tint := Color("#a8eee8")
	for z: float in shell:
		for side: float in [-1.0,1.0]:
			var x := side * reach
			_trim(Vector3(0.25,2.21,1.3),Vector3(x,4.21,z),"training_copper")
			_trim(Vector3(0.041,1.77,1.11),Vector3(x-side*0.133,4.21,z),"training_gold")
			for i in 5:
				_trim(Vector3(0.032,0.048,0.87),Vector3(x-side*0.16,4.72-float(i)*0.24,z),"training_bismuth")
			_trim(Vector3(0.06,0.084,0.93),Vector3(x-side*0.16,3.43,z),accent)
			_trim(Vector3(0.075,0.115,1.86),Vector3(x-side*0.12,5.68,z),"lum")
			_omni(Vector3(x-side*0.65,5.27,z),tint,0.45,7.0)

func _lighting() -> void:
	var settings := Environment.new()
	_atmosphere = settings
	settings.fog_enabled = false
	settings.fog_light_color = Color("#96b9c3")
	settings.fog_light_energy = 0.88
	_basin_fog_density = 0.00069/(3.0 if OS.has_feature("windows") and not OS.has_feature("web") else 1.0)
	settings.fog_density = 0.0
	settings.fog_sky_affect = 0.0
	settings.fog_aerial_perspective = 0.0
	settings.fog_height = 8.0
	settings.fog_height_density = 0.0
	settings.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var dusk := ProceduralSkyMaterial.new()
	dusk.sky_top_color = Color("#343a62")
	dusk.sky_horizon_color = Color("#ffbd8c")
	dusk.sky_curve = 0.22
	dusk.ground_horizon_color = Color("#ac8776")
	dusk.ground_bottom_color = Color("#524956")
	dusk.sun_angle_max = 19.0
	dusk.sun_curve = 0.17
	sky.sky_material = dusk
	_interior_sky = sky
	settings.sky = sky
	var material := ShaderMaterial.new()
	material.shader = BASIN_SKY_SHADER
	material.set_shader_parameter(&"cloud_projection",BASIN_CLOUD_PROJECTION)
	material.set_shader_parameter(&"cloud_detail_projection",BASIN_CLOUD_DETAIL_PROJECTION)
	material.set_shader_parameter(&"planet_detail",BASIN_PLANET_DETAIL)
	material.set_shader_parameter(&"planetary_motion",1.0 if sky_cycle_enabled else 0.0)
	_basin_sky = Sky.new()
	# Incremental specular convolution outside; the static fixture path
	# keeps the old single-shot quality and no radiance refreshes.
	_basin_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL if sky_cycle_enabled else Sky.PROCESS_MODE_QUALITY
	_basin_sky.radiance_size = Sky.RADIANCE_SIZE_64
	_basin_sky.sky_material = material
	_basin_sky_material = material
	RenderingServer.global_shader_parameter_set(&"crackshot_basin_motion_seconds",_environment_motion_seconds)
	RenderingServer.global_shader_parameter_set(&"crackshot_basin_sky_substep",0.0)
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	settings.ambient_light_color = Color("#c1cdda")
	settings.ambient_light_energy = 0.67
	var world_env := WorldEnvironment.new()
	world_env.environment = settings
	add_child(world_env)
	_key_light = _directional(Vector3(-53, -30, 0), Color("#daeaf0"), 0.72, true)
	_crown_sun_bias = _key_light.shadow_bias
	_crown_sun_normal_bias = _key_light.shadow_normal_bias
	_fill_light = _directional(Vector3(-26, 151, 0), Color("#e6e4da"), 0.22, false)
	# Local fixture lights are placed in their actual rotated rooms.

func update_carrier_shadow_receiver(world_position: Vector3) -> void:
	if not is_instance_valid(_key_light):
		return
	var relative := to_local(world_position)-_deck_origin
	var distance_sq := Vector2(relative.x,relative.z).length_squared()
	if is_instance_valid(open_world) and is_instance_valid(open_world.base) and is_instance_valid(open_world.base._new_hub):
		var at:Vector3=open_world.base._new_hub.to_local(world_position)
		# Either keel or the exposed track may be the closest overhead caster.
		var port:=Vector2(at.x+90.0,at.z-clampf(at.z,-90.0,88.0)).length_squared()
		var starboard:=Vector2(at.x-90.0,at.z-clampf(at.z,-90.0,88.0)).length_squared()
		var ring:=Vector2(at.x,at.z).length_squared()
		distance_sq=minf(port,minf(starboard,ring))
	# In the close directional cascade, the default clip plane misses the
	# elevated carrier while the next cascade includes it. That cuts the
	# correct shadow at a line tied to the camera, not the physical hull.
	# Keep tall casters only near Meridian, and ease back to the normal
	# depth window outside the carrier's area and inside the airlocks.
	var proximity := 1.0-smoothstep(CARRIER_SHADOW_CORE*CARRIER_SHADOW_CORE,
		CARRIER_SHADOW_FALLOFF*CARRIER_SHADOW_FALLOFF,distance_sq)
	var open_air := smoothstep(0.02,0.9,_applied_outdoor_mix)
	var pancake := roundf(lerpf(STANDARD_SHADOW_PANCAKE,CARRIER_SHADOW_PANCAKE,proximity*open_air))
	if not is_equal_approx(_key_light.directional_shadow_pancake_size,pancake):
		_key_light.directional_shadow_pancake_size = pancake

func set_sun_shadow_enabled(enabled: bool) -> void:
	if is_instance_valid(_key_light):
		_key_light.shadow_enabled = enabled

func _directional(angles: Vector3, color: Color, energy: float, shadows: bool) -> DirectionalLight3D:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.shadow_enabled = shadows and not OS.has_feature("web")
	lamp.directional_shadow_max_distance = 67.0
	lamp.directional_shadow_pancake_size = STANDARD_SHADOW_PANCAKE
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(lamp)
	return lamp

func _omni(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = ROOM_LOOK.fixture(color)
	lamp.light_energy = energy
	lamp.omni_attenuation = 1.14
	lamp.omni_range = reach
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = maxf(20.0, reach * 1.2)
	lamp.distance_fade_length = 12.0
	_interior_lights.append(lamp)
	_interior_light_colors.append(lamp.light_color)
	_interior_light_energies.append(energy)
	_room_parent.add_child(lamp)

func _envelope() -> void:
	var deck := _solid("Foundation", Vector3(FLOOR_WIDTH, 0.36, FLOOR_LENGTH), Vector3(0, -0.22, FLOOR_CENTER_Z), "floor")
	# Continue the world-projected walking tread from the west link.
	# Keep the Hall's original foundation/collision and all lane markings.
	var deck_visual := deck.get_child(1) as MeshInstance3D
	deck_visual.material_override = open_world.base.side_portal_tread_material()
	# This full-height shell is physical. Only dressed structures below the roof are avoided
	# when laying out the free jumping lanes. Lights/ribs are non-blocking decorations.
	_solid("Main physical ceiling", Vector3(FLOOR_WIDTH, 0.30, FLOOR_LENGTH), Vector3(0, ROOF_UNDERSIDE + 0.15, FLOOR_CENTER_Z), "dark", Vector3.ZERO, false)
	for dir: float in [-1.0, 1.0]:
		var x := dir * 23.55
		_solid("Full height side shell", Vector3(0.85, ROOF_UNDERSIDE, FLOOR_LENGTH), Vector3(x, ROOF_UNDERSIDE * 0.5, FLOOR_CENTER_Z), "concrete", Vector3.ZERO, false)
		var inside := x - dir * 0.46
		_blocking_dressing("Side plinth", Vector3(0.14, 1.42, FLOOR_LENGTH - 0.3), Vector3(inside, 0.69, FLOOR_CENTER_Z), "foundation")
		_trim(Vector3(0.16, 0.055, FLOOR_LENGTH - 0.3), Vector3(inside, 1.43, FLOOR_CENTER_Z), "mint")
		_trim(Vector3(0.34, 0.38, FLOOR_LENGTH - 0.3), Vector3(inside, 8.85, FLOOR_CENTER_Z), "slate")
		_trim(Vector3(0.09, 1.20, FLOOR_LENGTH - 0.36), Vector3(inside + dir * 0.024, 10.6, FLOOR_CENTER_Z), "window")
		_trim(Vector3(0.10, 0.19, FLOOR_LENGTH - 0.3), Vector3(inside - dir * 0.028, 10.02, FLOOR_CENTER_Z), "rail")
		for j in 9:
			var z := 10.5 - j * 7.5
			_framing(dir, z)
			if j < 8:
				var bay := z - 3.75
				_blocking_dressing("Side service panel", Vector3(0.16, 1.46, 4.45), Vector3(inside - dir * 0.12, 2.41, bay), "shell")
				_trim(Vector3(0.19, 0.30, 4.48), Vector3(inside - dir * 0.13, 3.29, bay), "slate")
				_trim(Vector3(0.23, 0.07, 3.91), Vector3(inside - dir * 0.18, 3.43, bay), "lum")
				if j % 2 == 0:
					for v in 6:
						_trim(Vector3(0.14, 0.055, 1.55), Vector3(inside - dir * 0.18, 2.67 - v * 0.095, bay + 1.03), "slate")
	_portal_wall("Entry bulkhead", 46.8, 13.10, 13.1, 6.7, "concrete")
	_portal_wall("Downrange backstop", 46.8, -52.10, 13.1, 6.7, "slate")

func _framing(dir: float, z: float) -> void:
	var x := dir * 22.87
	_blocking_dressing("Side support column", Vector3(0.53, 8.92, 0.68), Vector3(x, 4.46, z), "foundation")
	_blocking_dressing("Column foot", Vector3(0.57, 0.44, 0.90), Vector3(x - dir * 0.05, 0.22, z), "dark")
	_blocking_dressing("Column housing", Vector3(0.32, 1.34, 0.70), Vector3(x - dir * 0.30, 2.50, z), "rail")
	_trim(Vector3(0.33, 0.08, 0.72), Vector3(x - dir * 0.31, 3.11, z), "orange")
	_beam(Vector3(x, 8.50, z), Vector3(dir * 19.5, 10.9, z), 0.54, "foundation")
	_beam(Vector3(x - dir * 0.30, 8.58, z - 0.38), Vector3(dir * 19.5, 10.91, z - 0.38), 0.065, "rail")

func _range_ready_bays() -> void:
	# Small, furnished side bays frame the view without obstructing the entrance,
	# slide lane or west shutter. The main steel floor continues through this
	# bay; a second rectangular finish used to mask it at the approach.
	for dir: float in [-1.0, 1.0]:
		# One continuous recessed guide from connector to connector.
		_recessed_floor_guide(Vector3(dir*4.60,0,FLOOR_CENTER_Z),FLOOR_LENGTH,false,"floor_guide_amber")
		for j in 7:
			_trim(Vector3(0.10, 0.020, 0.56), Vector3(dir * 3.45, -0.016, 2.30 + j * 1.46), "rail")
			_trim(Vector3(0.59, 0.022, 0.085), Vector3(dir * 2.43, -0.014, 2.30 + j * 1.46), "slate")
		var bx := dir * 17.0
		_solid("Dispatch bay equipment wall", Vector3(7.20, 3.75, 0.35), Vector3(bx, 1.83, 5.9), "slate")
		_trim(Vector3(7.26, 0.12, 0.51), Vector3(bx, 3.73, 5.89), "rail")
		for j in 5:
			var hatch_x := bx + (j - 2.0) * 1.31
			_trim(Vector3(1.15, 1.28, 0.13), Vector3(hatch_x, 1.10, 6.10), "shell")
			_trim(Vector3(0.71, 0.073, 0.06), Vector3(hatch_x, 1.39, 6.19), "dark")
			_trim(Vector3(0.12, 0.049, 0.06), Vector3(hatch_x + 0.30, 1.33, 6.21), "mint" if j % 2 == 0 else "orange")
		_trim(Vector3(5.80, 1.13, 0.08), Vector3(bx, 2.55, 6.12), "dark")
		_label("LOADOUT SERVICE" if dir < 0.0 else "SURVEY OPERATIONS", Vector3(bx, 2.77, 6.18), "#defff4", 36, 0.009,Vector2(5.4,.55))
		for end: float in [-1.0, 1.0]:
			_solid("Bench support", Vector3(0.24, 0.47, 0.57), Vector3(bx + end * 2.18, 0.21, 9.64), "dark")
		_solid("Ready-room bench", Vector3(5.0, 0.16, 0.72), Vector3(bx, 0.48, 9.64), "slate")
		_blocking_dressing("Bench seat pad", Vector3(4.97, 0.04, 0.68), Vector3(bx, 0.565, 9.64), "orange_paint" if dir > 0 else "teal_paint")
		_trim(Vector3(6.78, 0.08, 0.17), Vector3(bx, 3.28, 6.23), "mint" if dir < 0.0 else "ember")
		_omni(Vector3(bx, 4.95, 7.8), Color("#abebec") if dir < 0.0 else Color("#ffcb9d"), 0.42, 8.8)
	_blocking_dressing("Dispatch overhead sign", Vector3(11.2, 1.73, 0.23), Vector3(0, 5.15, 2.65), "dark")
	_trim(Vector3(11.3, 0.07, 0.34), Vector3(0, 6.05, 2.65), "mint")
	_label("PRESSURE HALL", Vector3(0, 5.43, 2.79), "#e7fff7", 63, 0.011,Vector2(10.5,1.05))

func _course() -> void:
	# Keep the proven route and colliders near spawn, then extend into a deeper two-lane back range.
	for x: float in [-12.0, -7.30]:
		_solid("Vault block", Vector3(2.8, 0.82, 3.3), Vector3(x, 0.41, 4.2), "slate",Vector3.ZERO,true,.073)
		_blocking_dressing("Vault block cap", Vector3(2.84, 0.07, 3.32), Vector3(x, 0.84, 4.2), "rail")
	_solid("Raised firing deck", Vector3(4.4, 2.1, 10.7), Vector3(-11.20, 1.05, -10.7), "foundation",Vector3.ZERO,true,.091)
	_blocking_dressing("Raised firing deck cap", Vector3(4.42, 0.065, 10.73), Vector3(-11.20, 2.11, -10.7), "rail")
	_solid("Firing deck ramp", Vector3(3.2, 0.19, 6.4), Vector3(-11.20, 1.01, -2.48), "floor_alt", Vector3(0.334, 0, 0))
	for x: float in [-12.72, -9.68]:
		_trim(Vector3(0.055, 0.035, 6.38), Vector3(x, 1.123, -2.52), "mint", Vector3(0.334, 0, 0))
	_solid("Deck return high", Vector3(4.4, 0.96, 2.0), Vector3(-11.2, 0.48, -17.02), "slate",Vector3.ZERO,true,.072)
	_solid("Deck return low", Vector3(4.4, 0.48, 1.35), Vector3(-11.2, 0.24, -18.66), "foundation",Vector3.ZERO,true,.056)
	for i in 13:
		var z := -15.6 + i * 0.80
		_trim(Vector3(0.055, 0.051, 0.55), Vector3(-8.98, 1.98, z), "violet")
	_trim(Vector3(0.12, 0.22, 10.8), Vector3(-8.97, 1.83, -10.7), "rail")
	for x: float in [5.0, 8.1]:
		_solid("Slide gate post", Vector3(0.31, 2.0, 1.25), Vector3(x, 1.0, 1.2), "foundation",Vector3.ZERO,true,.045)
		_trim(Vector3(0.055, 1.78, 1.29), Vector3(x, 1.0, 1.2), "mint")
		_trim(Vector3(0.37, 0.15, 1.32), Vector3(x, 0.15, 1.2), "orange_paint")
	_solid("Slide gate roof", Vector3(3.4, 0.39, 1.27), Vector3(6.55, SLIDE_UNDERSIDE + 0.195, 1.20), "dark",Vector3.ZERO,true,.045)
	_trim(Vector3(3.41, 0.043, 1.29), Vector3(6.55, 1.504, 1.20), "slip")
	_hazard(Vector3(6.55, 1.32, 1.849), 3.15, 0.19)
	# Fit a separate caption plaque above the existing striped roof face.
	# Its bottom meets the roof top; the original opening is unchanged.
	_trim(Vector3(3.30,.36,.09),Vector3(6.55,SLIDE_UNDERSIDE+.39+.18,1.835),"dark")
	_label("LOW CLEARANCE", Vector3(6.55,SLIDE_UNDERSIDE+.39+.18,1.892), "#f2dcc4", 24, 0.0065,Vector2(3.10,.26))
	_cover(Vector3(3.2, 1.07, 1.37), Vector3(4.3, 0.535, -7.7), "orange")
	_cover(Vector3(1.75, 1.43, 2), Vector3(10.5, 0.715, -12.4), "mint")
	_cover(Vector3(3.0, 1.35, 1.35), Vector3(-4.7, 0.675, -14.5), "mint")
	_cover(Vector3(1.42, 0.79, 1.37), Vector3(1.9, 0.395, -19.8), "orange")
	_cover(Vector3(1.2, 0.68, 1.2), Vector3(-3.7, 0.34, 0.45), "violet")
	_cover(Vector3(2.75, 1.30, 1.55), Vector3(-5.9, 0.65, -32.25), "mint")
	# The reported orange cargo cube at (+11.1,-29.85) occupied the
	# clear eastern practice aisle; keep the deliberate cover elsewhere.
	_cover(Vector3(2.2, 1.0, 1.3), Vector3(-11.0, 0.5, -40.3), "violet")
	_breakaway(Vector3(2.7, 1.8, 0.20), Vector3(12.9, 0.90, -5.6))
	for x: float in [11.4, 14.4]:
		_solid("Breach frame", Vector3(0.31, 2.35, 0.26), Vector3(x, 1.175, -5.6), "slate")
		_trim(Vector3(0.10, 1.95, 0.07), Vector3(x, 1.18, -5.442), "orange")
	_blocking_dressing("Breach header", Vector3(3.33, 0.25, 0.33), Vector3(12.9, 2.35, -5.60), "dark")
	_label("BREACH", Vector3(12.9, 2.35, -5.42), "#ffdbc0", 25, 0.0065,Vector2(3.13,.18))

func _landmarks() -> void:
	# Exposed roof truss, side pipe runs and material transitions make the hall read as a structure.
	for j in 9:
		var z := 10.5 - j * 7.5
		_trim(Vector3(40.0, 0.36, 0.67), Vector3(0, 11.14, z), "foundation")
		_trim(Vector3(40.0, 0.21, 0.33), Vector3(0, 12.22, z), "rail")
		for i in 12:
			var a := -19.0 + i * 3.45
			_beam(Vector3(a, 11.33, z), Vector3(a + 1.73, 12.15, z), 0.125, "slate")
			_beam(Vector3(a + 1.73, 12.15, z), Vector3(a + 3.45, 11.33, z), 0.125, "slate")
		for x: float in [-13.0, -5.2, 5.2, 13.0]:
			_trim(Vector3(2.62, 0.17, 0.62), Vector3(x, 10.89, z), "dark")
			_trim(Vector3(2.29, 0.033, 0.40), Vector3(x, 10.79, z), "lum")
	for x: float in [-20.3, 20.3]:
		var direction := signf(x)
		_pipe(0.17, 64.6, Vector3(x, 10.52, FLOOR_CENTER_Z), Vector3(PI * 0.5, 0, 0), "orange_paint")
		_pipe(0.106, 64.6, Vector3(x + direction * 0.47, 10.50, FLOOR_CENTER_Z), Vector3(PI * 0.5, 0, 0), "rail")
		for z: float in [9.0, -4.0, -18.0, -33.5, -47.0]:
			_pipe(0.24, 0.19, Vector3(x, 10.52, z), Vector3(PI * 0.5, 0, 0), "rail")
	for x: float in [-15.0, 15.0]:
		_trim(Vector3(0.21, 0.033, 62.3), Vector3(x, -0.022, -19.55), "orange_paint")
	for j in 20:
		var z := 10.5 - j * 3.05
		for x: float in [-6.9, 6.9]:
			_trim(Vector3(0.061, 0.014, 1.48), Vector3(x, -0.021, z), "orange_paint")
	for z: float in [6.3, -8.5, -23.4, -43.8]:
		for x: float in [-9.85, 9.85]:
			_trim(Vector3(4.9, 0.015, 0.062), Vector3(x, -0.020, z), "rail")
	_gate_facade(-51.54)
	_stencils()
	_far_target_consoles()

func _portal_wall(label_text: String, width: float, z: float, aperture: float, height: float, material: String) -> void:
	var side_width := (width - aperture) * 0.5
	for side: float in [-1.0, 1.0]:
		_solid(label_text + " wing", Vector3(side_width, ROOF_UNDERSIDE, 0.88), Vector3(side * (aperture * 0.5 + side_width * 0.5), ROOF_UNDERSIDE * 0.5, z), material, Vector3.ZERO, false)
	_solid(label_text + " lintel", Vector3(aperture, ROOF_UNDERSIDE - height, 0.88), Vector3(0, (ROOF_UNDERSIDE + height) * 0.5, z), material, Vector3.ZERO, false)

func _gate_facade(z: float) -> void:
	for x: float in [-18.8, -8.4, 8.4, 18.8]:
		_blocking_dressing("Bulkhead pilaster", Vector3(2.10, 7.58, 0.60), Vector3(x, 4.18, z), "foundation")
		_blocking_dressing("Bulkhead pilaster face", Vector3(1.09, 6.4, 0.66), Vector3(x, 4.13, z + 0.24), "shell")
		_trim(Vector3(0.13, 4.50, 0.70), Vector3(x, 4.75, z + 0.28), "mint")
	var front := 1.0
	var face_z := z + 0.40 * front
	for x: float in [-6.89, 6.89]:
		_blocking_dressing("Shutter jamb", Vector3(0.63, 7.72, 0.88), Vector3(x, 3.83, face_z), "dark")
		_trim(Vector3(0.22, 6.19, 0.040), Vector3(x, 3.46, face_z + 0.46 * front), "orange")
	_blocking_dressing("Shutter frame lintel", Vector3(14.45, 0.60, 0.88), Vector3(0, 7.35, face_z), "dark")
	_trim(Vector3(13.55, 0.12, 0.045), Vector3(0, 7.21, face_z + 0.47 * front), "mint")
	var door := AnimatableBody3D.new()
	door.name = "Foundry safety shutter"
	door.collision_layer = 1
	door.collision_mask = 0
	door.position = Vector3(0, 3.41, face_z + 0.08 * front)
	var door_shape := BoxShape3D.new()
	door_shape.size = Vector3(13.50, 6.96, 0.44)
	var collider := CollisionShape3D.new()
	collider.shape = door_shape
	door.add_child(collider)
	_room_parent.add_child(door, true)
	_door_mesh(door, door_shape.size, Vector3.ZERO, "slate")
	for j in 13:
		_door_mesh(door, Vector3(13.34, 0.039, 0.464), Vector3(0, -2.91 + j * 0.485, 0), "dark")
	for x: float in [-6.39, 6.39]:
		_door_mesh(door, Vector3(0.10, 6.41, 0.48), Vector3(x, 0, 0), "orange_paint")
	_door_mesh(door, Vector3(13.33, 0.15, 0.47), Vector3(0, -3.40, 0), "foundation")
	var lift := LiftDoor.new()
	lift.body = door
	lift.closed_y = door.position.y
	_doors.append(lift)
	foundry_door = door
	# Keep the caption on the shutter lintel, above its separate mint trim.
	_label("SENTRY FOUNDRY", Vector3(0, 7.46, face_z + 0.50), "#dcfff0", 34, 0.010, Vector2(14.21, .34))

func _door_mesh(body: Node3D, size: Vector3, at: Vector3, material: String) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.material_override = mats[material]
	node.position = at
	body.add_child(node)

func _stencils() -> void:
	_label("ELEVATION", Vector3(-11.2, 2.66, 0.46), "#e4d5fc", 29, 0.008)
	_label("NEAR  /  26 FT", Vector3(-3.65, 2.12, 0.10), "#ffd3b6", 24, 0.009)
	_label("MID  /  52 FT", Vector3(4.25, 2.39, -7.49), "#c1fff0", 26, 0.010)
	_label("105 FT", Vector3(0, 3.32, -24.5), "#ffdfac", 30, 0.011)
	_label("LONG BANK", Vector3(-9.38, 3.57, -43.25), "#d2f8f0", 32, 0.012)
	# Distinct near-launch hatch and floor service runners, independent of navigation collision.
	for x: float in [-3.74, 3.74]:
		_trim(Vector3(0.17, 0.022, 4.56), Vector3(x, -0.022, 8.50), "teal_paint")
		for idx in 3:
			_trim(Vector3(0.47, 0.009, 0.060), Vector3(x, -0.010, 8.86 - idx * 0.46), "lum")
	_trim(Vector3(7.40, 0.017, 0.106), Vector3(0, -0.020, 6.22), "rail")

func _far_target_consoles() -> void:
	# Low maintenance hardware remains; exposed targets use their own stands.
	for x: float in [-10.0, -8.7, 14.9, 16.9]:
		var z := -43.70 if x < 0.0 else -37.75
		_blocking_dressing("Far target control console", Vector3(0.62, 0.83, 0.35), Vector3(x, 0.41, z), "slate")
		_blocking_dressing("Far target console post", Vector3(0.22, 0.51, 0.15), Vector3(x, 1.05, z), "rail")
		_trim(Vector3(0.31, 0.055, 0.037), Vector3(x, 0.64, z + 0.186), "mint")

func _targets() -> void:
	_plate(Vector3(-4.35, 1.16, 0.02), Color("#ff8e67"), 52.0)
	_plate(Vector3(-2.79, 1.15, -1.15), Color("#ff8e67"), 52.0)
	_plate(Vector3(3.60, 1.73, -7.46), Color("#5affdf"), 90.0, 1.07)
	_plate(Vector3(5.25, 1.68, -7.50), Color("#5affdf"), 90.0, 1.07)
	_plate(Vector3(-11.15, 3.05, -10.72), Color("#bc94ff"), 95.0, 2.10)
	_plate(Vector3(-12.15, 3.04, -13.00), Color("#bc94ff"), 95.0, 2.10)
	_plate(Vector3(-0.50, 1.82, -24.40), Color("#ffca75"), 100.0)
	_plate(Vector3(0.95, 1.52, -24.88), Color("#ffca75"), 100.0)
	_plate(Vector3(-10.0, 1.86, -43.50), Color("#73ebef"), 105.0)
	_plate(Vector3(-8.70, 2.23, -43.50), Color("#73ebef"), 105.0)
	_plate(Vector3(14.9, 1.66, -37.55), Color("#ffae65"), 100.0)
	_plate(Vector3(16.9, 2.18, -37.55), Color("#ffae65"), 100.0)

	# Keep the twelve fixed shots. These three overhead runners add a
	# graduated tracking lane without putting floor props back in the aisle.
	_pressure_runner(Vector3(-4.80,3.25,-5.70),3.05,3.50,0.18,Color("#74f0e4"),"01  /  SWEEP")
	_pressure_runner(Vector3(6.0,3.45,-16.55),3.60,2.72,3.27,Color("#f6b476"),"02  /  TRACK")
	_pressure_runner(Vector3(1.0,4.10,-31.40),5.00,2.35,1.03,Color("#cb9cff"),"03  /  LEAD")
	_tick_pressure_runners(0.0)

func _pressure_runner(center: Vector3, reach: float, period: float, phase: float,
		accent: Color, instruction: String) -> void:
	var kit := {"center":center,"reach":reach,"period":period,"phase":phase}
	_trim(Vector3(reach*2.+1.07,.13,.35),center+Vector3(0,.53,-.12),"rail")
	_trim(Vector3(reach*2.+.80,.042,.09),center+Vector3(0,.56,.090),"teal_paint")
	for sign_x: float in [-1.,1.]:
		var bracket := center+Vector3(sign_x*(reach+.40),.53,-.12)
		_trim(Vector3(.28,.26,.44),bracket,"foundation")
		_beam(bracket+Vector3.UP*.09,Vector3(bracket.x,ROOF_UNDERSIDE,bracket.z),.062,"slate")
	_label(instruction,center+Vector3(0,.77,.16),"#cbece6",24,.008,Vector2(reach*2.+.8,.29))
	var body: StaticBody3D = _plate(center,accent,58.0,center.y,false,true)
	# It travels with the scoring plate and disappears when the plate drops.
	_door_mesh(body.plate,Vector3(.166,.23,.118),Vector3(0,.466,-.063),"rail")
	kit.body = body
	_pressure_runners.append(kit)

func _tick_pressure_runners(delta: float) -> void:
	_pressure_runner_seconds = fposmod(_pressure_runner_seconds+delta,172800.)
	for rail: Dictionary in _pressure_runners:
		if rail.body.gone:
			continue
		var center: Vector3 = rail.center
		center.x += float(rail.reach)*sin(float(rail.phase)+_pressure_runner_seconds*TAU/float(rail.period))
		rail.body.position = center

func _tutorial() -> void:
	const START := -54.35
	const END := TUTORIAL_END_Z
	var length := START - END + 0.12
	var middle := (START + END) * 0.5
	_solid("Training lab foundation", Vector3(14.16, 0.36, length), Vector3(0, -0.22, middle), "floor_alt")
	_solid("Training lab roof", Vector3(14.18, LAB_ROOF_THICKNESS, length), Vector3(0, LAB_ROOF_Y, middle), "dark", Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		_solid("Training lab side shell", Vector3(0.48, 6.63, length), Vector3(side * 6.94, 3.29, middle), "concrete")
		_trim(Vector3(0.15, 0.13, length - 0.10), Vector3(side * 6.66, 0.48, middle), "mint")
		_recessed_floor_guide(Vector3(side*4.60,0,middle-.03),length-.06,false,"floor_guide_amber")
	for z: float in [-56.8, -63.2, -70.3, -78.2, -85.9, -93.4, -102.3, -110.9, -120.4, -130.0, -139.3, -146.5]:
		_trim(Vector3(13.30, 0.23, 0.46), Vector3(0, 6.40, z), "foundation")
		_trim(Vector3(4.15, 0.043, 0.30), Vector3(0, 6.243, z), "lum")
		_omni(Vector3(0, 5.58, z), Color("#b8ecff"), 0.57, 10.0)
	_label("TRAINING LAB", Vector3(0, 4.24, -56.55), "#def8ee", 57, 0.012)
	_tutorial_board("01  /  MOVE", "WASD MOVE   SHIFT RUN   Q DASH
SPACE JUMP ×2 / HOLD TO CLIMB
CTRL CROUCH / SLIDE WHILE RUNNING", -61.55, -4.45, "violet")
	_tutorial_board("02  /  SHOOT", "LMB FIRE   RMB AIM   R RELOAD
1–4 WEAPONS   I INSPECT", -69.30, 4.35, "mint")
	_tutorial_board("03  /  BREACH", "G HOLD / RELEASE TO THROW
DOUBLE G ROLL   TAB CHARGED SUPER
BREACH, THEN SLIDE THROUGH.", -78.02, -4.32, "orange")
	_solid("Tutorial jump block", Vector3(3.16, 0.89, 1.13), Vector3(0, 0.405, -62.10), "slate")
	_trim(Vector3(3.0, 0.065, 1.05), Vector3(0, 0.86, -62.1), "violet")
	_solid("Tutorial slide lintel", Vector3(3.85, 0.49, 1.36), Vector3(0, 1.335, -65.65), "slate")
	for x: float in [-2.10, 2.10]:
		_solid("Tutorial slide foot", Vector3(0.36, 1.57, 1.38), Vector3(x, 0.745, -65.65), "slate")
		_trim(Vector3(0.24, 0.15, 1.40), Vector3(x, 1.42, -65.65), "violet")
	_plate(Vector3(-2.9, 1.26, -72.13), Color("#5affdf"), 65.0, -0.04, true)
	_plate(Vector3(-4.75, 1.49, -73.7), Color("#67ebf3"), 82.0, -0.04, true)
	_cover(Vector3(1.78, 0.79, 1.36), Vector3(-4.89, 0.36, -70.60), "mint")
	_breakaway(Vector3(2.70, 1.79, 0.19), Vector3(0, 0.855, -81.54))
	for side: float in [-1.0, 1.0]:
		_solid("Training breach jamb", Vector3(0.26, 2.14, 0.31), Vector3(side * 1.48, 1.03, -81.54), "slate")
		_trim(Vector3(0.10, 1.51, 0.033), Vector3(side * 1.48, 1.00, -81.36), "orange")
	_solid("Training breach lintel", Vector3(3.23, 0.24, 0.41), Vector3(0, 1.88, -81.54), "dark")
	_tutorial_board("04  /  LIVE SCOUT", "USE PHYSICAL COVER TO BREAK LINE OF SIGHT.", -87.25, -4.46, "orange")
	_tutorial_board("05  /  MELEE", "TAP F MELEE   HOLD E FIELD TOOLS", -108.35, 4.36, "mint")
	# A physical dogleg keeps the first three drills safe, including jumps.
	_tutorial_baffle("Scout outer safety baffle", -3.0, -89.5, "orange")
	_tutorial_baffle("Scout inner safety baffle", 3.0, -94.3, "orange")
	_tutorial_baffle("Squad safety baffle", -3.0, -111.0, "mint")
	for at: Vector3 in [Vector3(2.62, 0.95, -100.2), Vector3(-0.15, 0.64, -105.55),
			Vector3(-3.84, 0.96, -116.5), Vector3(2.74, 0.88, -119.2),
			Vector3(0.0, 0.84, -123.75), Vector3(-3.86, 0.62, -127.4), Vector3(4.22, 0.82, -126.8),
			Vector3(-3.26, 0.64, -138.2), Vector3(4.07, 0.66, -140.5)]:
		_cover(Vector3(2.16, at.y * 2.0, 1.56), at, "orange" if at.z > -110.0 else "mint",true)
	for x: float in [-4.45, 4.45]:
		_trim(Vector3(0.12, 0.022, 49.0), Vector3(x, -0.020, -121.0), "orange_paint")
	_label("COVER BAY", Vector3(0, 4.65, -113.3), "#ffcc97", 40, 0.013)
	_spawn_tutorial_robot(Vector3(-3.55, 0.07, -101.25), 80, 5.0, -108.45, -95.9, 12.7)
	_spawn_tutorial_robot(Vector3(-4.42, 0.07, -120.7), 80, 5.0, -130.0, -113.0, 14.2)
	_spawn_tutorial_robot(Vector3(4.7, 0.07, -122.9), 105, 6.0, -130.6, -113.0, 15.2)
	_spawn_tutorial_robot(Vector3(-4.32, 0.07, -144.2), 115, 6.0, -146.0, -130.0, 15.2)
	_spawn_tutorial_robot(Vector3(3.45, 0.07, -145.2), 145, 7.0, -146.0, -130.0, 15.5)
	_solid("Tutorial end pressure bulkhead",Vector3(14.15,6.7,0.62),Vector3(0,3.29,END+0.24),"slate")
	_tutorial_clear_label = _label("CLEAR THE LIVE-FIRE DRILL",Vector3(0,3.55,END+0.59),"#defff3",41,0.012)
	var return_sign := _label("RETURN TO " + ShipIdentity.ATRIUM,Vector3(0,2.65,END+0.59),"#9dffeb",45,0.012)
	return_sign.name = "TutorialReturnSign"
	for side: float in [-1.0,1.0]:
		_trim(Vector3(.16,.023,TUTORIAL_RETURN_FRONT-.7),
			Vector3(side*(TUTORIAL_RETURN_HALF_WIDTH-.08),-.019,END+(TUTORIAL_RETURN_FRONT+.7)*.5),"mint")
	_trim(Vector3(2.5,.023,.14),Vector3(0,-.019,END+TUTORIAL_RETURN_FRONT-.08),"mint")


func _tutorial_entry_shutter(z: float) -> void:
	for side: float in [-1.0,1.0]:
		_solid("Tutorial entry jamb",Vector3(1.4,6.63,0.65),Vector3(side*6.36,3.30,z),"slate")
	_solid("Tutorial entry lintel",Vector3(11.4,1.35,0.65),Vector3(0,5.91,z),"slate")
	var leaf := AnimatableBody3D.new()
	leaf.name = "Tutorial safety shutter"
	leaf.position = Vector3(0,2.56,z)
	leaf.collision_layer = 1
	leaf.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(11.35,5.24,0.41)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	leaf.add_child(hit)
	_room_parent.add_child(leaf)
	_door_mesh(leaf,shape.size,Vector3.ZERO,"slate")
	for index in 10:
		_door_mesh(leaf,Vector3(11.2,0.051,0.424),Vector3(0,-2.25+index*0.5,0),"dark")
	var lift := LiftDoor.new()
	lift.body = leaf
	lift.closed_y = leaf.position.y
	_doors.append(lift)
	tutorial_door = leaf
	_label("TUTORIAL",Vector3(0,5.66,z+0.31),"#ebfff5",39,0.012,Vector2(10.9,.72))

func _tutorial_baffle(name_text: String, x: float, z: float, hue: String) -> void:
	_solid(name_text, Vector3(7.56, 6.62, 0.54), Vector3(x, 3.27, z), "foundation")
	var edge := x - signf(x) * 3.68
	_trim(Vector3(0.19, 5.78, 0.57), Vector3(edge, 2.96, z), hue)
	_trim(Vector3(7.32, 0.08, 0.57), Vector3(x, 3.78, z), hue)

func _spawn_tutorial_robot(at: Vector3, hp: float, hit: float, _min_z: float, _max_z: float, reach: float) -> void:
	var bot = Guard.new()
	bot.set_meta(&"awareness_squad",&"tutorial")
	bot.name = "TrainingRobot_%02d" % (tutorial_enemies.size() + 1)
	bot.position = at
	bot.rotation.y = PI + (0.28 if at.x<0.0 else -0.28)
	bot.max_health = hp
	bot.attack_damage = hit
	# Keep the rotated corridor's world-Z bounds inside its flank walls.
	bot.arena_min_z = _deck_origin.z - 6.45
	bot.arena_max_z = _deck_origin.z + 6.45
	bot.notice_radius = reach
	bot.spawn_delay = 0.58 + tutorial_enemies.size() * 0.22
	bot.attack_repeat_delay = 2.87 + tutorial_enemies.size() * 0.18
	_room_parent.add_child(bot)
	bot.active = false
	bot.defeated.connect(func(): enemy_down.emit())
	tutorial_enemies.append(bot)

func _tutorial_board(title: String, instructions: String, z: float, x: float, hue: String) -> void:
	_blocking_dressing("Tutorial instruction board", Vector3(4.02, 1.53, 0.18), Vector3(x, 2.25, z), "dark")
	_trim(Vector3(3.93, 0.056, 0.043), Vector3(x, 2.99, z + 0.108), hue)
	_label(title, Vector3(x, 2.67, z + 0.115), "#ffd4a2", 30, 0.009,Vector2(3.72,.40))
	_label(instructions, Vector3(x, 2.05, z + 0.116), "#e0fbf0", 19, 0.008,Vector2(3.72,.76))

func _robot_range() -> void:
	# Different room from Pressure Hall, with two long attack lanes flanking an open center.
	const WIDTH := 41.0
	const DEPTH := 51.0
	const CENTRE_Z := -12.0
	_solid("Foundry floor", Vector3(WIDTH, 0.36, DEPTH), Vector3(0, -0.22, CENTRE_Z), "floor_alt")
	_solid("Foundry roof", Vector3(WIDTH, 0.30, DEPTH), Vector3(0, ROOF_UNDERSIDE + 0.15, CENTRE_Z), "dark", Vector3.ZERO, false)
	for dir: float in [-1.0, 1.0]:
		var x := dir * 20.12
		_solid("Foundry side shell", Vector3(0.78, ROOF_UNDERSIDE, DEPTH), Vector3(x, ROOF_UNDERSIDE * 0.5, CENTRE_Z), "concrete", Vector3.ZERO, false)
		_blocking_dressing("Foundry wall plinth", Vector3(0.21, 1.14, DEPTH - 0.21), Vector3(x - dir * 0.46, 0.52, CENTRE_Z), "foundation")
		_trim(Vector3(0.22, 0.064, DEPTH - 0.21), Vector3(x - dir * 0.48, 1.11, CENTRE_Z), "orange")
		for j in 7:
			var z := 9.0 - j * 7.2
			_blocking_dressing("Foundry frame", Vector3(0.51, 8.21, 0.74), Vector3(x - dir * 0.79, 4.10, z), "slate")
			_beam(Vector3(x - dir * 0.82, 7.95, z), Vector3(dir * 15.43, 10.32, z), 0.41, "foundation")
			_trim(Vector3(0.60, 3.20, 0.18), Vector3(x - dir * 1.04, 4.15, z), "orange")
			for stripe in range(6):
				_trim(Vector3(0.075, 0.027, 0.89), Vector3(dir * 10.6, -0.020, z - stripe * 0.90), "orange_paint")
		_recessed_floor_guide(Vector3(dir*4.60,0,CENTRE_Z),DEPTH,false,"floor_guide_amber")
	_portal_wall("Foundry entry wall", WIDTH, 13.0, 13.1, 6.7, "foundation")
	_solid("Foundry end wall", Vector3(WIDTH, ROOF_UNDERSIDE, 0.76), Vector3(0, ROOF_UNDERSIDE * 0.5, -37.18), "foundation", Vector3.ZERO, false)
	for z: float in [8.8, -5.5, -18.70, -32.0]:
		_trim(Vector3(33.0, 0.34, 0.52), Vector3(0, 10.75, z), "slate")
		for x: float in [-13.0, -4.3, 4.3, 13.0]:
			_trim(Vector3(2.26, 0.17, 0.57), Vector3(x, 10.53, z), "dark")
			_trim(Vector3(2.02, 0.035, 0.46), Vector3(x, 10.432, z), "lum")
	for x: float in [-17.1, 17.1]:
		_pipe(0.19, 47.9, Vector3(x, 8.85, -12.08), Vector3(PI * 0.5, 0, 0), "orange_paint")
		_pipe(0.09, 47.9, Vector3(x * 1.018, 8.55, -12.08), Vector3(PI * 0.5, 0, 0), "rail")
		_trim(Vector3(0.059, 0.025, 47), Vector3(x, -0.02, CENTRE_Z), "orange")
	_blocking_dressing("Foundry end face", Vector3(18.5, 6.7, 0.36), Vector3(0, 3.7, -36.44), "slate")
	_trim(Vector3(17.7, 0.11, 0.21), Vector3(0, 6.7, -36.18), "orange")
	_label("SENTRY FOUNDRY", Vector3(0, 4.93, -36.20), "#f9d5ae", 86, 0.014,Vector2(17.0,1.8))
	_label("PRESSURE HALL", Vector3(0, 5.70, 12.45), "#dbf8ec", 32, 0.010).rotation.y = PI
	for dir: float in [-1.0, 1.0]:
		_cover(Vector3(2.82, 1.09, 1.61), Vector3(dir * 8.9, 0.545, 2.7), "orange")
		_cover(Vector3(2.83, 1.28, 2.82), Vector3(dir * 3.8, 0.64, -8.4), "mint")
		_cover(Vector3(2.49, 1.52, 3.61), Vector3(dir * 14.0, 0.76, -13.3), "orange")
		_cover(Vector3(2.54, 1.23, 2.01), Vector3(dir * 10.2, 0.615, -28.6), "mint")
	_solid("Foundry pad", Vector3(5.1, 0.33, 5.8), Vector3(0, 0.125, -16.9), "slate")
	_trim(Vector3(4.95, 0.045, 0.10), Vector3(0, 0.302, -14.02), "orange")
	_cover(Vector3(2.7, 1.22, 2.4), Vector3(0, 0.90, -17.1), "orange")
	_cover(Vector3(2.9, 1.41, 2.2), Vector3(0, 0.705, -27.15), "orange")
	_breakaway(Vector3(2.56, 1.78, 0.19), Vector3(-10.5, 0.89, -15.63))
	for x: float in [-11.88, -9.12]:
		_solid("Foundry breach frame", Vector3(0.25, 2.28, 0.25), Vector3(x, 1.14, -15.63), "slate")
	_blocking_dressing("Foundry breach header", Vector3(2.97, 0.23, 0.28), Vector3(-10.50, 2.12, -15.63), "dark")
	_omni(Vector3(0.0, 5.5, -16.3), Color("#ffbc84"), 0.70, 14.5)
	var spawn_bays: Array[Vector3] = [
		Vector3(-6.1, 0.07, -1.7), Vector3(6.5, 0.07, -2.85),
		Vector3(-13.1, 0.07, -6.7), Vector3(13.7, 0.07, -8.7),
		Vector3(-7.67, 0.07, -17.85), Vector3(8.3, 0.07, -17.45),
		Vector3(-15.85, 0.07, -24.4), Vector3(16.15, 0.07, -24.6),
		Vector3(-6.0, 0.07, -31.9), Vector3(6.8, 0.07, -32.0),
	]
	for at in spawn_bays:
		_spawn_robot(at)

func _spawn_robot(at: Vector3) -> void:
	var bot = Guard.new()
	var index := enemies.size()
	var kind := "Sentry"
	bot.max_health = 140.0
	bot.attack_damage = 7.0
	if index in [0, 3, 6]:
		kind = "Scout"
		bot.max_health = 80.0
		bot.attack_damage = 6.0
	elif index in [5, 8]:
		kind = "Heavy"
		bot.max_health = 230.0
		bot.attack_damage = 10.0
	bot.set_meta(&"awareness_squad",&"foundry")
	bot.foundry_impact_gate = _wake_foundry_impact_witnesses
	bot.name = "%s_%02d" % [kind, index + 1]
	bot.position = at
	bot.rotation.y = PI + (float(index%3)-1.0)*0.56
	# Stagger the attacks and limit simultaneous engagement to nearby bays.
	bot.spawn_delay = 0.85 + fmod(float(index) * 0.41, 1.89)
	bot.attack_repeat_delay = 2.36 + fmod(float(index) * 0.19, 0.76)
	bot.notice_radius = 20.5
	bot.arena_min_z = _deck_origin.z + PORT_TRAINING_DEPTH - 19.2
	bot.arena_max_z = _deck_origin.z + PORT_TRAINING_DEPTH + 19.2
	_room_parent.add_child(bot)
	bot.active = false
	bot.defeated.connect(func(): enemy_down.emit())
	enemies.append(bot)
	enemy_count = enemies.size()
	if not is_instance_valid(enemy):
		enemy = bot

func _plate(at: Vector3, color: Color, hp: float, support_y := -0.04, tutorial := false,
		traveling := false) -> StaticBody3D:
	var item: StaticBody3D
	if traveling:
		var carrier := AnimatableBody3D.new()
		carrier.sync_to_physics = false # Arena drives it once per active physics frame.
		carrier.set_script(Prop)
		item = carrier
	else:
		item = Prop.new()
	item.name = "Moving impact plate" if traveling else "Impact plate"
	item.position = at
	_room_parent.add_child(item)
	item.setup(Vector3(0.76, 0.80, 0.16), mats["dark"], color, false, hp, _room_parent.to_global(Vector3(0,support_y,0)).y)
	item.disabled.connect(func(): target_down.emit())
	if tutorial:
		tutorial_targets.append(item)
	else:
		targets.append(item)
		target_count += 1
	return item

func _breakaway(size: Vector3, at: Vector3) -> void:
	var panel = Prop.new()
	panel.name = "Breakaway panel"
	panel.position = at
	_room_parent.add_child(panel)
	panel.setup(size, mats["slate"], Color("#ffa24c"), true, 46.0)
	panel.breach_changed.connect(func(): wall_opened.emit())
	barriers.append(panel)

func _cover(size: Vector3, at: Vector3, accent: String, flush_drill_cover := false) -> void:
	_solid("Reinforced cargo cube", size, at, "foundation",Vector3.ZERO,true,.086)
	var front := at.z + size.z * 0.5
	if flush_drill_cover:
		# Let the continuous chamfered crate carry contact. At the outer
		# corner, separate protruding colliders could trap a standing
		# capsule against the level floor even with movement held.
		_trim(Vector3(size.x-.18,.025,size.z-.18),at+Vector3.UP*(size.y*.5-.006),"rail")
		_trim(Vector3(size.x*.75,size.y*.54,.032),Vector3(at.x,at.y,front-.009),"shell")
	else:
		_blocking_dressing("Cargo cube lid", Vector3(size.x + 0.035, 0.047, size.z + 0.033), at + Vector3.UP * (size.y / 2.0), "rail",.022)
		_blocking_dressing("Cargo console face", Vector3(size.x * 0.75, size.y * 0.54, 0.045), Vector3(at.x, at.y, front + 0.018), "shell")
	_trim(Vector3(size.x * 0.62, 0.075, 0.034), Vector3(at.x, at.y + size.y * 0.24, front + 0.052), accent)
	for x: float in [-0.37, 0.37]:
		_trim(Vector3(0.096, size.y * 0.81, size.z + 0.04), at + Vector3(size.x * x, 0, 0), "slate")
		_trim(Vector3(0.018, size.y * 0.69, size.z + 0.046), at + Vector3(size.x * x, 0, 0), accent)
	for i in 3:
		_trim(Vector3(size.x * 0.44, 0.026, 0.034), Vector3(at.x, at.y - 0.085 - 0.056 * i, front + 0.048), "dark")

func _hazard(at: Vector3, span: float, height: float) -> void:
	var stripes := maxi(1, int(span / 0.22))
	for i in stripes:
		var z_fixed := at + Vector3(-span * 0.5 + (float(i) + 0.5) * span / stripes, 0, 0)
		_trim(Vector3(0.092, height, 0.014), z_fixed, "slip", Vector3(0, 0, -0.43))

func _solid(label_text: String, size: Vector3, at: Vector3, material: String, angles := Vector3.ZERO,
		shadows := true, bevel := 0.0) -> StaticBody3D:
	var body := _collision_box(label_text, size, at, angles)
	var visual := MeshInstance3D.new()
	if bevel>0.0:
		# Real world-space edge width rather than scaling a unit bevel across
		# wide props. The reachable shape matches the silhouette at corners.
		var key := Vector4(size.x,size.y,size.z,bevel)
		if not _bevel_cache.has(key):
			var panel := Chamfer.make_sized(size,bevel)
			var fitted := panel.create_convex_shape(true,false)
			fitted.margin = 0.002
			_bevel_cache[key] = [panel,fitted]
		visual.mesh = _bevel_cache[key][0]
		(body.get_child(0) as CollisionShape3D).shape = _bevel_cache[key][1]
	else:
		var box := BoxMesh.new()
		box.size = size
		visual.mesh = box
	visual.material_override = mats[material]
	if not shadows:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(visual)
	return body

func _blocking_dressing(label_text: String, size: Vector3, at: Vector3, material: String, bevel := 0.0) -> void:
	if bevel>0.0:
		_solid(label_text,size,at,material,Vector3.ZERO,false,bevel)
		return
	# Keep web-friendly visual batching but make substantial, reachable volumes solid.
	_collision_box(label_text, size, at, Vector3.ZERO)
	_trim(size, at, material)

func _collision_box(label_text: String, size: Vector3, at: Vector3, angles: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label_text
	body.collision_layer = 1
	body.position = at
	body.rotation = angles
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	_room_parent.add_child(body, true)
	return body

func _beam(from: Vector3, to: Vector3, width: float, material: String) -> void:
	var direction := to - from
	var axis := Basis.looking_at(direction, Vector3.UP if absf(direction.normalized().y) < 0.999 else Vector3.FORWARD)
	var entry := Transform3D(axis.scaled_local(Vector3(width, width, direction.length())), (from + to) * 0.5)
	_store(_box_batches, material, entry)

func _trim(size: Vector3, at: Vector3, material: String, angles := Vector3.ZERO) -> void:
	_store(_box_batches, material, Transform3D(Basis.from_euler(angles).scaled_local(size), at))

func _pipe(radius: float, length: float, at: Vector3, angles: Vector3, material: String) -> void:
	_store(_pipe_batches, material, Transform3D(Basis.from_euler(angles).scaled_local(Vector3(radius, length, radius)), at))

func _store(batches: Dictionary, material: String, at: Transform3D) -> void:
	if not batches.has(material):
		batches[material] = []
	batches[material].append(_room_transform * at)

func _flush_batches() -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	_flush_one(_box_batches, cube, "Shell")
	var tube := CylinderMesh.new()
	tube.height = 1.0
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.radial_segments = 8
	tube.rings = 1
	_flush_one(_pipe_batches, tube, "Pipe")

func _flush_one(batches: Dictionary, mesh: Mesh, prefix: String) -> void:
	for key: String in batches:
		var transforms: Array = batches[key]
		var packed := MultiMesh.new()
		packed.transform_format = MultiMesh.TRANSFORM_3D
		packed.mesh = mesh
		packed.instance_count = transforms.size()
		for i in transforms.size():
			packed.set_instance_transform(i, transforms[i])
		var part := MultiMeshInstance3D.new()
		part.name = prefix + "_" + key
		part.multimesh = packed
		part.material_override = mats[key]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key.begins_with("floor_guide_"):
			# Headless renderers do not retain MultiMesh transforms. Preserve
			# these small authored batches for deterministic seam validation.
			part.set_meta(&"floor_guide_placements",transforms.duplicate())
		add_child(part)
	batches.clear()

func _label(value: String, at: Vector3, color: String, font: int, unit: float, safe_area := Vector2.ZERO) -> Label3D:
	var sign := Label3D.new()
	sign.text = value
	sign.position = at
	sign.font_size = font
	sign.pixel_size = unit
	sign.modulate = Color(color)
	sign.outline_modulate = Color("#13252f")
	sign.outline_size = 3
	sign.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	sign.double_sided = false
	_room_parent.add_child(sign)
	if safe_area.x>0.0 and safe_area.y>0.0:
		SignFit.fit(sign,safe_area)
	var entry := WorldSign.new()
	entry.label = sign
	entry.ink = sign.modulate
	entry.outline = sign.outline_modulate
	# Larger world signs take up more of the screen sooner, so start their fade farther out.
	var projected_width := SignFit.dimensions(sign).x
	entry.near_distance = clampf(projected_width * 0.36, 1.2, 3.4)
	entry.clear_distance = clampf(projected_width * 1.2, 4.4, 9.4)
	_signs.append(entry)
	return sign

func _tex(tint: String, surface: String, scale: Vector3, rough: float, metal: float, bump: float) -> ShaderMaterial:
	return ROOM_LOOK.finish(Color(tint),surface,scale.x,rough,metal,bump*.77)

func _mat(color: String, emission: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = 0.74
	mat.metallic = metal
	mat.emission_enabled = emission > 0.0
	mat.emission = Color(color)
	mat.emission_energy_multiplier = emission
	return mat
