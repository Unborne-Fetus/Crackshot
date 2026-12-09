extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
## Meridian's elevated driver training deck. The road/rails are continuous
## ribbons: the tire surface and its visible mesh share the exact triangles.
const CabinShader := preload("res://shaders/skyway_cabin.gdshader")
const Dummy := preload("res://scripts/enemy.gd")
# The lower threshold sits in the back Atrium facade rather than in the
# walking lane. Both landings use the same straight vertical shaft.
const ATRIUM_PORTAL_Z := -19.66
const LOWER := Vector3(-13.0,9.0,ATRIUM_PORTAL_Z-2.29)
const UPPER := Vector3(LOWER.x,37.0,LOWER.z)
const SHAFT_CLEARANCE := 2.53
const PORTAL_WIDTH := 4.42
const PORTAL_HEIGHT := 3.16
const LIFT_VIEW_LIGHT_CEILING := .9994
# Low-mounted guidance is deliberately softer than the handrail lights.
const FLOOR_STRIP_DAY_GAIN := .40
const FLOOR_STRIP_NIGHT_GAIN := .30
const LEGACY_HALF_STRAIGHT := 44.0 # Preserve the station/reporting envelope.
const TURN := 60.0
const HALF_LANE := 15.0
const PRACTICE_DUMMY_COUNT := 8
const COUNT := 128
const NORTH_SAMPLE := 26
const LIFT_SECONDS := 4.9
const CABIN_DOOR_SECONDS := .24
const PIT_INLET_FIRST := 11
const PIT_INLET_LAST := 29
const PIT_FRONT_Z := -4.25
const FLOOR_SLOP := 0.074
const LIFT_HALF_WIDTH := 2.18
const NOSE_CLEARANCE := 2.22
const LANDING_BODY_MARGIN := .44
const FLIGHT_DECK_CLEARANCE := 15.2
const FLIGHT_DECK_WALL_OFFSET := .55
const WINDOW_SILL := 1.76
const WINDOW_HEAD := 11.92
const HANGAR_HALF := Vector2(88.0,84.0)
# Twelve flat bays follow the race bowl, not the retired stadium footprint.
const HANGAR_PLAN := [
	Vector2(88,0),Vector2(76,42),Vector2(44,73),Vector2(0,84),
	Vector2(-44,73),Vector2(-76,42),Vector2(-88,0),Vector2(-76,-42),
	Vector2(-44,-73),Vector2(0,-84),Vector2(44,-73),Vector2(76,-42),
]
const HANGAR_BASE := 29.0
const HANGAR_CROWN := 54.6
const HANGAR_RIDGE := 57.25

var dummies: Array[CharacterBody3D] = []
var _lower_gate: StaticBody3D
var _upper_gate: StaticBody3D
var _lift: AnimatableBody3D
var _cabin_door_shape: CollisionShape3D
var _cabin_doors: Array[MeshInstance3D] = []
var _cabin_floor_finish: ShaderMaterial
var _cabin_floor_strip: ShaderMaterial
var _cabin_side_finish: ShaderMaterial
var _rider: CharacterBody3D
var _lower_caller: CharacterBody3D
var _waiting_for_clearance := false
var _lift_from := LOWER
var _lift_to := LOWER
var _lift_elapsed := 0.0
var _road := StandardMaterial3D.new()
var _hull := StandardMaterial3D.new()
var _signal := StandardMaterial3D.new()
var _amber := StandardMaterial3D.new()
var _light := StandardMaterial3D.new()
var _deck_panel := StandardMaterial3D.new()
var _deck_glass := StandardMaterial3D.new()
var _hangar_glass := StandardMaterial3D.new()
var _hangar_outline := PackedVector2Array(HANGAR_PLAN)
var _hangar_roof_faces := PackedVector3Array()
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
	# Outer glazing has an independent visibility mode; the inner track
	# glazing always stays transparent from inside the ship.
	_hangar_glass = _deck_glass.duplicate() as StandardMaterial3D
	_road_collision = StaticBody3D.new()
	_road_collision.name = "SkywayCollision"
	_road_collision.collision_mask = 0
	add_child(_road_collision)
	_build_lane()
	_build_pit()
	_enclose_flight_deck()
	_build_hangar_surround()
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

# Twin Keels race bowl: one closed, level ring with an off-line pit.
func _point(index: int, lateral: float = 0.0) -> Vector3:
	var angle := TAU * float(posmod(index - NORTH_SAMPLE, COUNT)) / COUNT
	var radial := TURN + lateral
	return Vector3(radial * sin(angle), UPPER.y, -radial * cos(angle))

# Each pit strip borrows its first edge from the ring. Batching the join as
# quads follows the curved opening exactly without chord gaps or overlapping
# collision faces. Every point past the join remains on the same floor level.
func _pit_join(surface: SurfaceTool, lateral: float, end_z: float, rise: float = 0.0) -> void:
	for i in range(PIT_INLET_FIRST, PIT_INLET_LAST):
		var a := _point(i,lateral) + Vector3.UP * rise
		var b := _point(i + 1,lateral) + Vector3.UP * rise
		_quad(surface,a,Vector3(a.x,a.y,end_z),Vector3(b.x,b.y,end_z),b)

func _batch_surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point: Vector3 in [a,b,c,a,c,d]:
		surface.add_vertex(point)

