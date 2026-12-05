extends Node3D
## Meridian's elevated driver training deck. The road/rails are continuous
## ribbons: the tire surface and its visible mesh share the exact triangles.
const Dummy := preload("res://scripts/enemy.gd")
const LOWER := Vector3(14.0,9.0,-12.0)
const UPPER := Vector3(14.0,37.0,-12.0)
const HALF_STRAIGHT := 44.0
const TURN := 60.0
const HALF_LANE := 15.0
const PRACTICE_DUMMY_COUNT := 8
const STRAIGHT_SAMPLES := 22
const TURN_SAMPLES := 42
const COUNT := 2 * (STRAIGHT_SAMPLES + TURN_SAMPLES)
const LIFT_SECONDS := 4.9
const PIT_INLET_FIRST := 11
const PIT_INLET_LAST := 20
const FLOOR_SLOP := 0.074
const LIFT_HALF_WIDTH := 2.18
const NOSE_CLEARANCE := 2.22
const LANDING_BODY_MARGIN := .44
const FLIGHT_DECK_CLEARANCE := 9.2
const FLIGHT_DECK_WALL_OFFSET := .55
const WINDOW_SILL := 1.76
const WINDOW_HEAD := 7.08

var dummies: Array[CharacterBody3D] = []
var can_reactivate: Callable
var _upper_gate: StaticBody3D
var _lift: AnimatableBody3D
var _cabin_doors: Array[MeshInstance3D] = []
var _rider: CharacterBody3D
var _lower_caller: CharacterBody3D
var _waiting_for_clearance := false
var _rider_offset: Vector3
var _lift_from := LOWER
var _lift_to := LOWER
var _lift_elapsed := 0.0
var _was_active := false
var _road := StandardMaterial3D.new()
var _hull := StandardMaterial3D.new()
var _signal := StandardMaterial3D.new()
var _amber := StandardMaterial3D.new()
var _light := StandardMaterial3D.new()
var _deck_panel := StandardMaterial3D.new()
var _deck_glass := StandardMaterial3D.new()
var _road_collision: StaticBody3D
var _built := false

func build() -> void:
	if _built:
		return
	_built = true
	_finish(_road, Color("#254752"), 0.88, 0.24)
	_finish(_hull, Color("#26303b"), 0.62, 0.67)
	_finish(_signal, Color("#3bbab3"), 0.55, 0.4, 0.45)
	_finish(_amber, Color("#ffaf4c"), 0.57, 0.22, 0.36)
	_finish(_light, Color("#d4f1ee"), 0.65, 0.24, 0.24)
	# Match the Atrium's cladding tint/roughness and its blue translucent
	# panes. The double-sided roof reads correctly from the lane and sky.
	_finish(_deck_panel, Color("#68747a"),.73,.15)
	_deck_panel.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish(_deck_glass, Color("#96dce732"),.13,.14)
	_deck_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_deck_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_road_collision = StaticBody3D.new()
	_road_collision.name = "SkywayCollision"
	_road_collision.collision_mask = 0
	add_child(_road_collision)
	_build_lane()
	_build_pit()
	_enclose_flight_deck()
	_build_lift()
	set_physics_process(false)

func _finish(material: StandardMaterial3D, tint: Color, rough: float, metal: float, glow: float = 0.0) -> void:
	material.albedo_color = tint
	material.roughness = rough
	material.metallic = metal
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = glow