func _rail_quad(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,side: float) -> void:
	# The inner edge reverses the radial cross-section; preserve outward
	# clockwise winding on both sides instead of culling its visible faces.
	if side<0.0:
		_quad(surface,a,d,c,b)
	else:
		_quad(surface,a,b,c,d)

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
				# Separate the four cross-section faces at their hard edges while
				# retaining smooth normals along each curved side of the track.
				rail.set_smooth_group(0)
				_rail_quad(rail, a, a+top, b+top, b,sign)
				var outer_a := _point(i,outer)
				var outer_b := _point(i+1,outer)
				rail.set_smooth_group(1)
				_rail_quad(rail, outer_b, outer_b+top, outer_a+top, outer_a,sign)
				rail.set_smooth_group(2)
				_rail_quad(rail, a+top, outer_a+top, outer_b+top, b+top,sign)
				# Close the underside and the two exposed pit-inlet ends.
				# All use the exact existing endpoints, never span the opening.
				rail.set_smooth_group(3)
				_rail_quad(rail,a,b,outer_b,outer_a,sign)
				rail.set_smooth_group(4)
				if sign<0.0 and i==PIT_INLET_FIRST-1:
					_rail_quad(rail,b,b+top,outer_b+top,outer_b,sign)
				if sign<0.0 and i==PIT_INLET_LAST:
					_rail_quad(rail,a,outer_a,outer_a+top,a+top,sign)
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
	# Only cap the track ribbon, not the whole bowl: the large open center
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
	var west_front := Vector3(west_road.x,UPPER.y,PIT_FRONT_Z)
	var east_front := Vector3(east_road.x,UPPER.y,PIT_FRONT_Z)
	_pit_join(roof,-wall,PIT_FRONT_Z,FLIGHT_DECK_CLEARANCE)
	_straight_glazing(panels,windows,west_road,west_front)
	_straight_glazing(panels,windows,west_front,east_front)
	_straight_glazing(panels,windows,east_front,east_road)
	var lamp_y := UPPER.y+FLIGHT_DECK_CLEARANCE-.028
	for at: float in [west_road.x+4.5,east_road.x-4.5]:
		var lamp_start := -sqrt(pow(TURN-wall,2)-at*at)+.42
		_quad(lamps,Vector3(at-.11,lamp_y,lamp_start),Vector3(at-.11,lamp_y,west_front.z),
			Vector3(at+.11,lamp_y,west_front.z),Vector3(at+.11,lamp_y,lamp_start))
	# Four shared draws, three fitted collision surfaces; no dynamic lamps,
	# no per-bay nodes, and the roof/window silhouettes match their colliders.
	_mesh(roof,"FlightDeckCanopy",_deck_panel,true)
	_mesh(panels,"FlightDeckWindowFrames",_deck_panel,true)
	_mesh(windows,"FlightDeckGlazing",_deck_glass,true)
	_mesh(lamps,"FlightDeckCeilingGuide",_signal)

func _build_hangar_surround() -> void:
	# The ring's original glazed run stays unchanged inside a sealed
	# outer hull. Its only bottom opening is occupied by the service shaft.
	# Façade and roof use single shared batches, not per-bay lights or bodies.
	var perimeter := HANGAR_PLAN
	var structure: Array[Transform3D] = []
	var fascia: Array[Transform3D] = []
	var glazing := _batch_surface()
	var skin := _batch_surface()
	for i in perimeter.size():
		var a: Vector2 = perimeter[i]
		var b: Vector2 = perimeter[(i+1)%perimeter.size()]
		var from := Vector3(a.x,0,a.y)
		var to := Vector3(b.x,0,b.y)
		var arc := (to-from).normalized()
		var panels := ceili(from.distance_to(to)/16.0)
		for height: float in [HANGAR_BASE,HANGAR_CROWN]:
			_strut(structure,from+Vector3.UP*height,to+Vector3.UP*height,1.12,1.05)
		_strut(fascia,from+Vector3.UP*33.65,to+Vector3.UP*33.65,4.1,.92)
		_strut(fascia,from+Vector3.UP*50.9,to+Vector3.UP*50.9,1.95,.74)
		# Spandrels overlap the glazing continuously behind the standing
		# mullions; keep the same tinted glass without open perimeter slots.
		_wall_strip(skin,from,to,HANGAR_BASE,36.28)
		_wall_strip(skin,from,to,49.86,HANGAR_CROWN)
		_wall_strip(glazing,from,to,36.16,49.94)
		_strut(fascia,from+Vector3.UP*39.14,to+Vector3.UP*39.14,.22,.92)
		for j in panels:
			var left := from.lerp(to,float(j)/panels)
			_strut(structure,left+Vector3.UP*HANGAR_BASE,left+Vector3.UP*HANGAR_CROWN,
				1.32 if j==0 else .65,1.32 if j==0 else .74)
			if j%2==0:
				var accent := left+arc*.64-Vector3.UP.cross(arc)*.19
				_strut(fascia,accent+Vector3.UP*29.83,accent+Vector3.UP*32.68,.26,1.02)
		# Mid-span outrigger finishes tie the shape into real path beneath
		# the four cardinal track edges. These never cross the race surface.
		if i%3==0:
			var middle := from.lerp(to,.5)
			var inward := -middle.normalized()
			var road := -inward*(TURN+HALF_LANE)+Vector3.UP*(UPPER.y-1.32)
			_strut(structure,middle+Vector3.UP*HANGAR_BASE,road,1.4,1.7)
			for side: float in [-1.0,1.0]:
				_strut(structure,middle+arc*side*5.5+Vector3.UP*32.0,
					road+arc*side*3.0+inward*.55,.89,1.08)
	_batch_boxes("SkywayHangarSteel",Vector3.ONE,_hull,structure)
	_batch_boxes("SkywayHangarFascia",Vector3.ONE,_deck_panel,fascia)
	_mesh(glazing,"SkywayHangarGlazing",_hangar_glass,true)
	_mesh(skin,"SkywayHangarSpandrels",_deck_panel,true)
	_build_hangar_caps()

func _hangar_roof_point(x: float,z: float) -> Vector3:
	return Vector3(x,lerpf(HANGAR_RIDGE,HANGAR_CROWN,absf(z)/HANGAR_HALF.y),z)