# Stadium oval: each half joins a straight to a tangent 197-ft radius turn.
# Shape the grade using the same function across the oval; keep the entrance
# and staging straight level for docking and aligning with the first lane.
func _point(index: int, lateral: float = 0.0) -> Vector3:
	var i := posmod(index, COUNT)
	var half := STRAIGHT_SAMPLES + TURN_SAMPLES
	var direction := 1.0 if i < half else -1.0
	var offset := i % half
	var radial := TURN + lateral
	var y := UPPER.y
	if offset < STRAIGHT_SAMPLES:
		var t := float(offset) / STRAIGHT_SAMPLES
		var x := lerpf(-HALF_STRAIGHT, HALF_STRAIGHT, t)
		if direction < 0.0:
			# Rise, then dip, without suspension-breaking joints at either end.
			y += 7.0 * pow(sin(t * TAU), 3.0)
		return Vector3(x * direction, y, -radial * direction)
	var t := float(offset - STRAIGHT_SAMPLES) / TURN_SAMPLES
	var angle := PI * t
	# Keep the far turn climb, but take the edge off the marked low turn
	# and its uphill exit. The opposite straight still has its rise/dip.
	y += (6.8 if direction > 0.0 else -2.45) * pow(sin(angle), 2.0)
	return Vector3((HALF_STRAIGHT + radial * sin(angle)) * direction, y, -radial * cos(angle) * direction)

func _batch_surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point: Vector3 in [a,b,c,a,c,d]:
		surface.add_vertex(point)

func _ribbon(surface: SurfaceTool, i: int, left: float, right: float, raise: float) -> void:
	var h := Vector3.UP * raise
	_quad(surface, _point(i,right)+h, _point(i,left)+h, _point(i+1,left)+h, _point(i+1,right)+h)

func _mesh(surface: SurfaceTool, label: String, material: Material, solid: bool = false) -> void:
	surface.generate_normals()
	var mesh := surface.commit()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	if solid:
		var surface_shape := CollisionShape3D.new()
		var shape := mesh.create_trimesh_shape() as ConcavePolygonShape3D
		shape.backface_collision = true
		surface_shape.shape = shape
		_road_collision.add_child(surface_shape)

func _build_lane() -> void:
	var lane := _batch_surface()
	var armor := _batch_surface()
	var belly := _batch_surface()
	var rail := _batch_surface()
	var stripes := _batch_surface()
	var dashes := _batch_surface()
	var start_grid := _batch_surface()
	var edge_lights := _batch_surface()
	for i in COUNT:
		_ribbon(lane, i, HALF_LANE, -HALF_LANE, 0.0)
		_ribbon(belly, i, -HALF_LANE, HALF_LANE, -1.3)
		for sign: float in [-1.0,1.0]:
			var edge := HALF_LANE * sign
			var a := _point(i,edge)
			var b := _point(i+1,edge)
			_quad(armor, a-Vector3.UP*1.3, b-Vector3.UP*1.3, b, a)
			var pit_cut := sign < 0.0 and i >= PIT_INLET_FIRST and i < PIT_INLET_LAST
			if not pit_cut:
				# One double-sided barrier surface, joined at shared track samples.
				var outer := edge+sign*0.47
				var top := Vector3.UP*1.38
				_quad(rail, a, a+top, b+top, b)
				var outer_a := _point(i,outer)
				var outer_b := _point(i+1,outer)
				_quad(rail, outer_b, outer_b+top, outer_a+top, outer_a)
				_quad(rail, a+top, outer_a+top, outer_b+top, b+top)
				var inner_a := a.lerp(_point(i,0.0),0.003)
				var inner_b := b.lerp(_point(i+1,0.0),0.003)
				_quad(stripes, inner_a+Vector3.UP*1.19, inner_a+Vector3.UP*1.24, inner_b+Vector3.UP*1.24, inner_b+Vector3.UP*1.19)
				_quad(stripes, inner_b+Vector3.UP*1.19, inner_b+Vector3.UP*1.24, inner_a+Vector3.UP*1.24, inner_a+Vector3.UP*1.19)
			_ribbon(edge_lights,i,maxf(edge-sign*0.48,edge-sign*0.66),minf(edge-sign*0.48,edge-sign*0.66),0.021)
		if i%2 == 0:
			_ribbon(dashes,i,0.085,-0.085,0.023)
		if i == 2 or i == 3:
			for check in int(HALF_LANE):
				if (i+check)%2 == 0:
					_ribbon(start_grid,i,HALF_LANE-2.0*check,HALF_LANE-2.0*(check+1),0.025)
	_mesh(lane,"ElevatedTrackSurface",_road,true)
	_mesh(armor,"StructuralRoadEdge",_hull)
	_mesh(belly,"StructuralRoadUnderside",_hull)
	_mesh(rail,"ContinuousGuardRails",_hull,true)
	_mesh(stripes,"VisorRails",_amber)
	_mesh(edge_lights,"EdgeMarkers",_signal)
	_mesh(dashes,"CenterDashes",_light)
	_mesh(start_grid,"StartFinishGrid",_light)

func _wall_strip(surface: SurfaceTool, a: Vector3, b: Vector3, low: float, high: float) -> void:
	_quad(surface,a+Vector3.UP*low,b+Vector3.UP*low,b+Vector3.UP*high,a+Vector3.UP*high)

func _glazed_wall_span(panels: SurfaceTool, windows: SurfaceTool, a: Vector3, b: Vector3, post: bool) -> void:
	_wall_strip(panels,a,b,0.0,WINDOW_SILL)
	_wall_strip(panels,a,b,WINDOW_HEAD,FLIGHT_DECK_CLEARANCE)
	var pane_start := a
	if post:
		pane_start = a.lerp(b,minf(.46,.29/a.distance_to(b)))
		_wall_strip(panels,a,pane_start,WINDOW_SILL,WINDOW_HEAD)
	_wall_strip(windows,pane_start,b,WINDOW_SILL,WINDOW_HEAD)

func _straight_glazing(panels: SurfaceTool, windows: SurfaceTool, from: Vector3, to: Vector3) -> void:
	var bays := maxi(1,ceili(from.distance_to(to)/5.0))
	for i in bays:
		_glazed_wall_span(panels,windows,from.lerp(to,float(i)/bays),from.lerp(to,float(i+1)/bays),true)

func _enclose_flight_deck() -> void:
	# Only cap the track ribbon, not the entire oval: the large open center
	# still exposes the base beneath it, while racing is indoors all the way.
	var roof := _batch_surface()
	var panels := _batch_surface()
	var windows := _batch_surface()
	var lamps := _batch_surface()
	var wall := HALF_LANE+FLIGHT_DECK_WALL_OFFSET
	for i in COUNT:
		_ribbon(roof,i,-wall,wall,FLIGHT_DECK_CLEARANCE)
		for side: float in [-1.0,1.0]:
			var pit_opening := side<0.0 and i>=PIT_INLET_FIRST and i<PIT_INLET_LAST
			if not pit_opening:
				_glazed_wall_span(panels,windows,_point(i,wall*side),_point(i+1,wall*side),i%3==0 or i==PIT_INLET_LAST)
			if i%4!=3:
				var bar := side*HALF_LANE*.54
				_ribbon(lamps,i,bar-.11,bar+.11,FLIGHT_DECK_CLEARANCE-.028)
	# Seamless pit branch: join the ring's open inner wall directly to the
	# existing elevator apron, without adding any volume across the doorway.
	var west_road := _point(PIT_INLET_FIRST,-wall)
	var east_road := _point(PIT_INLET_LAST,-wall)
	var west_front := Vector3(west_road.x,UPPER.y,-4.25)
	var east_front := Vector3(east_road.x,UPPER.y,-4.25)
	var raised := Vector3.UP*FLIGHT_DECK_CLEARANCE
	_quad(roof,west_road+raised,west_front+raised,east_front+raised,east_road+raised)
	_straight_glazing(panels,windows,west_road,west_front)
	_straight_glazing(panels,windows,west_front,east_front)
	_straight_glazing(panels,windows,east_front,east_road)
	var lamp_y := UPPER.y+FLIGHT_DECK_CLEARANCE-.028
	for at: float in [west_road.x+4.5,east_road.x-4.5]:
		_quad(lamps,Vector3(at-.11,lamp_y,west_road.z),Vector3(at-.11,lamp_y,west_front.z),
			Vector3(at+.11,lamp_y,west_front.z),Vector3(at+.11,lamp_y,west_road.z))
	# Four shared draws, three fitted collision surfaces; no dynamic lamps,
	# no per-bay nodes, and the roof/window silhouettes match their colliders.
	_mesh(roof,"FlightDeckCanopy",_deck_panel,true)
	_mesh(panels,"FlightDeckWindowFrames",_deck_panel,true)
	_mesh(windows,"FlightDeckGlazing",_deck_glass,true)
	_mesh(lamps,"FlightDeckCeilingGuide",_signal)