func _build_hangar_caps() -> void:
	var roof := _batch_surface()
	var floor_skin := _batch_surface()
	var floor_spines: Array[Transform3D] = []
	var armor_cassettes: Array[Transform3D] = []
	var maintenance_marks: Array[Transform3D] = []
	var hx := HANGAR_HALF.x
	var hz := HANGAR_HALF.y
	var outline := _hangar_outline
	var crown := Vector3(0,HANGAR_RIDGE,0)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		var edge_a := Vector3(a.x,HANGAR_CROWN,a.y)
		var edge_b := Vector3(b.x,HANGAR_CROWN,b.y)
		# The inset lip is part of the closed roof rather than a floating slab.
		var bevel_a := Vector3(a.x*.94,_hangar_roof_point(0,a.y*.94).y,a.y*.94)
		var bevel_b := Vector3(b.x*.94,_hangar_roof_point(0,b.y*.94).y,b.y*.94)
		_quad(roof,edge_b,edge_a,bevel_a,bevel_b)
		for point: Vector3 in [bevel_b,bevel_a,crown]:
			roof.add_vertex(point)
	# A fitted service opening follows the actual elevator XY across the
	# shell. No collision face may be added across the moving car's sweep.
	var x0 := LOWER.x-SHAFT_CLEARANCE
	var x1 := LOWER.x+SHAFT_CLEARANCE
	var z0 := LOWER.z-SHAFT_CLEARANCE
	var z1 := ATRIUM_PORTAL_Z+.10
	var patches := [
		Rect2(-hx,-hz,hx+x0,hz*2.0),Rect2(x1,-hz,hx-x1,hz*2.0),
		Rect2(x0,-hz,x1-x0,hz+z0),Rect2(x0,z1,x1-x0,hz-z1),
	]
	for patch: Rect2 in patches:
		var a := patch.position
		var b := patch.end
		var region := PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)])
		for clipped: PackedVector2Array in Geometry2D.intersect_polygons(outline,region):
			var triangles := Geometry2D.triangulate_polygon(clipped)
			for index in triangles:
				var point := clipped[index]
				floor_skin.add_vertex(Vector3(point.x,HANGAR_BASE,point.y))
	for x: float in [-68.0,-51.0,-34.0,-17.0,0.0,17.0,34.0,51.0,68.0]:
		# Conservative inscribed circle keeps all ribs clear of the hull rim.
		var rim := sqrt(80.0*80.0-x*x)
		_strut(floor_spines,Vector3(x,HANGAR_BASE-.23,-rim),Vector3(x,HANGAR_BASE-.23,rim),.68,.67)
	# Join the window posts to the underside on the same twelve-sided plan.
	for i in outline.size():
		var a := outline[i]*.98
		var b := outline[(i+1)%outline.size()]*.98
		_strut(floor_spines,Vector3(a.x,HANGAR_BASE-.14,a.y),Vector3(b.x,HANGAR_BASE-.14,b.y),1.2,1.24)
	# Recessed belly cassettes and sightline markers articulate the broad
	# overhead surface, without scattering separate props or light nodes.
	for x: float in [-67.5,-40.5,-13.5,13.5,40.5,67.5]:
		for z: float in [-57.0,-19.0,19.0,57.0]:
			if absf(x-LOWER.x)<17.0 and z==-19.0:
				continue # Remain clear of the existing service-core hatch.
			if Vector2(absf(x)+11.6,absf(z)+17.25).length()>80.0:
				continue
			var cassette := Vector3(x,HANGAR_BASE-.095,z)
			armor_cassettes.append(Transform3D(Basis.IDENTITY,cassette))
			for end: float in [-1.0,1.0]:
				var seam := cassette+Vector3(end*10.36,-.095,0)
				_strut(floor_spines,seam+Vector3.FORWARD*15.6,seam+Vector3.BACK*15.6,.29,.18)
			if z>0 and absf(x)<60.0:
				for end: float in [-1.0,1.0]:
					maintenance_marks.append(Transform3D(Basis.IDENTITY,cassette+Vector3(end*8.30,-.10,-14.60)))
	_mesh(roof,"SkywayHangarRoof",_deck_panel,true)
	_hangar_roof_faces = (get_node("SkywayHangarRoof") as MeshInstance3D).mesh.get_faces()
	_mesh(floor_skin,"SkywayHangarUnderdeck",_deck_panel,true)
	_batch_boxes("SkywayHangarFloorStringers",Vector3.ONE,_hull,floor_spines)
	var armor := StandardMaterial3D.new()
	_finish(armor,Color("#53687a"),.57,.43)
	_batch_boxes("SkywayHangarBellyCassettes",Vector3(23.1,.17,34.4),armor,armor_cassettes)
	_batch_boxes("SkywayHangarInspectionMarks",Vector3(1.93,.05,.18),_signal,maintenance_marks)

func anchor_hangar_to_atrium(roof_deck_y: float, visible_ceiling_y: float) -> void:
	# Real load paths, from recessed steel roots on the existing airframe
	# into the floor stringers along the front and rear of the hangar.
	var chords: Array[Transform3D] = []
	var brackets: Array[Transform3D] = []
	var bearings := PackedVector3Array()
	for fore: float in [-1.0,1.0]:
		for side: float in [-1.0,1.0]:
			var foot := Vector3(side*20.0,roof_deck_y-.25,fore*16.6)
			bearings.append(foot)
			var elbow := Vector3(side*25.4,24.0,fore*31.4)
			var tip := Vector3(side*27.0,HANGAR_BASE+.15,fore*67.8)
			var inside := Vector3(side*27.0,HANGAR_BASE+.17,fore*42.0)
			_strut(chords,foot,elbow,2.42,2.02)
			_strut(chords,elbow,tip,2.04,1.68)
			_strut(chords,foot,inside,1.57,1.32)
			_strut(brackets,foot+Vector3.DOWN*.19,foot+Vector3.UP*.66,4.22,4.54)
			_strut(brackets,tip+Vector3.DOWN*.52,tip+Vector3.UP*.16,3.88,5.38)
			_strut(brackets,inside+Vector3.DOWN*.54,inside+Vector3.UP*.12,2.86,4.37)
			for f: float in [.24,.50,.76]:
				var along := elbow.lerp(tip,f)
				_strut(brackets,along+Vector3.DOWN*.27,along+Vector3.UP*.27,2.23,1.19)
	var roots := _trim_roof_chord_roots(chords,visible_ceiling_y+.025)
	roots.set_meta(&"roof_bearings",bearings)
	roots.set_meta(&"chord_count",chords.size())
	_batch_boxes("SkywayAtriumRootShoes",Vector3.ONE,_deck_panel,brackets)