func _box(parent: Node3D, title: String, at: Vector3, size: Vector3, material: Material, solid: bool = false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	if not solid:
		return
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	if parent is CollisionObject3D:
		hit.position = at
		parent.add_child(hit)
	else:
		hit.position = to_local(parent.to_global(at))
		_road_collision.add_child(hit)

func _label(parent: Node3D, title: String, at: Vector3, size_px: float, text_color: Color, yaw := 0.0) -> void:
	var sign := Label3D.new()
	sign.text = title
	sign.position = at
	sign.pixel_size = size_px
	sign.font_size = 58
	sign.modulate = text_color
	sign.outline_size = 9
	sign.no_depth_test = false
	sign.rotation.y = yaw
	parent.add_child(sign)

func _build_pit() -> void:
	# An open infield apron merges tangentially into the first straight.
	# Use edges from the same sampled ribbon to avoid tire-sized collision seams.
	var road_edge := -(TURN-HALF_LANE)
	var west := _point(PIT_INLET_FIRST,-HALF_LANE).x
	var east := _point(PIT_INLET_LAST,-HALF_LANE).x
	var front := -4.25
	var back := -19.25
	var y := UPPER.y
	var x := UPPER.x
	var z := UPPER.z
	var hole := 2.2
	var roof_sections := [
		Rect2(west,road_edge,east-west,back-road_edge),
		Rect2(west,back,x-hole-west,front-back),
		Rect2(x+hole,back,east-x-hole,front-back),
		Rect2(x-hole,back,2.0*hole,z-hole-back),
		Rect2(x-hole,z+hole,2.0*hole,front-z-hole),
	]
	for section: Rect2 in roof_sections:
		_box(self,"PitRoad",Vector3(section.get_center().x,y-0.49,section.get_center().y),
			Vector3(section.size.x,0.98,section.size.y),_road,true)
	for side: float in [west,east]:
		_box(self,"PitLaneRail",Vector3(side,y+0.53,(front+road_edge)*0.5),Vector3(.48,1.06,front-road_edge),_hull,true)
		_box(self,"PitLaneGuide",Vector3(side,y+1.08,(front+road_edge)*0.5),Vector3(.3,.052,front-road_edge),_signal)
	_box(self,"ApronGuard",Vector3((east+west)*0.5,y+0.55,front),Vector3(east-west,1.10,.46),_hull,true)
	_box(self,"FrontRailLight",Vector3((east+west)*0.5,y+1.11,front),Vector3(east-west,.04,.26),_signal)
	_build_support_pack()
	_label(self,"MERIDIAN SKYWAY   /   PIT LANE",Vector3((west+east)*0.5,y+2.62,road_edge-.40),.017,Color("#a8ede5"))

func _build_support_pack() -> void:
	# One instanced draw for each part across the entire circuit.
	var beams: Array[Transform3D] = []
	var pods: Array[Transform3D] = []
	var lights: Array[Transform3D] = []
	for i in [3, 10, 16, 26, 38, 54, 65, 78, 93, 107, 118]:
		var inner := _point(i, -HALF_LANE)
		var outer := _point(i, HALF_LANE)
		var axis := (outer - inner).normalized()
		var at := inner.lerp(outer, 0.5)-Vector3.UP*1.52
		var crossbeam := Transform3D(Basis(Vector3.UP,atan2(-axis.z,axis.x)),at)
		beams.append(crossbeam)
		for side: float in [-1.0,1.0]:
			pods.append(crossbeam.translated_local(Vector3(side*(HALF_LANE-1.56),-1.03,0)))
			lights.append(crossbeam.translated_local(Vector3(side*(HALF_LANE-1.56),-1.92,0)))
	_batch_boxes("LoadCrossbeams",Vector3(HALF_LANE*2.0+1.5,.92,.49),_hull,beams)
	_batch_boxes("SuspensionPods",Vector3(3.9,1.74,2.9),_hull,pods)
	_batch_boxes("SuspensionFields",Vector3(3.15,.16,2.24),_signal,lights)

func _batch_boxes(label: String, size: Vector3, material: Material, placements: Array[Transform3D]) -> void:
	var unit := BoxMesh.new()
	unit.size = size
	unit.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = unit
	batch.instance_count = placements.size()
	for i in placements.size():
		batch.set_instance_transform(i,placements[i])
	var instances := MultiMeshInstance3D.new()
	instances.name = label
	instances.multimesh = batch
	instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instances)

func _build_lift() -> void:
	# The shaft leaves the player inside a visible carriage, not a teleport.
	for side: float in [-1.0,1.0]:
		for offset_z: float in [-2.23,2.23]:
			var shaft := Vector3(side*2.28,(UPPER.y+LOWER.y)*0.5+0.92,offset_z)
			_box(self,"ElevatorGuideColumn",Vector3(LOWER.x,0,LOWER.z)+shaft,Vector3(.17,UPPER.y-LOWER.y+3.2,.17),_hull)
			_box(self,"ElevatorGuideLight",Vector3(LOWER.x,0,LOWER.z)+shaft+Vector3(.1,0,.1),Vector3(.045,UPPER.y-LOWER.y+3.1,.045),_signal)
	for at: Vector3 in [LOWER,UPPER]:
		var label := "↑   02  /  MERIDIAN SKYWAY" if at == LOWER else "↓   01  /  MERIDIAN ATRIUM"
		_label(self,label,at+Vector3(0,3.22,-2.23),.0145,Color("#acf9ee"))
		_label(self,"X   /   ELEVATOR",at+Vector3(0,2.69,-2.23),.010,Color("#ffd29b"))
		_box(self,"ElevatorHeader",at+Vector3(0,3.4,-2.34),Vector3(4.78,.73,.24),_hull)
		_box(self,"ElevatorThreshold",at+Vector3(0,.03,2.29),Vector3(4.25,.06,.16),_amber)
	# Gates at the upper entrance close when the elevator is below the floor.
	for side in [-1.0,1.0]:
		_box(self,"UpperLocalGuard",UPPER+Vector3(side*2.23,.64,0),Vector3(.11,1.28,4.4),_hull,true)
	_box(self,"UpperBackGuard",UPPER+Vector3(0,.64,-2.23),Vector3(4.4,1.28,.11),_hull,true)
	_upper_gate = StaticBody3D.new()
	_upper_gate.name = "SkywaySafetyGate"
	_upper_gate.collision_mask = 0
	_upper_gate.position = UPPER + Vector3(0,0.60,2.19)
	add_child(_upper_gate)
	_box(_upper_gate,"SafetyBarrier",Vector3.ZERO,Vector3(4.4,1.20,.11),_hull,true)
	_box(_upper_gate,"SafetyLight",Vector3(0,0.57,.067),Vector3(4.26,.085,.032),_amber)
	_lift = AnimatableBody3D.new()
	_lift.name = "SkywayElevator"
	_lift.sync_to_physics = false
	_lift.collision_mask = 0
	_lift.position = LOWER
	add_child(_lift)
	_box(_lift,"CarriageFloor",Vector3(0,-.12,0),Vector3(4.35,.24,4.35),_hull,true)
	_box(_lift,"CarriageMat",Vector3(0,.01,0),Vector3(3.8,.025,3.7),_road)
	_box(_lift,"CarriageBackrail",Vector3(0,.57,-2.13),Vector3(4.27,1.14,.13),_hull,true)
	for sign: float in [-1.0,1.0]:
		_box(_lift,"CarriageSideRail",Vector3(sign*2.11,.54,0),Vector3(.12,1.07,4.27),_hull,true)
		_box(_lift,"SideSleeveLight",Vector3(sign*2.10,1.10,0),Vector3(.075,.045,4.21),_signal)
	_box(_lift,"CarriageRearLight",Vector3(0,1.16,-2.13),Vector3(4.16,.05,.075),_signal)

	# The carriage remains within the existing 2.57 m half-clearance shaft.
	# These upper panels are cladding, not additional blocking geometry:
	# guards, carriage contact and landing safety retain their original shapes.
	_box(_lift,"CabinCeiling",Vector3(0,3.02,0),Vector3(4.37,.16,4.37),_deck_panel)
	_box(_lift,"CabinRearCladding",Vector3(0,1.73,-2.13),Vector3(4.35,2.52,.15),_deck_panel)
	for side: float in [-1.0,1.0]:
		var name_suffix := "Left" if side<0.0 else "Right"
		_box(_lift,"CabinSideCladding"+name_suffix,Vector3(side*2.12,1.73,0),Vector3(.15,2.52,4.28),_deck_panel)
		_box(_lift,"CabinLightRecess"+name_suffix,Vector3(side*1.36,2.92,0),Vector3(.20,.08,3.80),_hull)
		_box(_lift,"CabinCeilingLight"+name_suffix,Vector3(side*1.36,2.87,0),Vector3(.10,.03,3.64),_light)
		_box(_lift,"CabinDoor"+name_suffix,Vector3(side*1.067,1.47,2.10),Vector3(2.134,2.94,.10),_hull)
		_cabin_doors.append(_lift.get_node("CabinDoor"+name_suffix) as MeshInstance3D)
	_box(_lift,"CabinRearSignBed",Vector3(0,2.25,-2.043),Vector3(2.10,.56,.055),_hull)
	_label(_lift,"MERIDIAN  /  SKYWAY",Vector3(0,2.25,-2.008),.0038,Color("#c8e7eb"))
	_lift.get_child(-1).name = "CabinIdentification"
	_set_cabin_closed(0.0)