func _trim_roof_chord_roots(chords: Array[Transform3D],cut_y: float) -> MeshInstance3D:
	# Rotating a wide diagonal strut can put its lower corner behind the
	# ceiling even though the authored endpoint seats in the roof slab.
	# Clip only that buried end. Leave the exterior chords and their fixed
	# roof bearings exactly where they were, in one noncolliding batch.
	var unit := BoxMesh.new()
	var faces := unit.get_faces()
	var skin := _batch_surface()
	for placement in chords:
		for i in range(0,faces.size(),3):
			var tri := PackedVector3Array([placement*faces[i],placement*faces[i+1],placement*faces[i+2]])
			var clipped := PackedVector3Array()
			for edge: int in 3:
				var a := tri[edge]
				var b := tri[(edge+1)%3]
				if a.y>=cut_y:
					clipped.append(a)
				if (a.y<cut_y)!=(b.y<cut_y):
					clipped.append(a.lerp(b,(cut_y-a.y)/(b.y-a.y)))
			for j in range(1,clipped.size()-1):
				for point: Vector3 in [clipped[0],clipped[j],clipped[j+1]]:
					skin.add_vertex(point)
	_mesh(skin,"SkywayAtriumLoadChords",_hull)
	return get_node("SkywayAtriumLoadChords") as MeshInstance3D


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
	# Preserve the elevator aperture; only the road-facing connector bends.
	var west_edge := _point(PIT_INLET_FIRST,-HALF_LANE)
	var east_edge := _point(PIT_INLET_LAST,-HALF_LANE)
	var west := west_edge.x
	var east := east_edge.x
	var front := PIT_FRONT_Z
	var back := UPPER.z-3.2
	var apron := _batch_surface()
	_pit_join(apron,-HALF_LANE,back)
	_mesh(apron,"CurvedPitApron",_road,true)
	var y := UPPER.y
	var x := UPPER.x
	var z := UPPER.z
	var hole := 2.2
	var roof_sections := [
		Rect2(west,back,x-hole-west,front-back),
		Rect2(x+hole,back,east-x-hole,front-back),
		Rect2(x-hole,back,2.0*hole,z-hole-back),
		Rect2(x-hole,z+hole,2.0*hole,front-z-hole),
	]
	for section: Rect2 in roof_sections:
		_box(self,"PitRoad",Vector3(section.get_center().x,y-0.49,section.get_center().y),
			Vector3(section.size.x,0.98,section.size.y),_road,true)
	for edge: Vector3 in [west_edge,east_edge]:
		var rail_mid := (front + edge.z) * .5
		var rail_length := front - edge.z
		_box(self,"PitLaneRail",Vector3(edge.x,y+.53,rail_mid),Vector3(.48,1.06,rail_length),_hull,true)
		_box(self,"PitLaneGuide",Vector3(edge.x,y+1.08,rail_mid),Vector3(.3,.052,rail_length),_signal)
		# Weld the rail ends without closing the new arc's pit entrance.
		_box(self,"PitRailCornerSleeve",edge+Vector3(0,.693,.17),Vector3(.60,1.386,.60),_hull,true)
		_box(self,"PitRailCornerCap",edge+Vector3(0,1.402,.17),Vector3(.49,.038,.49),_deck_panel)
		_box(self,"PitRailCornerGuide",edge+Vector3(0,1.098,.474),Vector3(.32,.053,.024),_signal)
	_box(self,"ApronGuard",Vector3((east+west)*0.5,y+0.55,front),Vector3(east-west,1.10,.46),_hull,true)
	_box(self,"FrontRailLight",Vector3((east+west)*0.5,y+1.11,front),Vector3(east-west,.04,.26),_signal)
	_build_support_pack()
	_label(self,ShipIdentity.CAPS + " SKYWAY   /   PIT LANE",_point((PIT_INLET_FIRST+PIT_INLET_LAST)/2,-HALF_LANE+.4)+Vector3.UP*2.62,.017,Color("#a8ede5"))

func _strut(list: Array[Transform3D], a: Vector3, b: Vector3, width: float, depth: float) -> void:
	var up := (b-a).normalized()
	var side := (Vector3.RIGHT if absf(up.dot(Vector3.FORWARD))>.96 else Vector3.FORWARD).cross(up).normalized()
	var front := side.cross(up).normalized()
	list.append(Transform3D(Basis(side*width,up*a.distance_to(b),front*depth),(a+b)*.5))

func _build_support_pack() -> void:
	# Build repeatable load paths from the deck to its suspension pods and
	# the pit apron to the station roof. All reinforcements are batched and
	# outside the racing, pit approach and elevator collision envelopes.
	var beams: Array[Transform3D] = []
	var pods: Array[Transform3D] = []
	var lights: Array[Transform3D] = []
	var frame: Array[Transform3D] = []
	var gussets: Array[Transform3D] = []
	for i in [3, 10, 16, 26, 38, 54, 65, 78, 93, 107, 118]:
		var inner := _point(i, -HALF_LANE)
		var outer := _point(i, HALF_LANE)
		var axis := (outer - inner).normalized()
		var at := inner.lerp(outer, 0.5)-Vector3.UP*1.52
		var crossbeam := Transform3D(Basis(Vector3.UP,atan2(-axis.z,axis.x)),at)
		beams.append(crossbeam)
		for side: float in [-1.0,1.0]:
			var pod := crossbeam.translated_local(Vector3(side*(HALF_LANE-1.56),-1.03,0))
			pods.append(pod)
			lights.append(crossbeam.translated_local(Vector3(side*(HALF_LANE-1.56),-1.92,0)))
			var post := at+axis*side*(HALF_LANE+FLIGHT_DECK_WALL_OFFSET+.48)
			var cap := post+Vector3.UP*(FLIGHT_DECK_CLEARANCE+1.52)
			_strut(frame,post,cap,.74,1.14)
			_strut(gussets,cap+Vector3.UP*.16,cap+Vector3.UP*.16-axis*side*1.48,.9,.35)
			_strut(gussets,pod.origin+Vector3.UP*.36,post+Vector3.UP*.8,.47,.64)
			_strut(gussets,at+axis*side*4.4-Vector3.UP*.32,pod.origin+Vector3.UP*.31,.55,.72)
	# The two Pit roots visibly seat in the thick Atrium roof, well to either
	# side of the lift shaft and well below the raised training slab.
	for side: float in [-1.0,1.0]:
		var seat := Vector3(12.0+side*10.3,19.6,-16.4)
		var crown := Vector3(LOWER.x+side*12.6,UPPER.y-.89,-19.3)
		_strut(frame,seat,crown,1.15,1.12)
		_strut(gussets,seat,crown+Vector3(0,0,-10.25),.73,.84)
	_batch_boxes("LoadCrossbeams",Vector3(HALF_LANE*2.0+2.04,1.03,1.04),_hull,beams)
	_batch_boxes("SuspensionPods",Vector3(3.9,1.74,2.9),_hull,pods)
	_batch_boxes("SuspensionFields",Vector3(3.15,.16,2.24),_signal,lights)
	_batch_boxes("CanopyLoadFrames",Vector3.ONE,_deck_panel,frame)
	_batch_boxes("SuspensionTrussBraces",Vector3.ONE,_hull,gussets)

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