func _set_cabin_closed(closure: float) -> void:
	for i in _cabin_doors.size():
		var panel := _cabin_doors[i]
		panel.visible = closure > .001
		panel.scale.x = maxf(.001,closure)
		# Retract into the jamb without exceeding the original car footprint.
		var side := -1.0 if i==0 else 1.0
		panel.position.x = side*(2.134-1.067*closure)

func contains_world(world_position: Vector3) -> bool:
	var at := to_local(world_position)
	return at.y > UPPER.y - 7.0 and at.y < UPPER.y+20.0 and absf(at.x)<HALF_STRAIGHT+TURN+HALF_LANE+3 and absf(at.z)<TURN+HALF_LANE+3

func _station(at: Vector3) -> Vector3:
	return LOWER if absf(at.y - LOWER.y) < absf(at.y - UPPER.y) else UPPER

func _near_station(at: Vector3, station: Vector3) -> bool:
	var offset := at - station
	return absf(offset.x)<2.25 and offset.z> -2.13 and offset.z<4.8 and absf(offset.y)<0.9

func _on_carriage(at: Vector3, station: Vector3) -> bool:
	var offset := at - station
	return absf(offset.x)<1.88 and absf(offset.z)<1.86

func prompt(world_position: Vector3) -> String:
	if not _built:
		return ""
	var at := to_local(world_position)
	var station := _station(at)
	if not _near_station(at, station):
		return ""
	if in_transit():
		return "Step clear of the lower lift bay" if _waiting_for_clearance else "Skyway elevator moving"
	if not _lift.position.is_equal_approx(station):
		return "Step outside the marked lift bay" if _on_carriage(at,station) else "Call the Skyway elevator"
	if not _on_carriage(at, station):
		return "Step onto the Skyway elevator"
	return "Ride to the Skyway" if station == LOWER else "Ride down to the atrium"

func call_lift(actor: CharacterBody3D) -> bool:
	if not _built or not is_instance_valid(actor):
		return false
	var actor_at := to_local(actor.global_position)
	var station := _station(actor_at)
	if not _near_station(actor_at, station):
		return false
	if in_transit():
		return true
	if not _lift.position.is_equal_approx(station):
		if not _on_carriage(actor_at,station):
			_lower_caller = actor if station==LOWER else null
			_move_to(station)
		return true
	if not _on_carriage(actor_at, station):
		return true
	_lower_caller = null
	_rider = actor
	_rider_offset = actor_at - station
	_rider_offset.y = maxf(FLOOR_SLOP, _rider_offset.y)
	_was_active = bool(actor.get(&"active"))
	if actor.get(&"active") != null:
		actor.set(&"active",false)
	actor.velocity = Vector3.ZERO
	_move_to(UPPER if station == LOWER else LOWER)
	return true

func in_transit() -> bool:
	return _lift_elapsed < LIFT_SECONDS and _lift_from != _lift_to

func _move_to(to: Vector3) -> void:
	_lift_from = _lift.position
	_lift_to = to
	_lift_elapsed = 0.0
	_waiting_for_clearance = false
	_set_upper_gate(true)
	set_physics_process(true)
	if to == UPPER:
		reset_targets()

func _set_upper_gate(closed: bool) -> void:
	if not is_instance_valid(_upper_gate):
		return
	_upper_gate.visible = closed
	_upper_gate.set_deferred(&"collision_layer",1 if closed else 0)

func _lower_landing_occupied(next_y: float) -> bool:
	if _lift_to!=LOWER or is_instance_valid(_rider) or not is_instance_valid(_lower_caller):
		return false
	var feet := to_local(_lower_caller.global_position)
	var offset := feet-LOWER
	var half_width := LIFT_HALF_WIDTH+LANDING_BODY_MARGIN
	# Never drive the underside of the empty car through a player already
	# standing on the solid Atrium deck. The extra height covers the car
	# floor thickness and a standing capsule, even if the caller crouches.
	return absf(offset.x)<half_width and absf(offset.z)<half_width and offset.y>=-.35 \
		and offset.y<4.2 and next_y<feet.y+NOSE_CLEARANCE

func _physics_process(delta: float) -> void:
	var next_elapsed := minf(LIFT_SECONDS, _lift_elapsed + delta)
	var t := smoothstep(0.0, 1.0, next_elapsed/LIFT_SECONDS)
	var next := _lift_from.lerp(_lift_to,t)
	_waiting_for_clearance = _lower_landing_occupied(next.y)
	if _waiting_for_clearance:
		return
	_lift_elapsed = next_elapsed
	_lift.position = next
	_set_cabin_closed(smoothstep(0.0,.33,minf(next_elapsed,LIFT_SECONDS-next_elapsed)))
	if is_instance_valid(_rider):
		_rider.global_position = to_global(_lift.position + _rider_offset)
		_rider.velocity = Vector3.ZERO
		if _rider.has_method(&"_reset_view_samples"):
			_rider.call(&"_reset_view_samples")
	if _lift_elapsed >= LIFT_SECONDS:
		_set_upper_gate(_lift_to != UPPER)
		if is_instance_valid(_rider) and _was_active and (not can_reactivate.is_valid() or can_reactivate.call()):
			_rider.set(&"active",true)
		_rider = null
		_lower_caller = null
		set_physics_process(false)

func ensure_targets() -> void:
	if not dummies.is_empty():
		return
	# Sparse solo stations alternate sides. Wide outside paths remain free
	# for timed laps even with every breakable dummy enabled.
	var places := [[5,0.0],[24,5.5],[40,-6.2],[55,5.5],[70,-6.5],
		[86,6.0],[102,-5.8],[117,6.25]]
	for index in PRACTICE_DUMMY_COUNT:
		var entry: Array = places[index]
		var step: int = entry[0]
		var dummy := Dummy.new()
		dummy.name = "SkywayDummy%02d" % (index+1)
		dummy.position = _point(step, float(entry[1]))+Vector3.UP*FLOOR_SLOP
		var toward := _point(step-1)-_point(step)
		dummy.rotation.y = atan2(toward.x,toward.z)
		dummy.max_health = 120.0
		dummy.set_meta(&"awareness_squad",&"skyway_training")
		add_child(dummy)
		dummy.active = false
		dummies.append(dummy)

func reset_targets() -> void:
	ensure_targets()
	for dummy in dummies:
		if is_instance_valid(dummy) and not dummy.enabled:
			dummy.reset_enemy()