func _cabin_finish(tint: Color,strip := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CabinShader
	material.set_shader_parameter(&"steel_tint",tint)
	material.set_shader_parameter(&"powered_strip",1.0 if strip else 0.0)
	material.set_shader_parameter(&"strip_gain",1.0)
	return material

func set_cabin_night(amount: float) -> void:
	if _cabin_floor_finish==null:
		return
	# Use the same clock transition as the Atrium, not the cabin's
	# elevation. The rest of the cabin keeps its neutral stable finish.
	var blend := smoothstep(0.0,1.0,clampf(amount,0.0,1.0))
	_cabin_floor_finish.set_shader_parameter(&"steel_tint",Color("#485b61").lerp(Color("#51463b"),blend))
	_cabin_floor_strip.set_shader_parameter(&"steel_tint",Color("#54a6a0").lerp(Color("#b78753"),blend))
	_cabin_floor_strip.set_shader_parameter(&"strip_gain",lerpf(FLOOR_STRIP_DAY_GAIN,FLOOR_STRIP_NIGHT_GAIN,blend))
	if _cabin_side_finish!=null:
		_cabin_side_finish.set_shader_parameter(&"steel_tint",Color("#acf4e7").lerp(Color("#ffce94"),blend))
	_signal.albedo_color = Color("#3bbab3").lerp(Color("#ffad62"),blend)
	_signal.emission = _signal.albedo_color
	_signal.emission_energy_multiplier = lerpf(.45,.32,blend)

func _build_lift() -> void:
	# The shaft leaves the player inside a visible carriage, not a teleport.
	for side: float in [-1.0,1.0]:
		for offset_z: float in [-2.23,2.23]:
			var shaft := Vector3(side*2.28,(UPPER.y+LOWER.y)*0.5+0.92,offset_z)
			_box(self,"ElevatorGuideColumn",Vector3(LOWER.x,0,LOWER.z)+shaft,Vector3(.17,UPPER.y-LOWER.y+3.2,.17),_hull,true)
			_box(self,"ElevatorGuideLight",Vector3(LOWER.x,0,LOWER.z)+shaft+Vector3(side*.095,0,signf(offset_z)*.095),Vector3(.045,UPPER.y-LOWER.y+3.1,.045),_signal,true)
	# In the Atrium the door jamb aligns with the original steel/window
	# facade. On both landings the lintel and sidewalls block jumps into a
	# bay without blocking the moving roof or anyone using its doorway.
	_build_landing_portal(LOWER,19.05)
	_build_landing_portal(UPPER,UPPER.y+FLIGHT_DECK_CLEARANCE)
	_build_shaft_shell()
	_lower_gate = _landing_gate(LOWER,"SkywayAtriumLandingGate")
	_upper_gate = _landing_gate(UPPER,"SkywaySafetyGate")
	_set_gate(_lower_gate,false)
	_set_gate(_upper_gate,true)
	_lift = AnimatableBody3D.new()
	_lift.name = "SkywayElevator"
	_lift.sync_to_physics = false
	_lift.collision_mask = 0
	_lift.position = LOWER
	add_child(_lift)
	var cabin_steel := _cabin_finish(Color("#68747a"))
	var cabin_dark := _cabin_finish(Color("#26303b"))
	var door_joint := _cabin_finish(Color("#111921"))
	var door_edge := _cabin_finish(Color("#819098"))
	_cabin_floor_finish = _cabin_finish(Color("#485b61"))
	_cabin_floor_strip = _cabin_finish(Color("#54a6a0"),true)
	_cabin_side_finish = _cabin_finish(Color("#acf4e7"),true)
	set_cabin_night(0.0)
	var cabin_strip := _cabin_side_finish
	_box(_lift,"CarriageFloor",Vector3(0,-.12,0),Vector3(4.35,.24,4.35),cabin_dark,true)
	_box(_lift,"CarriageMat",Vector3(0,.01,0),Vector3(3.8,.025,3.7),_cabin_floor_finish)
	_box(_lift,"CarriageBackrail",Vector3(0,.57,-2.13),Vector3(4.27,1.14,.13),cabin_dark,true)
	for sign: float in [-1.0,1.0]:
		_box(_lift,"CarriageSideRail",Vector3(sign*2.11,.54,0),Vector3(.12,1.07,4.27),cabin_dark,true)
		_box(_lift,"SideSleeveLight",Vector3(sign*2.10,1.10,0),Vector3(.075,.045,4.21),cabin_strip)
	_box(_lift,"CarriageRearLight",Vector3(0,1.16,-2.13),Vector3(4.16,.05,.075),cabin_strip)

	# The carriage remains within the existing 2.57 m half-clearance shaft.
	# These upper panels are cladding, not additional blocking geometry:
	# guards, carriage contact and landing safety retain their original shapes.
	_box(_lift,"CabinCeiling",Vector3(0,3.02,0),Vector3(4.37,.16,4.37),cabin_steel,true)
	_box(_lift,"CabinRearCladding",Vector3(0,1.73,-2.13),Vector3(4.35,2.52,.15),cabin_steel,true)
	for side: float in [-1.0,1.0]:
		var name_suffix := "Left" if side<0.0 else "Right"
		_box(_lift,"CabinSideCladding"+name_suffix,Vector3(side*2.12,1.73,0),Vector3(.15,2.52,4.28),cabin_steel,true)
		_box(_lift,"FloorGlow"+name_suffix,Vector3(side*1.96,.025,0),Vector3(.13,.03,3.80),_cabin_floor_strip)
		_box(_lift,"CabinDoor"+name_suffix,Vector3(side*1.067,1.47,2.10),Vector3(2.114,2.94,.10),cabin_dark)
		var door := _lift.get_node("CabinDoor"+name_suffix) as MeshInstance3D
		_cabin_doors.append(door)
		# The dark joint and its metal lip follow each leaf, not the landing.
		# Collision remains the original continuous safety seal.
		for face: float in [-1.0,1.0]:
			var face_name := "Inside" if face<0.0 else "Outside"
			_box(door,"DoorJoint"+face_name,Vector3(-side*1.035,0,face*.054),Vector3(.035,2.89,.008),door_joint)
			_box(door,"DoorEdge"+face_name,Vector3(-side*1.008,0,face*.055),Vector3(.012,2.89,.009),door_edge)
	_box(_lift,"CabinRearSignBed",Vector3(0,2.25,-2.043),Vector3(2.10,.56,.055),cabin_dark)
	_label(_lift,ShipIdentity.CAPS + "  /  SKYWAY",Vector3(0,2.25,-2.008),.0038,Color("#c8e7eb"))
	var cabin_label := _lift.get_child(-1) as Label3D
	cabin_label.name = "CabinIdentification"
	SignFit.fit(cabin_label,Vector2(1.88,.43))
	# One sealed front collision face travels with the car. The original
	# expanding painted doors were harmless only when riders couldn't move.
	_cabin_door_shape = CollisionShape3D.new()
	_cabin_door_shape.name = "CabinDoorSeal"
	var barrier := BoxShape3D.new()
	barrier.size = Vector3(4.31,2.94,.10)
	_cabin_door_shape.shape = barrier
	_cabin_door_shape.position = Vector3(0,1.47,2.10)
	_cabin_door_shape.disabled = true
	_lift.add_child(_cabin_door_shape)
	_set_cabin_closed(0.0)

func _build_landing_portal(at: Vector3, cap_y: float) -> void:
	var tag := "Atrium" if at==LOWER else "Skyway"
	var face := at.z+2.29
	var opening_top := at.y+PORTAL_HEIGHT
	var header_height := cap_y-opening_top
	var header := Node3D.new()
	header.name = tag+"FlushElevatorWall"
	add_child(header)
	_box(header,"OpaqueHeader",Vector3(at.x,opening_top+header_height*.5,face),Vector3(5.24,header_height,.19),_deck_panel,true)
	_box(header,"PortalLintel",Vector3(at.x,opening_top+.07,face+.114),Vector3(5.22,.29,.072),_hull,true)
	_box(header,"PortalSignal",Vector3(at.x,opening_top+.21,face+.159),Vector3(4.08,.035,.036),_signal)
	_box(header,"Threshold",Vector3(at.x,at.y+.018,face),Vector3(PORTAL_WIDTH,.035,.23),_amber)
	for side: float in [-1.0,1.0]:
		var x := at.x+side*(PORTAL_WIDTH*.5+.23)
		_box(header,"PortalJamb",Vector3(x,at.y+PORTAL_HEIGHT*.5,face),Vector3(.46,PORTAL_HEIGHT,.23),_hull,true)
		_box(header,"PortalJambSignal",Vector3(x,at.y+1.55,face+.128),Vector3(.038,2.70,.028),_signal)
		var casing_mid := (face+at.z-SHAFT_CLEARANCE)*.5
		var casing_length := face+SHAFT_CLEARANCE-at.z
		if at==UPPER:
			_box(header,"UpperPortalReturn",Vector3(at.x+side*SHAFT_CLEARANCE,(at.y+cap_y)*.5,casing_mid),
				Vector3(.18,cap_y-at.y,casing_length),_deck_panel,true)
	if at==UPPER:
		_box(header,"UpperPortalBack",Vector3(at.x,(at.y+cap_y)*.5,at.z-SHAFT_CLEARANCE),
			Vector3(SHAFT_CLEARANCE*2.0,cap_y-at.y,.18),_deck_panel,true)
	# Recess a compact station marker inside the mullions. It must not
	# spill across the existing side window stakes on the Atrium level.
	_box(header,"StationPlaque",Vector3(at.x,opening_top+.77,face+.118),Vector3(4.22,.68,.066),_hull)
	_box(header,"StationFloorPill",Vector3(at.x-1.53,opening_top+.77,face+.163),Vector3(.67,.48,.04),_deck_panel)
	_box(header,"StationLabelDivider",Vector3(at.x-.98,opening_top+.77,face+.156),Vector3(.026,.43,.032),_signal)
	for side: float in [-1.0,1.0]:
		_box(header,"HeaderMullion",Vector3(at.x+side*2.36,opening_top+header_height*.5,face+.089),
			Vector3(.15,header_height-.16,.14),_hull)
	_landing_word(header,"FloorNumber","02" if at==LOWER else "01",Vector3(at.x-1.53,opening_top+.77,face+.192),42,.0089,Color("#bcf9f4"))
	_landing_word(header,"Destination","SKYWAY" if at==LOWER else "ATRIUM",Vector3(at.x+.12,opening_top+.77,face+.179),52,.0092,Color("#e4f3f7"))
	# Shape, rather than a font-dependent glyph, so the outline never
	# protrudes or falls back to an unrelated font on Web/mobile.
	var arrow := Node3D.new()
	arrow.name = "LandingDirection"
	arrow.position = Vector3(at.x+1.61,opening_top+.77,face+.176)
	arrow.rotation.z = 0.0 if at==LOWER else PI
	header.add_child(arrow)
	_box(arrow,"ArrowStem",Vector3(0,-.036,0),Vector3(.039,.23,.033),_signal)
	for side: float in [-1.0,1.0]:
		_box(arrow,"ArrowWing",Vector3(side*.055,.074,0),Vector3(.035,.14,.033),_signal)
		(arrow.get_child(-1) as Node3D).rotation.z = side*PI*.25

func _landing_word(header: Node3D, key: String, copy: String, at: Vector3, size: int, pitch: float, color: Color) -> void:
	_label(header,copy,at,pitch,color)
	var legend := header.get_child(-1) as Label3D
	legend.name = key
	legend.font_size = size
	legend.outline_size = 3
	SignFit.fit(legend,Vector2(.52,.38) if key=="FloorNumber" else Vector2(1.85,.46))

func _build_shaft_shell() -> void:
	var shaft := Node3D.new()
	shaft.name = "SkywayServiceCore"
	add_child(shaft)
	var top := UPPER.y-.48
	var size_y := top-LOWER.y
	var mid_y := LOWER.y+size_y*.5
	var rear := LOWER.z-SHAFT_CLEARANCE
	var face := ATRIUM_PORTAL_Z
	var middle := (rear+face)*.5
	var depth := face-rear
	_box(shaft,"LowerRearShaftWall",Vector3(LOWER.x,mid_y,rear),Vector3(SHAFT_CLEARANCE*2.0,size_y,.18),_deck_panel,true)
	for side: float in [-1.0,1.0]:
		_box(shaft,"SideShaftWall",Vector3(LOWER.x+side*SHAFT_CLEARANCE,mid_y,middle),
			Vector3(.18,size_y,depth),_deck_panel,true)
	_box(shaft,"GroundedLowerDeck",Vector3(LOWER.x,LOWER.y-.33,middle),
		Vector3(SHAFT_CLEARANCE*2.0,.63,depth),_hull,true)
	_box(shaft,"StationFrontShaftWall",Vector3(LOWER.x,(19.05+top)*.5,face),
		Vector3(5.24,top-19.05,.19),_deck_glass,true)
	for x: float in [-2.57,-.86,.86,2.57]:
		_box(shaft,"PortElevatorMullion",Vector3(LOWER.x+x,(19.05+top)*.5,face+.14),
			Vector3(.19,top-19.05,.24),_deck_panel)
	for y: float in [19.24,24.3,29.4,34.5,36.35]:
		_box(shaft,"PortElevatorFloorBand",Vector3(LOWER.x,y,face+.14),Vector3(5.36,.27,.26),_deck_panel)
	# Mount the caption on a real plaque ahead of the glazing mullions.
	# Keep it decorative so the existing shaft collision stays unchanged.
	_box(shaft,"SkywayLiftCaptionPanel",Vector3(LOWER.x,25.4,face+.30),Vector3(4.8,.84,.08),_deck_panel)
	_label(shaft,"SKYWAY LIFT",Vector3(LOWER.x,25.4,face+.351),.013,Color("#e5c491"))
	var caption := shaft.get_child(shaft.get_child_count()-1) as Label3D
	caption.name="SkywayLiftCaption"
	caption.double_sided=false
	SignFit.fit(caption,Vector2(4.56,.70))

func _landing_gate(at: Vector3,label: String) -> StaticBody3D:
	var gate := StaticBody3D.new()
	gate.name = label
	gate.collision_mask = 0
	gate.position = at + Vector3(0,0,2.29)
	add_child(gate)
	# Place this collision in the facade plane, outside the moving car.
	_box(gate,"SafetyBarrier",Vector3(0,PORTAL_HEIGHT*.5,0),Vector3(PORTAL_WIDTH,PORTAL_HEIGHT,.12),_hull,true)
	_box(gate,"SafetyLight",Vector3(0,1.73,.069),Vector3(PORTAL_WIDTH-.23,.045,.032),_amber)
	_box(gate,"SafetyDoorJoint",Vector3(0,1.56,.068),Vector3(.033,PORTAL_HEIGHT-.08,.022),_deck_panel)
	return gate

func _set_cabin_closed(closure: float) -> void:
	for i in _cabin_doors.size():
		var panel := _cabin_doors[i]
		panel.visible = closure > .001
		panel.scale.x = maxf(.001,closure)
		# Retract into the jamb without exceeding the original car footprint.
		var side := -1.0 if i==0 else 1.0
		panel.position.x = side*(2.134-1.067*closure)

func view_light_mix(world_position: Vector3) -> float:
	if not is_instance_valid(_lift):
		return -1.0
	var feet := to_local(world_position)
	var into_car := feet-_lift.position
	if absf(into_car.x)>LIFT_HALF_WIDTH or into_car.y<-.25 or into_car.y>1.30 or into_car.z < -LIFT_HALF_WIDTH:
		return -1.0
	var rise := smoothstep(LOWER.y+.5,UPPER.y-.45,_lift.position.y)
	# Leave sky reflections off while they would be observed reflecting the
	# shaft on the player's gun. Near the upper landing, reach normal
	# outdoor lighting past the doorway instead of during the moving ride.
	if into_car.z<=2.27:
		return LIFT_VIEW_LIGHT_CEILING*rise
	if not in_transit() and _lift.position.is_equal_approx(UPPER) and into_car.z<5.2:
		return lerpf(LIFT_VIEW_LIGHT_CEILING,1.0,smoothstep(2.27,5.2,into_car.z))
	return -1.0

func _inside_hangar(at: Vector3) -> bool:
	if not at.is_finite() or at.y<=HANGAR_BASE or at.y>=HANGAR_RIDGE-.08:
		return false
	if not Geometry2D.is_point_in_polygon(Vector2(at.x,at.z),_hangar_outline):
		return false
	if at.y<HANGAR_CROWN-.08:
		return true
	# Near the bevel, query the same triangles used by the visible roof.
	var start := Vector3(at.x,HANGAR_RIDGE+1.0,at.z)
	for i in range(0,_hangar_roof_faces.size(),3):
		var roof_hit: Variant = Geometry3D.ray_intersects_triangle(start,Vector3.DOWN,
			_hangar_roof_faces[i],_hangar_roof_faces[i+1],_hangar_roof_faces[i+2])
		if roof_hit is Vector3:
			return at.y<roof_hit.y-.08
	return false

func update_exterior_glazing(world_eye: Vector3) -> void:
	var interior := _inside_hangar(to_local(world_eye))
	var mode := BaseMaterial3D.TRANSPARENCY_ALPHA if interior else BaseMaterial3D.TRANSPARENCY_DISABLED
	if _hangar_glass.transparency!=mode:
		_hangar_glass.transparency=mode

func contains_world(world_position: Vector3) -> bool:
	var at := to_local(world_position)
	return at.y>UPPER.y-7.0 and _inside_hangar(at)


# Older campaign checkpoints can stand at either long end of the former
# oval, where the new circular track no longer has a floor. Preserve
# checkpoints that still have a safe landing. An empty shaft is not a floor.
func recover_legacy_checkpoint(world_position: Vector3) -> Vector3:
	var at := to_local(world_position)
	if absf(at.y-UPPER.y)>.65:
		return world_position
	var in_upper_car := absf(at.x-UPPER.x)<LIFT_HALF_WIDTH and absf(at.z-UPPER.z)<LIFT_HALF_WIDTH
	if in_upper_car and (not is_instance_valid(_lift) or not _lift.position.is_equal_approx(UPPER)):
		return to_global(Vector3(UPPER.x,UPPER.y+.06,ATRIUM_PORTAL_Z+4.0))
	var legacy_radius := Vector2(maxf(0.0,absf(at.x)-LEGACY_HALF_STRAIGHT),at.z).length()
	var legacy_lane := legacy_radius>=TURN-HALF_LANE-.12 and legacy_radius<=TURN+HALF_LANE+.12
	var legacy_pit := at.x>=-.12 and at.x<=36.12 and at.z>=-(TURN-HALF_LANE)-.12 and at.z<=PIT_FRONT_Z+.12
	if not legacy_lane and not legacy_pit:
		return world_position
	var radius := Vector2(at.x,at.z).length()
	if radius>=TURN-HALF_LANE+.38 and radius<=TURN+HALF_LANE-.38:
		return world_position
	var apron_west := _point(PIT_INLET_FIRST,-HALF_LANE).x
	var apron_east := _point(PIT_INLET_LAST,-HALF_LANE).x
	var apron_back := -sqrt(maxf(0.0,pow(TURN-HALF_LANE,2)-at.x*at.x))
	var in_apron := (at.x>apron_west+.42 and at.x<apron_east-.42 and
		at.z>=apron_back-.16 and at.z<=PIT_FRONT_Z-.28)
	if in_apron:
		return world_position
	if legacy_pit and not legacy_lane:
		return to_global(Vector3(UPPER.x,UPPER.y+.06,ATRIUM_PORTAL_Z+4.0))
	var safe_radius := clampf(legacy_radius,TURN-HALF_LANE+2.0,TURN+HALF_LANE-2.0)
	var projected := Vector2(at.x,at.z).normalized()*safe_radius
	return to_global(Vector3(projected.x,UPPER.y+.06,projected.y))

func _station(at: Vector3) -> Vector3:
	return LOWER if absf(at.y - LOWER.y) < absf(at.y - UPPER.y) else UPPER

func _near_station(at: Vector3, station: Vector3) -> bool:
	var offset := at - station
	return absf(offset.x)<2.25 and offset.z> -2.13 and offset.z<4.8 and absf(offset.y)<0.9

func _on_carriage(at: Vector3, station: Vector3) -> bool:
	var offset := at - station
	return absf(offset.x)<1.76 and offset.z> -1.73 and offset.z<1.70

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
	if actor.get(&"motorcycle_active")==true and actor.has_method(&"_set_motorcycle_active"):
		actor.call(&"_set_motorcycle_active",false)
	_rider = actor
	_move_to(UPPER if station == LOWER else LOWER)
	return true

func in_transit() -> bool:
	return _lift_elapsed < LIFT_SECONDS and _lift_from != _lift_to

func _move_to(to: Vector3) -> void:
	_lift_from = _lift.position
	_lift_to = to
	_lift_elapsed = 0.0
	_waiting_for_clearance = false
	_set_gate(_upper_gate,true)
	_cabin_door_shape.set_deferred(&"disabled",false)
	set_physics_process(true)
	if to == UPPER:
		reset_targets()

func _set_gate(gate: StaticBody3D, closed: bool) -> void:
	gate.visible = closed
	gate.set_deferred(&"collision_layer",1 if closed else 0)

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
	var t := smoothstep(CABIN_DOOR_SECONDS,LIFT_SECONDS-CABIN_DOOR_SECONDS,next_elapsed)
	var next := _lift_from.lerp(_lift_to,t)
	_waiting_for_clearance = _lower_landing_occupied(next.y)
	if _waiting_for_clearance:
		return
	_lift_elapsed = next_elapsed
	var travel := next-_lift.position
	_lift.position = next
	# Close the lower door after the rising cabin is clear of the doorway.
	# The upper door closes before the ceiling/edge becomes a climb route.
	if _lift_to==UPPER and not _lower_gate.visible and next.y > LOWER.y+PORTAL_HEIGHT:
		_set_gate(_lower_gate,true)
	_set_cabin_closed(smoothstep(0.0,CABIN_DOOR_SECONDS,minf(next_elapsed,LIFT_SECONDS-next_elapsed)))
	# Active CharacterBody riders get floor transport from the moving car
	# and keep their own input/velocity. Paused riders skip move_and_slide;
	# keep their last relative position without reactivating their controls.
	if is_instance_valid(_rider) and _rider.get(&"active")==false:
		_rider.global_position += global_basis*travel
		if _rider.has_method(&"_reset_view_samples"):
			_rider.call(&"_reset_view_samples")
	if _lift_elapsed >= LIFT_SECONDS:
		_set_gate(_upper_gate,_lift_to != UPPER)
		_set_gate(_lower_gate,_lift_to != LOWER)
		_cabin_door_shape.set_deferred(&"disabled",true)
		_rider = null
		_lower_caller = null
		set_physics_process(false)

func ensure_targets() -> void:
	if not dummies.is_empty():
		return
	# Sparse solo stations alternate sides. Wide outside paths remain free
	# for timed laps even with every breakable dummy enabled.
	var places := [[5,-6.0],[24,5.5],[40,-6.2],[55,5.5],[70,-6.5],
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
