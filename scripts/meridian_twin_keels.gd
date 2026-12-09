extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const LiftAudio := preload("res://scripts/field_audio.gd")
const ExhibitOptics := preload("res://scripts/field_binoculars.gd")
const WAYFINDING_SAFE_AREA := Vector2(8.65,1.24)
## New architecture authored from the three-view reference. No old Meridian
## meshes, floor plan, roof, exterior shell, or room scripts are instantiated.
## +Z faces the arrival ramp. Map the owning world transform at integration.
signal lift_arrived(on_skyway: bool)
const DECK_Y := 11.0
const TRACK_Y := 25.0
const TRACK_BARRIER_HEIGHT := 1.13
const TRACK_BARRIER_THICKNESS := .32
const TRACK_DOME_HEIGHT := 22.0
const TRACK_DOME_THICKNESS := .18
const TRACK_DOME_TRIM_DEPTH := .18
const TRACK_DOME_TRIM_ANGLE := .0125
const TRACK_DOME_OUTSIDE_TINT := .66
const TRACK_DOME_INSIDE_TINT := .22
const TRACK_DOME_SHADER := preload("res://assets/track_retractable_glass.gdshader")
const TRACK_DOME_STEEL_SHADER := preload("res://assets/track_retractable_steel.gdshader")
var _track_dome:MeshInstance3D
var _track_dome_trim:MeshInstance3D
var _track_dome_body:StaticBody3D
var _track_dome_open:=0.0
var _kickstart_red:=false
var _kickstart_red_mix:=0.0
var _heartbeat_clock:=0.0
const ShowPalette:=preload("res://scripts/party_palette.gd")
const INNER_X := 66.0
const OUTER_X := 116.0
const KEEL_CENTER := 91.0
# This exact chamfered plan supplies each lower flight deck's mesh,
# collider and location fallback. Mirror it for the port keel.
static var _keel_footprint := PackedVector2Array([Vector2(INNER_X,-101),Vector2(83,-110),Vector2(110,-101),
	Vector2(OUTER_X,-87),Vector2(OUTER_X,78),Vector2(104,96),Vector2(78,96),
	Vector2(INNER_X,78)])
const ROAD_INNER := 49.0
const ROAD_OUTER := 64.0
const ARRIVAL_FOOT := Vector3(91,0,151)
const ARRIVAL_THRESHOLD := Vector3(91,DECK_Y,96)
const PORT_RAMP_THRESHOLD := Vector3(-91,DECK_Y,96)
const PORT_RAMP_FOOT := Vector3(-91,0,166)
const HUB_SPAWN := Vector3(91,DECK_Y+.05,69)
const PORT_LANDING := Vector3(-70,DECK_Y+.05,0)
const STARBOARD_LANDING := Vector3(70,DECK_Y+.05,0)
const LIFT_BOTTOM := Vector3(-88,DECK_Y,0)
const LIFT_TOP := Vector3(-88,TRACK_Y,0)
const LIFT_FLOOR_SIZE := Vector3(7.15,.48,7.7)
# Keep a distinct render surface above the stationary deck at both docks.
# Collision and passenger support stay on the original landing datum.
const LIFT_FINISH_CLEARANCE := .035
const LIFT_TRAVEL_SECONDS := 3.8
const LIFT_DOOR_SECONDS := .20
const LIFT_DOOR_HEIGHT := 3.10
const LIFT_DOOR_TOP := 3.34
const LIFT_CLEARANCE := .12
const GLASS_TINT_STRENGTH := .25
const PORT_ROOF_Y := 18.77
# The roof collar meets the fixed front glazing, not the oversized
# opening that formerly left an unguarded drop in front of the shaft.
const LIFT_SHAFT_TRANSOM_X := -84.17
const LIFT_SHAFT_TRANSOM_DEPTH := .18
const PORT_SHAFT_MIN_X := -92.39
const PORT_SHAFT_MAX_X := LIFT_SHAFT_TRANSOM_X + LIFT_SHAFT_TRANSOM_DEPTH*.5 - .006
const PORT_SHAFT_HALF_Z := 5.48
const PORT_GLAZING_BROW_TOP := PORT_ROOF_Y+.03
const PORT_GLAZING_BROW_BOTTOM := 17.98
const PORT_GLAZING_SILL_BOTTOM := DECK_Y-.03
const PORT_GLAZING_SILL_TOP := 11.635
# The outer boundary of the continuous port roof, including its stern shoulder.
static var _port_roof_outline := PackedVector2Array([Vector2(-67,-99),Vector2(-83,-108),Vector2(-110,-99),Vector2(-115,-88),Vector2(-115,77),Vector2(-104,94.8),Vector2(-78,94.8),Vector2(-67,77)])
const MUSEUM_DOOR := Vector3(91,DECK_Y+.05,40)
# Leave a service strip between the glass and the fitted material displays.
const MUSEUM_EXHIBIT_X := 105.5
const TRACK_CONNECT := Vector3(-55,TRACK_Y+.05,0)

var _colors: Dictionary[String,StandardMaterial3D] = {}
var _sheet_glass: StandardMaterial3D
var arrival_drop := 0.0
var _light: DirectionalLight3D
var _authored_lamps: Array[OmniLight3D] = []
var _authored_lamp_phases:=PackedFloat32Array()
var _authored_lamp_energies:=PackedFloat32Array()
var _floor_guide: StandardMaterial3D
var _mesh_pool: Dictionary[Vector3,BoxMesh] = {}
var _soft_edge_pool: Dictionary[Vector3,ArrayMesh] = {}
# Rounded extrusion profiles only on high-contact architectural edges. Keep
# signs, pane faces, walkable decks and load-bearing panels on their old mesh.
const SOFT_EDGE_FAMILIES := [
	"RecessedPortalJamb", "RecessedPortalLintel",
	"BridgeLowerDeckTrim", "BridgeLowerGlazingTrim", "MuseumNeckLowerGlazingTrim",
	"PortNeckLowerGlazingTrim", "MuseumBaseRail", "MuseumBridgeJamb", "MuseumBridgeLintel",
	"TutorialPortalJamb", "TutorialPortalSill", "TutorialPortalHeader", "TutorialOuterMullion",
	"TrainingExteriorWindowSill", "TrainingExteriorWindowHeader", "TrainingExteriorWindowMullion",
	"SharedRoomGlazingSill", "SharedRoomGlazingHeader", "SharedRoomGlazingMullion",
	"LinkEntryGlazingSill", "LinkEntryGlazingHeader", "LinkEntryGlazingMullion",
	"PortApproachWindowSill", "PortApproachWindowHeader", "PortInboardGallerySill", "PortInboardGalleryHeader",
	"PortTrussBaySill", "PortTrussBayHeader", "PortTrussOpeningTrim",
	# Skyway trims keep the real cabin and tower envelopes; glazing
	# and the walkable landing surfaces stay deliberately flat.
	"LiftTowerPost", "LiftFloorBand", "LiftGateSideReturn", "SkywayLiftCaptionRail",
	"CabinCornerLeft", "CabinCornerRight", "CabinDoorMeetingStileLeft", "CabinDoorMeetingStileRight",
	"CabinDoorSillLeft", "CabinDoorSillRight", "CabinDoorPocket",
]

var _shape_pool: Dictionary[Vector3,BoxShape3D] = {}
var _cabin_floor_finish: ShaderMaterial
var _cabin_floor_strip: ShaderMaterial
var _cabin_side_finish: ShaderMaterial
const DISTANT_TRIM_SHADER := preload("res://assets/party_distant_trim.gdshader")
var _party_far_trim:Array[MeshInstance3D]=[]
var _rainbow_exhausts: Array[StandardMaterial3D] = []
var _exhaust_plumes: Array[StandardMaterial3D] = []
var _exhaust_meshes: Array[MeshInstance3D] = []
const EXHAUST_PHASE_PERIOD := TAU*10.0 # Exact common period of 2.1 and 1.6 rad/s pulses.
const EXHAUST_ROOT_Y := -.76
var _exhaust_phase := 0.0
var _party_spots: Array[SpotLight3D] = []
const ShowBloom := preload("res://scripts/meridian_show_bloom.gd")
const PARTY_BLOOM_COLLAR_STAGE := 9
var _party_bloom: Node3D
var _party_beams: Array[MeshInstance3D] = []
var _party_beam_origins: Array[Vector3] = []
const PARTY_SWEEP_PERIOD := TAU*10000.0 # Speed and harmonics each have two decimal places.
var _party_sweep := 0.0
var _party_strength := 0.0
var _party_beam_heads: Array[MeshInstance3D] = []
var _party_beam_yokes: Array[MeshInstance3D] = []
const KickstartChopper := preload("res://scripts/meridian_kickstart_chopper.gd")
enum PartyPayload { NONE, EARTH, CHOPPER }
var _party_payload:=PartyPayload.NONE
var _kickstart_chopper:Node3D
var _party_ball: MeshInstance3D
var _party_ball_solid: StaticBody3D
var _party_pedestal: MeshInstance3D
var _party_pole_sleeves:Array[MeshInstance3D]=[]
var _party_pole_collars:Array[MeshInstance3D]=[]
var _party_pole_height:=0.0
var _party_pedestal_base: MeshInstance3D
var _party_pedestal_solid: StaticBody3D
var _party_pedestal_base_solid: StaticBody3D
var _party_ball_rise := 0.0
var _party_ball_unfold := 0.0
var _party_ball_low_y := 0.0
var _party_ball_high_y := 0.0
var _party_hatch_open := 0.0
var _last_hatch_pose := -1.0
var _last_globe_unfold := -1.0
var _party_hatch_panels:Array[MeshInstance3D]=[]
var _party_hatch_bodies:Array[StaticBody3D]=[]
var _party_reflections:Array[SpotLight3D]=[]
const PARTY_HATCH_RADIUS:=9.0
const PARTY_BALL_RADIUS := 320.0
const PARTY_GLOBE_CLEARANCE := 104.0
# The half-size faceted shell's axial underside is 2.254 m above a perfect sphere.
# Seat the shell on the existing collar without extending the telescopic pole.
const PARTY_GLOBE_DOCK_INSET := 2.255
# Keep the deck light pools in range rather than moving them out with the art.
const PARTY_REFLECTION_RADIUS := 160.0
const PARTY_GLOBE_MESH := preload("res://scripts/meridian_folding_globe.gd")
const PARTY_GLOBE_RAISED_Y := TRACK_Y+PARTY_GLOBE_CLEARANCE+PARTY_BALL_RADIUS
const PARTY_GLOBE_PARKED_Y := TRACK_Y-.52-2.75
const PARTY_GLOBE_STACK_UP_Y := TRACK_Y+PARTY_GLOBE_CLEARANCE+PARTY_GLOBE_MESH.STACK_HALF_HEIGHT
const PARTY_DOME_TRANSITION_SECONDS := 2.4
const PARTY_GLOBE_DEPLOY_SECONDS := 9.8
const PARTY_GLOBE_RETURN_SECONDS := 6.7
const PARTY_POLE_STAGES := 20
const PARTY_POLE_OUTER_RADIUS := 2.50
const PARTY_POLE_INNER_RADIUS := 1.04
const PARTY_POLE_OVERLAP := .40
const PARTY_BALL_SHADER := preload("res://assets/party_mirror_ball.gdshader")
const PARTY_BEAM_HEIGHT := 3480.0
const DISTANT_SHOW_SHARED_EXTENT := 4200.0
const DISTANT_SHOW_SHARED_MIN_RANGE := 4000.0
const PARTY_BEAM_CULL_MARGIN := 50000.0
var _party_view_far := 0.0
var _party_observer_distance := -1.0
# Local lamps never affect the optical proxies beyond the normal scene clip.
const PARTY_LIGHT_RANGE_MARGIN := 800.0
# Far trim's shader begins at 1900m; the entire ship fits inside this margin.
const PARTY_TRIM_NEAR_CUTOFF := 1500.0
const PARTY_PHASE_RATE := 127.0/60.0/6.0
const PARTY_BEAM_SHADER := preload("res://assets/party_searchlight.gdshader")
var _rainbow_lenses: Array[MeshInstance3D] = []
var _rainbow_lens_materials: Array[StandardMaterial3D] = []
var _rainbow_lens_phases:Array[float]=[]
var _rainbow_lens_perimeter:Array[bool]=[]
var _rainbow_perimeter: Array[MeshInstance3D] = []
var _rainbow_active := false
var _rainbow_phase := 0.0
var _last_cabin_night := 0.0
const CABIN_FLOOR_DAY_GAIN := .40
const CABIN_FLOOR_NIGHT_GAIN := .30
var _lift: AnimatableBody3D
var _cabin_door_meshes:Array[MeshInstance3D]=[]
var _cabin_door_shapes:Array[CollisionShape3D]=[]
enum LiftDoorPhase { OPEN, CLOSING, SEALED, OPENING }
var _lift_door_phase := LiftDoorPhase.OPEN
var _lift_door_elapsed := 0.0
var _in_transit := false
var _at_top := false
var _lift_start := Vector3.ZERO
var _lift_target := Vector3.ZERO
var _lift_elapsed := 0.0
var _lift_to_skyway := false
var _lift_blocked := false
var _lift_caller: CharacterBody3D
var _upper_landing_guard: StaticBody3D
var _upper_warning: MeshInstance3D
var _lower_landing_guard: StaticBody3D
var _lower_warning: MeshInstance3D

var defer_assembly := false

func _ready() -> void:
	if not defer_assembly:
		assemble(false)

## Preserve authored order; the opaque desktop cover owns the staged frames.
func assemble(stage_ship: bool) -> void:
	_style()
	_keel(-1.0)
	_keel(1.0)
	if stage_ship:
		await get_tree().process_frame
	_build_party_beams()
	if stage_ship:
		await get_tree().process_frame
	_arrival()
	_port_arrival()
	if stage_ship:
		await get_tree().process_frame
	_museum()
	if stage_ship:
		await get_tree().process_frame
	_port_rooms()
	_port_profile()
	_bridge()
	if stage_ship:
		await get_tree().process_frame
		await _racetrack(true)
		await get_tree().process_frame
	else:
		_racetrack()
	_lift_tower()
	_detail_floor_routes()
	_mark("ArrivalCheckpoint",HUB_SPAWN)
	_mark("MuseumThreshold",MUSEUM_DOOR)
	_mark("TrackAccess",TRACK_CONNECT)
	_mark("PortLanding",PORT_LANDING)
	_mark("StarboardLanding",STARBOARD_LANDING)
	_mark("TrainingTutorial",Vector3(-102,DECK_Y+.05,61))
	_mark("TrainingPlates",Vector3(-102,DECK_Y+.05,-35))
	_mark("TrainingFoundry",Vector3(-102,DECK_Y+.05,37))
	_mark("PlayerStart",HUB_SPAWN)
	_prepare_party_lenses()

func _style() -> void:
	for spec: Array in [
		["panel","#64717c",.62,.47],["floor","#9a9c9a",.55,.55],
		["keel","#34383c",.62,.45],["frame","#788387",.50,.54],
		["road","#24272b",.93,.04],["paint","#d4cabc",.75,.04],
		["light","#efad68",.38,.05],["thruster_glow","#77b9b8",.38,.05],["glass","#eeeeee",.11,.11],
		["thruster_signal","#458b89",.47,.35],["rim","#414b54",.63,.47],["wood","#906d4c",.55,.04],
		["warm","#e9bf86",.46,.22],["interior","#d3b28e",.72,.09]
	]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color=Color(spec[1])
		mat.roughness=spec[2]
		mat.metallic=spec[3]
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		_colors[spec[0]]=mat
	var glass_mat: StandardMaterial3D=_colors["glass"]
	# Both sides keep the same optical transmission, even off the ship.
	# Never switch live panes to solid hull panels based on the camera.
	glass_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color.a=.29*GLASS_TINT_STRENGTH
	# Closed box panes tint once, just like single-face diagonal panes.
	# The two materials differ only in culling, not color or weathering.
	glass_mat.cull_mode=BaseMaterial3D.CULL_BACK
	_sheet_glass=glass_mat.duplicate() as StandardMaterial3D
	_sheet_glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	var exhaust: StandardMaterial3D=_colors["thruster_glow"]
	exhaust.emission_enabled=true
	exhaust.emission=Color("#83e8dc")
	exhaust.emission_energy_multiplier=1.45
	var lm: StandardMaterial3D=_colors["light"]
	lm.emission_enabled=true
	lm.emission=Color("#ffb873")
	lm.emission_energy_multiplier=.81

func _parent(label: String) -> Node3D:
	var n := Node3D.new()
	n.name=label
	add_child(n)
	return n

func _body(parent: Node3D,label: String) -> StaticBody3D:
	var n:=StaticBody3D.new()
	n.name=label
	n.collision_layer=1
	n.collision_mask=0
	parent.add_child(n,true)
	return n

func _mark(label: String,where: Vector3) -> void:
	var n := Marker3D.new()
	n.name=label
	add_child(n)
	n.position=where

func _box(parent: Node3D,label: String,at: Vector3,size: Vector3,finish: String,solid:=false,orientation:=Basis.IDENTITY) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	if label in SOFT_EDGE_FAMILIES:
		if not _soft_edge_pool.has(size):
			_soft_edge_pool[size]=_soft_extrusion(size)
		out.mesh=_soft_edge_pool[size]
		out.set_meta(&"meridian_soft_edge",true)
	else:
		if not _mesh_pool.has(size):
			var fresh:=BoxMesh.new()
			fresh.size=size
			_mesh_pool[size]=fresh
		out.mesh=_mesh_pool[size]
	out.name=label
	out.material_override=_authored_hull_finish(label,finish)
	parent.add_child(out,true)
	out.position=at
	out.basis=orientation
	if solid:
		var b:=_body(parent,label+"Body")
		b.position=at
		b.basis=orientation
		var s:=CollisionShape3D.new()
		if not _shape_pool.has(size):
			var bs:=BoxShape3D.new()
			bs.size=size
			_shape_pool[size]=bs
		s.shape=_shape_pool[size]
		if finish=="glass":
			s.set_meta(&"hub_polish_kind",&"window")
		elif finish in ["panel","frame"]:
			s.set_meta(&"hub_polish_kind",&"wall")
		b.add_child(s)
	return out

# Two rounded facets per corner, hard square joints at the seam. Along each
# trim piece, round inward only: the authored outer dimensions do not change.
# Same mesh instance and material slot; the original solid stays authoritative.
func _soft_extrusion(size: Vector3) -> ArrayMesh:
	var axis:=0
	for i in [1,2]:
		if size[i]>size[axis]:
			axis=i
	var across:=(axis+1)%3
	var up:=(axis+2)%3
	var half:=size*.5
	var radius:=minf(.12,minf(size[across],size[up])*.23)
	var ring:=PackedVector3Array()
	var normals:=PackedVector3Array()
	for corner in 4:
		var middle:=(float(corner)+.5)*PI*.5
		var x:=signf(cos(middle))*(half[across]-radius)
		var y:=signf(sin(middle))*(half[up]-radius)
		for cut in 3:
			var a:=float(corner)*PI*.5+float(cut)*PI*.25
			var normal:=Vector3.ZERO
			normal[across]=cos(a)
			normal[up]=sin(a)
			var point:=Vector3.ZERO
			point[across]=x+normal[across]*radius
			point[up]=y+normal[up]*radius
			ring.append(point)
			normals.append(normal)
	var along:=Vector3.ZERO
	along[axis]=1.0
	var length_vector:=along*half[axis]
	var st:=_surface()
	for i in ring.size():
		var j:=(i+1)%ring.size()
		var a:=ring[i]-length_vector
		var b:=ring[j]-length_vector
		var c:=ring[j]+length_vector
		var d:=ring[i]+length_vector
		var u:=float(i)/ring.size()
		var v:=float(i+1)/ring.size()
		_soft_tri(st,[a,d,b],[normals[i],normals[i],normals[j]],
			[Vector2(u,0),Vector2(u,1),Vector2(v,0)])
		_soft_tri(st,[b,d,c],[normals[j],normals[i],normals[j]],
			[Vector2(v,0),Vector2(u,1),Vector2(v,1)])
		var uv_a:=Vector2(ring[i][across]/size[across]+.5,ring[i][up]/size[up]+.5)
		var uv_b:=Vector2(ring[j][across]/size[across]+.5,ring[j][up]/size[up]+.5)
		_soft_tri(st,[-length_vector,a,b],[-along,-along,-along],[Vector2(.5,.5),uv_a,uv_b])
		_soft_tri(st,[length_vector,c,d],[along,along,along],[Vector2(.5,.5),uv_b,uv_a])
	st.index()
	st.generate_tangents()
	var mesh:=st.commit()
	mesh.set_meta(&"meridian_edge_radius",radius)
	return mesh

func _soft_tri(st: SurfaceTool,vertices: Array[Vector3],normals: Array[Vector3],uvs: Array[Vector2]) -> void:
	# Surfaces are clockwise from the outside; caps retain flat normals.
	var order:=[0,1,2]
	if (vertices[1]-vertices[0]).cross(vertices[2]-vertices[0]).dot(normals[0]+normals[1]+normals[2])>0.0:
		order=[0,2,1]
	for i: int in order:
		st.set_normal(normals[i])
		st.set_uv(uvs[i])
		st.add_vertex(vertices[i])

func _beam(parent: Node3D,label: String,a: Vector3,b: Vector3,thick: float,finish: String,solid:=false) -> void:
	var d:=b-a
	var rot:=Basis(Quaternion(Vector3.UP,d.normalized()))
	_box(parent,label,(a+b)*.5,Vector3(thick,d.length(),thick),finish,solid,rot)

func _tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func _quad(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	_tri(st,a,b,c)
	_tri(st,a,c,d)

func _roof_slab(parent:Node3D,top_label:String,soffit_label:String,a:Vector3,b:Vector3,c:Vector3,d:Vector3,finish:String) -> void:
	# Keep the established top datum; close the 24cm steel roof section
	# downward. Hard edges separate the perimeter fascia from both skins.
	var top:=_surface()
	top.set_smooth_group(-1)
	_quad(top,a,b,c,d)
	_finish(parent,top_label,top,finish,true)
	var under:=_surface()
	under.set_smooth_group(-1)
	var drop:=Vector3.DOWN*.24
	_quad(under,a+drop,d+drop,c+drop,b+drop)
	var corners: Array[Vector3]=[a,b,c,d]
	for i in 4:
		var start:=corners[i]
		var end:=corners[(i+1)%4]
		_quad(under,start,start+drop,end+drop,end)
	_finish(parent,soffit_label,under,finish)
	var upper:=parent.get_node(top_label) as MeshInstance3D
	var lower:=parent.get_node(soffit_label) as MeshInstance3D
	lower.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_merge_shell_collision(parent,top_label,upper,lower)

# One authoritative collider for the actual top, underside and edge faces.
# Both meshes share the body's local origin; never add a second solid.
func _merge_shell_collision(parent:Node3D,top_label:String,upper:MeshInstance3D,lower:MeshInstance3D) -> void:
	var body:=parent.get_node(top_label+"Body") as StaticBody3D
	var shape_node:=body.get_child(0) as CollisionShape3D
	var merged:=ConcavePolygonShape3D.new()
	var faces:=upper.mesh.get_faces()
	faces.append_array(lower.mesh.get_faces())
	merged.set_faces(faces)
	merged.backface_collision=true
	shape_node.shape=merged

func _surface() -> SurfaceTool:
	var t:=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	return t

func _finish(parent: Node3D,label: String,build: SurfaceTool,material_name: String,solid:=false) -> void:
	build.generate_normals()
	var m:=MeshInstance3D.new()
	m.name=label
	m.mesh=build.commit()
	m.material_override=_sheet_glass if material_name=="glass" else _authored_hull_finish(label,material_name)
	parent.add_child(m)
	if solid:
		var b:=_body(parent,label+"Body")
		var c:=CollisionShape3D.new()
		var s:=m.mesh.create_trimesh_shape()
		s.backface_collision=true
		c.shape=s
		b.add_child(c)

# Offset both adjacent edges to the same bisector at a hull corner.
# Cut ends instead use the perpendicular of their own segment.
static func _rim_corner(previous:Vector3,point:Vector3,next:Vector3) -> Vector3:
	var incoming:Vector3=(point-previous).normalized().cross(Vector3.UP)
	var outgoing:Vector3=(next-point).normalized().cross(Vector3.UP)
	var bisector:Vector3=(incoming+outgoing).normalized()
	return bisector/bisector.dot(outgoing)

func _rim_span(st:SurfaceTool,p:Vector3,q:Vector3,p_offset:Vector3,q_offset:Vector3,height:float,cap_start:bool,cap_end:bool,solid:StaticBody3D=null) -> void:
	var lift:=Vector3.UP*height
	var a:=p+p_offset
	var b:=p-p_offset
	var c:=q-q_offset
	var d:=q+q_offset
	_quad(st,a+lift,b+lift,c+lift,d+lift)
	_quad(st,a,d,c,b)
	_quad(st,a+lift,d+lift,d,a)
	_quad(st,b+lift,b,c,c+lift)
	if cap_start:
		_quad(st,b+lift,a+lift,a,b)
	if cap_end:
		_quad(st,d+lift,c+lift,c,d)
	# Convex sub-solids retain the former box ray behavior at overlapping
	# sill/bridge seams. Every vertex uses the exact visual miter profile.
	if solid!=null:
		var shape:=ConvexPolygonShape3D.new()
		shape.points=PackedVector3Array([a,b,c,d,a+lift,b+lift,c+lift,d+lift])
		var collision:=CollisionShape3D.new()
		collision.shape=shape
		solid.add_child(collision)

func _keel(side: float) -> void:
	var n:=_parent("PortKeel" if side<0.0 else "StarboardKeel")
	# Identical plan families split by a 132 m void, instead of one wide carrier.
	var plan:=_keel_footprint
	var deck:=_surface()
	var plating:=_surface()
	var bottom:=_surface()
	var rim:=_surface()
	var rim_light:=_surface()
	var rim_body:=_body(n,"RecessedDeckRimBody")
	rim.set_smooth_group(-1)
	rim_light.set_smooth_group(-1)
	for i in plan.size():
		var a:=plan[i]
		var b:=plan[(i+1)%plan.size()]
		var at:=Vector3(a.x*side,DECK_Y,a.y)
		var bt:=Vector3(b.x*side,DECK_Y,b.y)
		var am:=Vector3(lerpf(a.x,KEEL_CENTER,.08)*side,7.8,a.y*.975)
		var bm:=Vector3(lerpf(b.x,KEEL_CENTER,.08)*side,7.8,b.y*.975)
		var ab:=Vector3(lerpf(a.x,KEEL_CENTER,.30)*side,3.0,a.y*.908)
		var bb:=Vector3(lerpf(b.x,KEEL_CENTER,.30)*side,3.0,b.y*.908)
		# Mirroring the port plan reverses handedness. Reverse its winding
		# too so the deck faces the sky and both skins face outward.
		var center := Vector3(side*KEEL_CENTER,DECK_Y,0)
		var lower := Vector3(side*KEEL_CENTER,3.0,0)
		if side>0.0:
			_tri(deck,at,bt,center)
			_quad(plating,at,am,bm,bt)
			_quad(bottom,am,ab,bb,bm)
			_tri(bottom,ab,lower,bb)
		else:
			_tri(deck,at,center,bt)
			_quad(plating,at,bt,bm,am)
			_quad(bottom,am,bm,bb,ab)
			_tri(bottom,ab,bb,lower)
		# Gaps at the exact bridge or road join stay traversable.
		var cuts: Array[Vector2] = []
		if i==7:
			cuts.append(Vector2((-4.5-a.y)/(b.y-a.y),(4.5-a.y)/(b.y-a.y)))
		if i==5:
			cuts.append(Vector2((97.0-a.x)/(b.x-a.x),(85.0-a.x)/(b.x-a.x)))
		var spans: Array=[Vector2(0,1)] if cuts.is_empty() else [
			Vector2(0,minf(cuts[0].x,cuts[0].y)),Vector2(maxf(cuts[0].x,cuts[0].y),1)]
		for span in spans:
			if span.y-span.x>.002:
				var p:=at.lerp(bt,span.x)
				var q:=at.lerp(bt,span.y)
				var previous:=plan[posmod(i-1,plan.size())]
				var following:=plan[(i+2)%plan.size()]
				var normal:Vector3=(bt-at).normalized().cross(Vector3.UP)
				var cut_start:bool=span.x>.001
				var cut_end:bool=span.y<.999
				var p_miter:=normal if cut_start else _rim_corner(Vector3(previous.x*side,DECK_Y,previous.y),at,bt)
				var q_miter:=normal if cut_end else _rim_corner(at,bt,Vector3(following.x*side,DECK_Y,following.y))
				_rim_span(rim,p+Vector3.UP*.01,q+Vector3.UP*.01,p_miter*.56,q_miter*.56,1.12,cut_start,cut_end,rim_body)
				_rim_span(rim_light,p+Vector3.UP*1.10,q+Vector3.UP*1.10,p_miter*.045,q_miter*.045,.09,cut_start,cut_end)
		# Full underslung perimeter, following the actual chamfered hull.
		var low_a:=am.lerp(ab,.72)
		var low_b:=bm.lerp(bb,.72)
		_beam(n,"RainbowHullBand",low_a,low_b,.20,"light")
		var band:=n.get_child(n.get_child_count()-1) as MeshInstance3D
		if is_instance_valid(band):
			band.hide()
			_rainbow_perimeter.append(band)
			_add_party_far_trim(n,band.position,Vector3(12,(low_b-low_a).length(),12),band.basis,.20,.38)
		# The small raised quarters-side infill is intentionally absent.
		# Keep the lower recessed rim and the actual quarters building.
	# One welded shell per finish: the rail and light share each miter,
	# while the three intentional transit cuts keep flat end caps.
	_finish(n,"RecessedDeckRim",rim,"rim")
	_finish(n,"WarmRim",rim_light,"light")
	_finish(n,"FlightDeck",deck,"floor",true)
	_finish(n,"ChamferedPlating",plating,"panel",true)
	_finish(n,"ShadowChine",bottom,"keel",true)
	for z: float in [-56,-19,22,59]:
		# Physical housings and core plates share the existing hull collision layer.
		# The decorative luminous exhaust remains non-solid.
		_box(n,"ThrusterHousing",Vector3(side*KEEL_CENTER,2.15,z),Vector3(13,2.7,10),"keel",true)
		_box(n,"ThrusterCore",Vector3(side*KEEL_CENTER,.77,z),Vector3(8.3,.20,6.8),"frame",true)
		# Open tapered bell: the glowing circular throat remains recessed
		# inside the dark nozzle. The same eight finishes drive the easter egg.
		var center:=Vector3(side*KEEL_CENTER,0.0,z)
		_thruster_ring(n,"ThrusterNozzle",center+Vector3.UP*.02,2.18,3.25,1.45,"keel",false,true)
		_thruster_ring(n,"ThrusterLip",center-Vector3.UP*.69,3.26,3.26,.16,"frame",false,true)
		# Echo the old three-band EngineBells on the outside of the current
		# open shell. The existing lip, clear throat and collision stay put.
		_thruster_ring(n,"CyberBellSteel",center+Vector3.UP*.37,2.35,2.68,.48,"panel",false)
		_thruster_ring(n,"CyberBellRail",center+Vector3.UP*.05,2.68,2.91,.16,"frame",false)
		_thruster_ring(n,"CyberBellSignal",center-Vector3.UP*.335,2.91,3.26,.61,"thruster_signal",false)
		var outlet:=_thruster_ring(n,"ThrusterExhaust",center+Vector3.UP*.65,2.05,2.05,.13,"thruster_glow",true)
		var individual := (_colors["thruster_glow"] as StandardMaterial3D).duplicate() as StandardMaterial3D
		outlet.material_override=individual
		_rainbow_exhausts.append(individual)
		# Stylized luminous exhaust, purely decorative and collision-free.
		var plume:=_build_exhaust_plume(n,center,_rainbow_exhausts.size())
		var vapor:=individual.duplicate() as StandardMaterial3D
		vapor.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		vapor.cull_mode=BaseMaterial3D.CULL_DISABLED
		vapor.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		vapor.vertex_color_use_as_albedo=true
		vapor.albedo_color.a=.64
		plume.material_override=vapor
		plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_exhaust_plumes.append(vapor)
		_exhaust_meshes.append(plume)
		_add_party_far_trim(n,center-Vector3.UP*14.0,Vector3(14.0,27.0,14.0),Basis.IDENTITY,4.10,.28)

func _add_party_far_trim(parent:Node3D,at:Vector3,size:Vector3,orientation:Basis,physical_width:float,opacity:float) -> void:
	var accent:=_box(parent,"DistantRainbowTrim",at,size,"light",false,orientation)
	var mat:=ShaderMaterial.new()
	mat.shader=DISTANT_TRIM_SHADER
	mat.set_shader_parameter(&"strip_axis",Vector3.UP)
	mat.set_shader_parameter(&"proxy_width",size.x)
	mat.set_shader_parameter(&"physical_width",physical_width)
	mat.set_shader_parameter(&"glow_opacity",opacity)
	accent.material_override=mat
	accent.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	accent.extra_cull_margin=PARTY_BEAM_CULL_MARGIN
	accent.hide()
	_party_far_trim.append(accent)

func _build_exhaust_plume(parent:Node3D,center:Vector3,seed_index:int) -> MeshInstance3D:
	# A tapered cyber-style stream with restrained asymmetry. Keep the
	# long soft-faded silhouette, but avoid the oversized bulbous lobes.
	var rng:=RandomNumberGenerator.new()
	rng.seed=8123+seed_index*103
	var rows:Array[PackedVector3Array]=[]
	for i in 10:
		var u:=float(i)/9.0
		var radius:=lerpf(2.0,.32,u)*(1.0+.12*sin(u*TAU*2.6)*sin(PI*u)+rng.randf_range(-.06,.06)*u)
		var drift:=Vector3(rng.randf_range(-.48,.48)*u,EXHAUST_ROOT_Y-u*14.0,rng.randf_range(-.48,.48)*u)
		var ring:=PackedVector3Array()
		for j in 12:
			var angle:=float(j)*TAU/12.0
			var edge:=radius*lerpf(1.0,rng.randf_range(.88,1.12),u)
			ring.append(drift+Vector3(cos(angle)*edge,0,sin(angle)*edge))
		rows.append(ring)
	var surface:=_surface()
	for i in range(rows.size()-1):
		for j in 12:
			var k:=(j+1)%12
			# Recover the older exhaust's soft tip rather than a uniformly
			# translucent silhouette. Neutral vertex tint preserves all
			# current day/night and music-show material colors.
			for point:Vector3 in [rows[i][j],rows[i][k],rows[i+1][k],rows[i][j],rows[i+1][k],rows[i+1][j]]:
				var axial:=clampf((EXHAUST_ROOT_Y-point.y)/14.0,0.0,1.0)
				surface.set_color(Color(1,1,1,1.0-smoothstep(.20,1.0,axial)))
				surface.add_vertex(point)
	surface.generate_normals()
	var mesh:=MeshInstance3D.new()
	mesh.name="ThrusterPlume"
	mesh.mesh=surface.commit()
	parent.add_child(mesh,true)
	mesh.position=center
	mesh.set_meta(&"exhaust_center_y",center.y)
	return mesh

func _build_party_beams() -> void:
	var n:=_parent("RadioPartyLighting")
	var searchlight_housing:=_searchlight_housing()
	# Share one hull of the actual machined head. The older tapered proxy
	# reached into the clear walking space alongside the deck fixtures.
	var searchlight_contact:=searchlight_housing.create_convex_shape(true,false)
	var searchlight_yoke:=_searchlight_yoke()
	var searchlight_detail:=_searchlight_detail()
	# Broaden the eight hull pools and add four bridge/bowl pools to
	# fill the gap between keels without changing ordinary scene lighting.
	for x:float in [-91.0,0.0,91.0]:
		for z:float in [-81.0,-27.0,27.0,81.0]:
			var spot:=SpotLight3D.new()
			spot.name="PartyGroundSpot"
			spot.position=Vector3(x,18.6 if is_zero_approx(x) else -1.0,z)
			spot.rotation.x=-PI*.5
			spot.spot_range=260.0
			spot.spot_angle=78.0
			spot.spot_attenuation=.75
			spot.light_energy=7.0
			spot.shadow_enabled=false
			n.add_child(spot,true)
			spot.hide()
			_party_spots.append(spot)
		if is_zero_approx(x):
			continue
		# Eleven sky beams in total, distributed along the underslung outer
		# hull edges. Keep the bright origin on the carrier as they sweep.
		var count:=6 if x>0.0 else 5
		for i in count:
			var origin:=Vector3(signf(x)*113.0,DECK_Y+1.20,lerpf(-82.0,74.0,float(i)/float(count-1)))
			# The starboard gallery return widens toward the bow here.
			# Keep the entire swept optical housing and its fixed plinth
			# outside the diagonal glass, yet inside the flat deck edge.
			if x>0.0 and i==4:
				origin.x=114.3
			var beam:=_thruster_ring(n,"PartySkyBeam",origin+Vector3.UP*PARTY_BEAM_HEIGHT*.5,75.0,.85,PARTY_BEAM_HEIGHT,"thruster_glow",false)
			var material:=ShaderMaterial.new()
			material.shader=PARTY_BEAM_SHADER
			material.set_shader_parameter(&"beam_length",PARTY_BEAM_HEIGHT)
			beam.extra_cull_margin=PARTY_BEAM_CULL_MARGIN
			beam.material_override=material
			beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam.hide()
			# Model the actual fixed mount and moving optical head, not just the light cone.
			_box(n,"SearchlightMount",origin-Vector3.UP*.90,Vector3(2.5,.60,2.5),"keel",true)
			var yoke:=MeshInstance3D.new()
			yoke.name="SearchlightYawYoke"
			yoke.mesh=searchlight_yoke
			n.add_child(yoke,true)
			yoke.position=origin
			_party_beam_yokes.append(yoke)
			var head:=MeshInstance3D.new()
			head.name="SearchlightHead"
			head.mesh=searchlight_housing
			head.position=origin
			n.add_child(head,true)
			var optics:=MeshInstance3D.new()
			optics.name="RecessedLensEtching"
			optics.mesh=searchlight_detail
			optics.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			head.add_child(optics)
			# Keep the actual convex housing attached to the articulated
			# node so its contact follows the same parked and active poses.
			var solid:=_body(head,"SearchlightHeadBody")
			var shape:=CollisionShape3D.new()
			shape.shape=searchlight_contact
			solid.add_child(shape)
			_party_beam_heads.append(head)
			_party_beam_origins.append(origin)
			_party_beams.append(beam)
	# The ball and telescoping pedestal are solid when fully deployed.
	# Keep their parked and moving states clear of the walking surface.
	_party_ball=MeshInstance3D.new()
	_party_ball.name="PartyMirrorBall"
	_party_ball.mesh=PARTY_GLOBE_MESH.build(PARTY_BALL_RADIUS)
	_party_ball.custom_aabb=AABB(Vector3.ONE*(-PARTY_BALL_RADIUS-13.0),Vector3.ONE*(PARTY_BALL_RADIUS+13.0)*2.0)
	var mirror:=ShaderMaterial.new()
	mirror.shader=PARTY_BALL_SHADER
	mirror.set_shader_parameter(&"landmark_deployed",0.0)
	mirror.set_shader_parameter(&"folding_tiles",true)
	mirror.set_shader_parameter(&"shell_radius",PARTY_BALL_RADIUS)
	mirror.set_shader_parameter(&"packed_panel_scale",minf(1.0,PARTY_GLOBE_MESH.PACKED_REFERENCE_RADIUS/PARTY_BALL_RADIUS))
	mirror.set_shader_parameter(&"unfold",0.0)
	_party_ball.material_override=mirror
	_party_ball.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_party_ball.extra_cull_margin=PARTY_BEAM_CULL_MARGIN
	n.add_child(_party_ball)
	_party_ball.position=Vector3(0.0,PARTY_GLOBE_PARKED_Y,0.0)
	_party_ball.hide()
	_party_ball_solid=_body(n,"PartyMirrorBallBody")
	var globe_collision:=CollisionShape3D.new()
	# The closed mesh is faceted and docked below the ideal sphere datum.
	# A single convex hull bridges its tiny decorative seams without
	# creating hundreds of independent physics bodies.
	# Preserve the actual authored extrema. Mesh's optional clean pass
	# simplifies the point set before the physics backend constructs its hull.
	var globe_vertices:PackedVector3Array=_party_ball.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var unique:Dictionary={}
	var points:=PackedVector3Array()
	for vertex:Vector3 in globe_vertices:
		if not unique.has(vertex):
			unique[vertex]=true
			points.append(vertex)
	var globe_hull:=ConvexPolygonShape3D.new()
	globe_hull.points=points
	globe_collision.shape=globe_hull
	_party_ball_solid.add_child(globe_collision)
	_party_ball_solid.collision_layer=0
	# Visible support spans from the bowl floor to the infield datum.
	_party_pedestal_base=_thruster_ring(n,"PartyBallWellSupport",Vector3(0,TRACK_Y-.52-2.825,0),2.5,3.2,5.65,"frame",true)
	_party_pedestal_base.hide()
	# The fixed support is visible from inside the open well. Match its
	# tapered mesh exactly rather than obstructing the entire hatch.
	_party_pedestal_base_solid=_body(n,"PartyBallWellSupportBody")
	_party_pedestal_base_solid.position=_party_pedestal_base.position
	var support_collision:=CollisionShape3D.new()
	support_collision.shape=_party_pedestal_base.mesh.create_convex_shape()
	_party_pedestal_base_solid.add_child(support_collision)
	_party_pedestal_base_solid.collision_layer=0
	_party_pedestal_solid=_body(n,"PartyBallPedestalBody")
	var datum:=TRACK_Y-.52
	var stage:=_party_pole_stage_length()
	for i in PARTY_POLE_STAGES:
		var radius:=lerpf(PARTY_POLE_OUTER_RADIUS,PARTY_POLE_INNER_RADIUS,float(i)/float(PARTY_POLE_STAGES-1))
		var sleeve:=_thruster_ring(n,"PartyPoleSleeve%02d"%i,Vector3(0,datum,0),radius,radius,1.0,"frame" if i%2==0 else "keel",true)
		sleeve.hide()
		_party_pole_sleeves.append(sleeve)
		var collar:=_thruster_ring(n,"PartyPoleCollar%02d"%i,Vector3(0,datum,0),radius+.075,radius+.075,.28,"rim",true)
		collar.hide()
		_party_pole_collars.append(collar)
		var overlap:=PARTY_POLE_OVERLAP if i>0 else 0.0
		var support:=CollisionShape3D.new()
		var cylinder:=CylinderShape3D.new()
		cylinder.radius=radius
		cylinder.height=stage+overlap
		support.shape=cylinder
		support.position.y=datum+float(i)*stage+(stage-overlap)*.5
		_party_pedestal_solid.add_child(support)
	# Parent the show ornament to a real moving collar of the shared
	# payload lift. A separate node at that height looked disconnected.
	var bloom_collar:=_party_pole_collars[PARTY_BLOOM_COLLAR_STAGE]
	_party_bloom=ShowBloom.new()
	_party_bloom.name="SharedPlatformBloom"
	_party_bloom.mount_radius=bloom_collar.mesh.get_aabb().size.x*.5
	bloom_collar.add_child(_party_bloom)
	_party_bloom.hide()
	_party_pedestal=_party_pole_sleeves[0]
	_party_pedestal_solid.collision_layer=0
	for i in 12:
		var spot:=SpotLight3D.new()
		spot.name="MirrorBallReflection"
		spot.spot_range=260.0
		spot.spot_angle=6.0
		spot.spot_attenuation=.6
		spot.light_energy=0.0
		spot.shadow_enabled=false
		n.add_child(spot,true)
		spot.hide()
		_party_reflections.append(spot)

func _update_party_ball(earth_requested:bool,delta:float,chopper_requested:=false) -> void:
	var dt:=clampf(delta,0.0,.1)
	var wanted:=PartyPayload.EARTH if earth_requested else (PartyPayload.CHOPPER if chopper_requested else PartyPayload.NONE)
	if is_zero_approx(_party_ball_rise) and (wanted!=PartyPayload.NONE or is_zero_approx(_party_hatch_open)):
		# Swap fully parked payloads without closing and reopening the roof.
		_party_payload=wanted
	var enabled:=wanted!=PartyPayload.NONE and wanted==_party_payload
	# Open the two deck leaves first. On shutdown, retract the ball
	# completely before the leaves close over the shallow recessed bay.
	if enabled:
		_party_hatch_open=move_toward(_party_hatch_open,1.0,dt/PARTY_DOME_TRANSITION_SECONDS)
		if is_equal_approx(_party_hatch_open,1.0):
			_party_ball_rise=move_toward(_party_ball_rise,1.0,dt/PARTY_GLOBE_DEPLOY_SECONDS)
	else:
		_party_ball_rise=move_toward(_party_ball_rise,0.0,dt/PARTY_GLOBE_RETURN_SECONDS)
		if is_zero_approx(_party_ball_rise) and wanted==PartyPayload.NONE:
			_party_hatch_open=move_toward(_party_hatch_open,0.0,dt/PARTY_DOME_TRANSITION_SECONDS)
	var opening:=smoothstep(0.0,1.0,_party_hatch_open)
	_update_track_dome(opening)
	if opening!=_last_hatch_pose:
		_last_hatch_pose=opening
		for i in _party_hatch_panels.size():
			var sign_x:float=-1.0 if i==0 else 1.0
			var slide:=Vector3(sign_x*PARTY_HATCH_RADIUS*1.15*opening,-.40*opening,0)
			_party_hatch_panels[i].position=slide
			_party_hatch_bodies[i].position=slide
			# The physical well floor and side wall remain solid while open.
			_party_hatch_bodies[i].collision_layer=1 if is_zero_approx(_party_hatch_open) else 0
	# Finish lifting the packed plates before they fan out. On shutdown
	# exactly the same path is reversed before the hatch can close.
	var lift:=smoothstep(0.0,.46,_party_ball_rise)
	var unfolding:=clampf((_party_ball_rise-.46)/.54,0.0,1.0)
	var spread:=_party_globe_spread(unfolding)
	_party_ball_unfold=unfolding
	if _party_payload==PartyPayload.CHOPPER:
		_update_kickstart_chopper(lift,unfolding,dt)
		return
	if is_instance_valid(_kickstart_chopper) and _kickstart_chopper.visible:
		_kickstart_chopper.hide()
		_kickstart_chopper.tick(0.0,0.0)
	var height:=lerpf(PARTY_GLOBE_PARKED_Y,PARTY_GLOBE_STACK_UP_Y,lift)+(PARTY_GLOBE_RAISED_Y-PARTY_GLOBE_STACK_UP_Y)*spread
	var nominal_half_height:=lerpf(PARTY_GLOBE_MESH.STACK_HALF_HEIGHT,PARTY_BALL_RADIUS,spread)
	# Calculate the docked center once. Preserve the original supporting
	# envelope, while avoiding two position writes on every settled tick.
	_party_ball_low_y=height-nominal_half_height
	var docked_height:=height-PARTY_GLOBE_DOCK_INSET*spread
	if not is_equal_approx(_party_ball.position.y,docked_height):
		_party_ball.position.y=docked_height
	_party_ball_high_y=docked_height+nominal_half_height
	var turn_gain:=smoothstep(.85,1.0,unfolding)
	var rotation_y:=0.0 if is_zero_approx(_party_ball_rise) else fposmod(_party_ball.rotation.y+dt*.17*turn_gain,TAU)
	if _party_ball.rotation.y!=rotation_y:
		_party_ball.rotation.y=rotation_y
	var mirror:=_party_ball.material_override as ShaderMaterial
	if _party_ball_rise>0.0:
		mirror.set_shader_parameter(&"palette_phase",_rainbow_phase)
	if unfolding!=_last_globe_unfold:
		_last_globe_unfold=unfolding
		mirror.set_shader_parameter(&"unfold",unfolding)
		mirror.set_shader_parameter(&"landmark_deployed",turn_gain)
	var globe_visible:=_party_hatch_open>=.999 and _party_ball_high_y>TRACK_Y-.52
	if _party_ball.visible!=globe_visible:
		_party_ball.visible=globe_visible
	_sync_party_base_visibility()
	_update_party_pole(maxf(0.0,_party_ball_low_y-(TRACK_Y-.52)))
	# Only enable the two matching stationary shapes once fully raised.
	# During retraction, leave no moving collision crossing the infield.
	var deployed:=_party_ball_unfold>=1.0
	if deployed and not _party_ball_solid.transform.is_equal_approx(_party_ball.transform):
		_party_ball_solid.transform=_party_ball.transform
	var collision:=1 if deployed else 0
	if _party_ball_solid.collision_layer!=collision:
		_party_ball_solid.collision_layer=collision
	if _party_pedestal_solid.collision_layer!=collision:
		_party_pedestal_solid.collision_layer=collision
	var reflection_energy:=12.0*smoothstep(.55,1.0,_party_ball_rise)*smoothstep(0.0,1.0,_party_strength) if _party_local_lighting() else 0.0
	for i in _party_reflections.size():
		var lamp:=_party_reflections[i]
		if reflection_energy<=.001:
			if lamp.visible:
				lamp.hide()
			if lamp.light_energy!=0.0:
				lamp.light_energy=0.0
			continue
		var angle:=_party_ball.rotation.y+TAU*float(i)/float(_party_reflections.size())
		var radial:=Vector3(cos(angle),0,sin(angle))
		var source_dir:Vector3=(radial*.83+Vector3.DOWN*.52).normalized()
		var direction:Vector3=(radial*(.45+.12*sin(angle*2.0))+Vector3.DOWN*.90).normalized()
		var reflection_radius:=lerpf(PARTY_GLOBE_MESH.STACK_HALF_HEIGHT,PARTY_REFLECTION_RADIUS,spread)
		lamp.position=Vector3(_party_ball.position.x,_party_ball_low_y+reflection_radius,_party_ball.position.z)+source_dir*(reflection_radius+.05)
		lamp.basis=Basis(Quaternion(Vector3.FORWARD,direction))
		lamp.light_color=_party_tint(_rainbow_phase+float(i)/6.0,.68)
		if lamp.light_energy!=reflection_energy:
			lamp.light_energy=reflection_energy
		if not lamp.visible:
			lamp.show()

func _update_kickstart_chopper(lift:float,unfolding:float,dt:float) -> void:
	if not is_instance_valid(_kickstart_chopper):
		_kickstart_chopper=KickstartChopper.new()
		_kickstart_chopper.name="KickstartChopperShow"
		_party_ball.get_parent().add_child(_kickstart_chopper)
		_kickstart_chopper.build()
		_kickstart_chopper.set_party_view_distance(_party_view_far)
	_party_ball.hide()
	_party_ball_solid.collision_layer=0
	for lamp in _party_reflections:
		if lamp.visible:
			lamp.hide()
			lamp.light_energy=0.0
	var datum:=TRACK_Y-.52
	var mast_top:=TRACK_Y+PARTY_GLOBE_CLEARANCE
	var dock:float=mast_top+_kickstart_chopper.MOUNT_EXTENSION_METERS
	var parked:float=datum-_kickstart_chopper.packed_top-.12
	var packed_at_top:float=dock-_kickstart_chopper.packed_bottom
	var y:=lerpf(parked,packed_at_top,lift)
	if unfolding>0.0:
		y=lerpf(packed_at_top,dock,smoothstep(0.0,1.0,unfolding))
	_kickstart_chopper.position.y=y
	_kickstart_chopper.visible=_party_hatch_open>=.999 and y+_kickstart_chopper.packed_top>datum
	_kickstart_chopper.tick(unfolding,dt)
	_sync_party_base_visibility()
	_update_party_pole((mast_top-datum)*lift)
	_party_pedestal_solid.collision_layer=1 if _kickstart_chopper.show_locked else 0

func _sync_party_base_visibility() -> void:
	var shown:=_party_hatch_open>0.0
	if _party_pedestal_base.visible!=shown:
		_party_pedestal_base.visible=shown
	var layer:=1 if shown else 0
	if _party_pedestal_base_solid.collision_layer!=layer:
		_party_pedestal_base_solid.collision_layer=layer

static func _party_globe_spread(unfolding:float) -> float:
	# Mostly follow the earliest plate to clear the roof; retain a small
	# full-span component so the center lowers as soon as folding resumes.
	return lerpf(smoothstep(0.0,1.0,minf(1.0,unfolding/.77)),smoothstep(0.0,1.0,unfolding),.05)

func _party_tint(hue:float,saturation:float=1.0) -> Color:
	# Move between six distinct hues, one step per beat. Keep the
	# transitions continuous and avoid modulating brightness or alpha.
	var step:=fposmod(hue,1.0)*6.0
	var first:=floorf(step)
	var blend:=smoothstep(0.0,1.0,step-first)
	return Color.from_hsv(first/6.0,saturation,1.0).lerp(Color.from_hsv(fposmod(first+1.0,6.0)/6.0,saturation,1.0),blend).lerp(Color("#ff2424"),smoothstep(0.0,1.0,_kickstart_red_mix))

func _party_pole_stage_length() -> float:
	return (PARTY_GLOBE_RAISED_Y-PARTY_BALL_RADIUS-(TRACK_Y-.52))/float(PARTY_POLE_STAGES)

func _update_party_pole(height:float) -> void:
	# A settled pole needs no further mesh transforms until the next move.
	if is_equal_approx(height,_party_pole_height):
		return
	_party_pole_height=height
	var datum:=TRACK_Y-.52
	var stage:=_party_pole_stage_length()
	for i in _party_pole_sleeves.size():
		var raise:=clampf(height-float(i)*stage,0.0,stage)
		var overlap:=PARTY_POLE_OVERLAP if i>0 else 0.0
		var lower:=datum+float(i)*stage-overlap
		var sleeve:=_party_pole_sleeves[i]
		var collar:=_party_pole_collars[i]
		sleeve.visible=raise>.025
		sleeve.scale.y=maxf(.025,raise+overlap)
		sleeve.position.y=lower+sleeve.scale.y*.5
		collar.visible=sleeve.visible
		collar.position.y=datum+float(i)*stage+raise-.14

func set_party_observer_distance(distance:float) -> void:
	_party_observer_distance=distance

func _party_local_lighting() -> bool:
	return _party_observer_distance<0.0 or _party_view_far<=0.0 or _party_observer_distance<_party_view_far+PARTY_LIGHT_RANGE_MARGIN

func set_party_view_distance(clip:float) -> void:
	if is_equal_approx(clip,_party_view_far):
		return
	_party_view_far=clip
	if is_instance_valid(_kickstart_chopper):
		_kickstart_chopper.set_party_view_distance(clip)
	(_party_ball.material_override as ShaderMaterial).set_shader_parameter(&"ball_view_far",clip)
	for beam in _party_beams:
		(beam.material_override as ShaderMaterial).set_shader_parameter(&"beam_view_far",clip)
	for accent in _party_far_trim:
		(accent.material_override as ShaderMaterial).set_shader_parameter(&"clip_far",clip)

# Meridian's permanent searchlight: a sealed optics pod with a recessed
# glass face and a visible pivot cradle. Build once and reuse for every head.
# A raised optical pattern, separate from the unchanged swept housing.
# Batch all eleven lamps from the same small mesh.
func _searchlight_detail() -> ArrayMesh:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for radius: float in [.25,.46,.66]:
		var ring:=TorusMesh.new()
		ring.inner_radius=radius-.014
		ring.outer_radius=radius+.014
		ring.rings=24
		ring.ring_segments=5
		_searchlight_part(surface,ring,Transform3D(Basis.from_scale(Vector3(1,.34,1)),Vector3(0,.570,0)),Color("#99c4c6"))
	var slot:=BoxMesh.new()
	slot.size=Vector3(.12,.018,.035)
	for i in 8:
		var angle:=float(i)*TAU/8.0
		var location:=Vector3(cos(angle)*.70,.569,sin(angle)*.70)
		_searchlight_part(surface,slot,Transform3D(Basis(Vector3.UP,-angle),location),Color("#d6b7a0"))
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.roughness=.38
	material.metallic=.24
	surface.set_material(material)
	return surface.commit()

func _searchlight_housing() -> ArrayMesh:
	var shell:=SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var barrel:=CylinderMesh.new()
	barrel.top_radius=.92
	barrel.bottom_radius=1.07
	barrel.height=1.08
	barrel.radial_segments=24
	barrel.rings=1
	_searchlight_part(shell,barrel,Transform3D(Basis.IDENTITY,Vector3(0,-.085,0)),Color("#46515b"))
	var rim:=TorusMesh.new()
	rim.inner_radius=.73
	rim.outer_radius=1.10
	rim.rings=24
	rim.ring_segments=8
	_searchlight_part(shell,rim,Transform3D(Basis.from_scale(Vector3(1,.53,1)),Vector3(0,.523,0)),Color("#81909b"))
	var bumper:=CylinderMesh.new()
	bumper.top_radius=1.075
	bumper.bottom_radius=1.11
	bumper.height=.18
	bumper.radial_segments=24
	bumper.rings=1
	_searchlight_part(shell,bumper,Transform3D(Basis.IDENTITY,Vector3(0,-.535,0)),Color("#687580"))
	var iris:=CylinderMesh.new()
	iris.top_radius=.798
	iris.bottom_radius=.88
	iris.height=.07
	iris.radial_segments=24
	iris.rings=1
	_searchlight_part(shell,iris,Transform3D(Basis.IDENTITY,Vector3(0,.482,0)),Color("#25343d"))
	# A through axle remains on the pivot line while the pod pitches.
	var axle:=CylinderMesh.new()
	axle.top_radius=.162
	axle.bottom_radius=.162
	axle.height=2.42
	axle.radial_segments=12
	axle.rings=1
	_searchlight_part(shell,axle,Transform3D(Basis(Vector3.FORWARD,PI*.5),Vector3.ZERO),Color("#bfac90"))
	var paint:=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.roughness=.5
	paint.metallic=.18
	shell.set_material(paint)
	var out:=shell.commit()
	var glass:=SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var optic:=CylinderMesh.new()
	optic.top_radius=.72
	optic.bottom_radius=.76
	optic.height=.066
	optic.radial_segments=24
	optic.rings=1
	_searchlight_part(glass,optic,Transform3D(Basis.IDENTITY,Vector3(0,.534,0)),Color.WHITE)
	var lens:=StandardMaterial3D.new()
	lens.albedo_color=Color("#759ba7")
	lens.roughness=.23
	# A faint readable glass tint, not a light source or a party state change.
	lens.emission_enabled=true
	lens.emission=Color("#43616b")
	lens.emission_energy_multiplier=.32
	glass.set_material(lens)
	return glass.commit(out)

# The base stays put, the fork turns on its round foot, and the optical
# pod tilts about the pin between the two conspicuous bearing caps.
func _searchlight_yoke() -> ArrayMesh:
	var shell:=SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foot:=CylinderMesh.new()
	foot.top_radius=.69
	foot.bottom_radius=.78
	foot.height=.17
	foot.radial_segments=20
	foot.rings=1
	_searchlight_part(shell,foot,Transform3D(Basis.IDENTITY,Vector3(0,-.555,0)),Color("#87959d"))
	var crossbar:=BoxMesh.new()
	crossbar.size=Vector3(2.42,.19,.39)
	_searchlight_part(shell,crossbar,Transform3D(Basis.IDENTITY,Vector3(0,-.445,0)),Color("#746550"))
	var cheek:=BoxMesh.new()
	cheek.size=Vector3(.18,.48,.40)
	var bearing:=CylinderMesh.new()
	bearing.top_radius=.255
	bearing.bottom_radius=.255
	bearing.height=.16
	bearing.radial_segments=16
	bearing.rings=1
	var cap:=CylinderMesh.new()
	cap.top_radius=.128
	cap.bottom_radius=.128
	cap.height=.048
	cap.radial_segments=8
	cap.rings=1
	var hinge_axis:=Basis(Vector3.FORWARD,PI*.5)
	for side:float in [-1.0,1.0]:
		_searchlight_part(shell,cheek,Transform3D(Basis(Vector3.FORWARD,-side*.22),Vector3(side*1.20,-.23,0)),Color("#a38764"))
		_searchlight_part(shell,bearing,Transform3D(hinge_axis,Vector3(side*1.26,0,0)),Color("#a38764"))
		_searchlight_part(shell,cap,Transform3D(hinge_axis,Vector3(side*1.37,0,0)),Color("#ccd0cf"))
	var paint:=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.roughness=.46
	paint.metallic=.15
	shell.set_material(paint)
	return shell.commit()

func _searchlight_part(build:SurfaceTool, part:PrimitiveMesh, pose:Transform3D, tint:Color) -> void:
	var arrays:=part.get_mesh_arrays()
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var normal_basis:=pose.basis.inverse().transposed()
	for i:int in indices:
		build.set_color(tint)
		build.set_normal((normal_basis*normals[i]).normalized())
		build.add_vertex(pose*vertices[i])

func _update_party_beam_pose(index:int) -> void:
	var beam:=_party_beams[index]
	var origin:=_party_beam_origins[index]
	# Distinct smooth paths give each light a different sweep.
	var phase:=float(index)*2.399963
	var speed:=1.08+float(index%5)*.13
	var angle:=_party_sweep*speed+phase
	var direction:=Vector3(signf(origin.x)*(.49+.26*sin(angle)+.11*sin(angle*1.73+phase)),1.0,.43*cos(angle*.83+phase)+.13*sin(angle*1.31)).normalized()
	beam.basis=Basis(Quaternion(Vector3.UP,direction))
	beam.position=origin+direction*PARTY_BEAM_HEIGHT*.5
	# Solve azimuth and elevation separately: both fork bearings stay on
	# the pod's transverse pin, and its optical axis still follows the beam.
	var yaw:=atan2(direction.x,direction.z)
	var pitch:=atan2(Vector2(direction.x,direction.z).length(),direction.y)
	var yoke_basis:=Basis(Vector3.UP,yaw)
	_party_beam_yokes[index].basis=yoke_basis
	_party_beam_heads[index].basis=yoke_basis*Basis(Vector3.RIGHT,pitch)

func _thruster_ring(parent: Node3D,label: String,at: Vector3,top: float,bottom: float,height: float,finish: String,capped: bool,solid:=false) -> MeshInstance3D:
	var shape:=CylinderMesh.new()
	shape.top_radius=top
	shape.bottom_radius=bottom
	shape.height=height
	shape.radial_segments=24
	shape.rings=1
	shape.cap_top=capped
	shape.cap_bottom=capped
	var mesh:=MeshInstance3D.new()
	mesh.name=label
	mesh.mesh=shape
	mesh.material_override=_colors[finish]
	parent.add_child(mesh,true)
	mesh.position=at
	if solid:
		# Use the open rendered shell, not a capped cylinder or convex
		# approximation that would block the visible hollow throat.
		var body:=_body(parent,label+"Body")
		body.position=at
		var collision:=CollisionShape3D.new()
		var shell:=shape.create_trimesh_shape()
		shell.backface_collision=true
		collision.shape=shell
		body.add_child(collision)
	return mesh

# Derive the clear pane's two ends from the bow shoulders so adjoining
# walls reuse the same slanted plan instead of rounding past the edge.
static func _bow_shoulder_profile(edge: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(91+edge*23.7,17.60,54),Vector3(91+edge*13.1,17.60,91)])

const BOW_GLAZING_NEAR_T := .75/37.0
const BOW_GLAZING_FAR_T := 27.25/37.0

func _port_arrival() -> void:
	# Independent lower-deck access, with no changes to the skybridge.
	# The same physical deck edge and asphalt finish as starboard.
	var n:=_parent("PortArrival")
	var foot:=PORT_RAMP_FOOT-Vector3.UP*arrival_drop
	var high:=PORT_RAMP_THRESHOLD
	var midpoint:=(foot+high)*.5
	var low:=foot-midpoint
	var top:=high-midpoint
	var road:=_surface()
	_quad(road,low+Vector3.LEFT*5.5,top+Vector3.LEFT*5.5,
		top+Vector3.RIGHT*5.5,low+Vector3.RIGHT*5.5)
	_finish(n,"PortSlopingArrivalLane",road,"road",true)
	(n.get_node("PortSlopingArrivalLane") as MeshInstance3D).position=midpoint
	(n.get_node("PortSlopingArrivalLaneBody") as StaticBody3D).position=midpoint
	var underside:=_surface()
	var a:=low+Vector3.LEFT*5.5
	var b:=low+Vector3.RIGHT*5.5
	var c:=top+Vector3.RIGHT*5.5
	var d:=top+Vector3.LEFT*5.5
	var inset:=Vector3.DOWN*.30
	_quad(underside,a+inset,b+inset,c+inset,d+inset)
	_quad(underside,a,a+inset,d+inset,d)
	_quad(underside,b,c,c+inset,b+inset)
	_quad(underside,a,b,b+inset,a+inset)
	_quad(underside,c,d,d+inset,c+inset)
	_finish(n,"PortArrivalRampSoffit",underside,"rim")
	var port_shell:=n.get_node("PortArrivalRampSoffit") as MeshInstance3D
	port_shell.position=midpoint
	port_shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_merge_shell_collision(n,"PortSlopingArrivalLane",n.get_node("PortSlopingArrivalLane") as MeshInstance3D,port_shell)
	for index in range(1,10):
		var at:=foot.lerp(high,float(index)/10.0)+Vector3.UP*.023
		_box(n,"PortRoadCentreDash",at,Vector3(.14,.035,1.9),"paint",false,
			Basis(Vector3.RIGHT,atan2(DECK_Y-foot.y,70.0)))
	for side:float in [-1.0,1.0]:
		var offset:=Vector3(side*5.52,.56,0)
		_beam(n,"PortRoadGuard",foot+offset,high+offset,.83,"rim",true)
		_beam(n,"PortRoadEdgeLight",foot+offset+Vector3.UP*.44,high+offset+Vector3.UP*.44,.08,"light")
		# Short returns meet the hull rim at its actual cut endpoints.
		var guard_end:=high+Vector3(side*6.0,.56,-.01)
		var lens_start:=high+offset+Vector3.UP*.44
		var lens_end:=high+Vector3(side*6.0,1.145,-.01)
		_beam(n,"PortRoadGuardJoin",high+offset,guard_end,.44,"rim",true)
		_beam(n,"PortRoadEdgeLightJoin",lens_start,lens_end,.075,"light")
		_arrival_lens_mount(n,"PortArrivalLensJunctionMount",side,(high+offset).lerp(guard_end,.5),lens_start.lerp(lens_end,.5))

# The slim return lamps follow the two existing end faces, leaving their
# bends higher than the short connector rails. Tie each bend down into
# the rail under its midpoint without widening the usable ramp.
func _arrival_lens_mount(parent:Node3D,label_:String,side:float,rail_mid:Vector3,lens_mid:Vector3) -> void:
	var bottom := rail_mid.y+.08
	var top := lens_mid.y
	_box(parent,label_+("Left" if side<0.0 else "Right"),
		Vector3(lens_mid.x,(bottom+top)*.5,lens_mid.z),Vector3(.13,top-bottom,.13),"frame",true)

func _arrival() -> void:
	var foot := dry_ramp_foot()
	var n:=_parent("StarboardArrival")
	var road:=_surface()
	# Preserve the corrected winding. Center local metres for the traction shader,
	# moving both render and collision nodes by exactly the same offset.
	var midpoint := (foot+ARRIVAL_THRESHOLD)*.5
	var low := foot-midpoint
	var high := ARRIVAL_THRESHOLD-midpoint
	_quad(road,low+Vector3.LEFT*5.5,high+Vector3.LEFT*5.5,
		high+Vector3.RIGHT*5.5,low+Vector3.RIGHT*5.5)
	_finish(n,"SlopingArrivalLane",road,"road",true)
	(n.get_node("SlopingArrivalLane") as MeshInstance3D).position=midpoint
	(n.get_node("SlopingArrivalLaneBody") as StaticBody3D).position=midpoint
	# Close the steel section without altering the traction surface or its
	# solid. The side faces terminate on the exact paved foot and threshold;
	# their lower edges weld to the matching roadway soffit.
	var soffit:=_surface()
	var lower:=low-Vector3.UP*.30
	var upper:=high-Vector3.UP*.30
	var low_left:=low+Vector3.LEFT*5.5
	var low_right:=low+Vector3.RIGHT*5.5
	var high_left:=high+Vector3.LEFT*5.5
	var high_right:=high+Vector3.RIGHT*5.5
	var lower_left:=lower+Vector3.LEFT*5.5
	var lower_right:=lower+Vector3.RIGHT*5.5
	var upper_left:=upper+Vector3.LEFT*5.5
	var upper_right:=upper+Vector3.RIGHT*5.5
	_quad(soffit,lower_left,lower_right,upper_right,upper_left)
	_quad(soffit,low_left,lower_left,upper_left,high_left)
	_quad(soffit,low_right,high_right,upper_right,lower_right)
	# Fold the steel down at the two flush joins, never above their deck.
	_quad(soffit,low_left,low_right,lower_right,lower_left)
	_quad(soffit,high_right,high_left,upper_left,upper_right)
	_finish(n,"ArrivalRampSoffit",soffit,"rim")
	var shell := n.get_node("ArrivalRampSoffit") as MeshInstance3D
	shell.position=midpoint
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_merge_shell_collision(n,"SlopingArrivalLane",n.get_node("SlopingArrivalLane") as MeshInstance3D,shell)
	for i in range(1,14):
		var t:=float(i)/14.
		var a:=foot.lerp(ARRIVAL_THRESHOLD,t)+Vector3.UP*.023
		_box(n,"RoadCentreDash",a,Vector3(.14,.035,1.9),"paint",false,
			Basis(Vector3.RIGHT,atan2(DECK_Y-foot.y,55.0)))
	for side: float in [-1,1]:
		# Exposed metal shoulder extends beyond the road guard; its solid
		# surface stays below the lane datum and never crosses the drive path.
		var apron:=_surface()
		var inner:=Vector3(side*5.5,-.08,0)
		var outer:=Vector3(side*6.6,-.08,0)
		if side>0.0:
			_quad(apron,foot+inner,ARRIVAL_THRESHOLD+inner,ARRIVAL_THRESHOLD+outer,foot+outer)
		else:
			_quad(apron,foot+outer,ARRIVAL_THRESHOLD+outer,ARRIVAL_THRESHOLD+inner,foot+inner)
		var shoulder_label := "ArrivalRampMetalShoulderLeft" if side<0.0 else "ArrivalRampMetalShoulderRight"
		_finish(n,shoulder_label,apron,"rim",true)
		# Retain top support while removing the plane that can pinch
		# the walking capsule against Basin terrain below the ramp.
		var shoulder_shape := (n.get_node(shoulder_label+"Body").get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D
		shoulder_shape.backface_collision = false
		var o:=Vector3(side*5.52,.16,0)
		_beam(n,"RoadGuard",foot+o+Vector3.UP*.40,ARRIVAL_THRESHOLD+o+Vector3.UP*.40,.83,"rim",true)
		_beam(n,"RoadEdgeLight",foot+o+Vector3.UP*.84,ARRIVAL_THRESHOLD+o+Vector3.UP*.84,.08,"light")
		# The bow rim ends at x=91±6 and the downhill rail starts
		# at x=91±5.52. Fit a short metal return and luminous bend
		# between their actual end faces, outside the drivable lane.
		var bow_end := Vector3(91.0+side*6.02,DECK_Y+.56,95.99)
		var ramp_end := ARRIVAL_THRESHOLD+o+Vector3.UP*.40
		var guard_end := ramp_end+Vector3(0,-.08,.13)
		_beam(n,"RoadGuardJoin",bow_end,guard_end,.44,"rim",true)
		var bow_lens := Vector3(bow_end.x,DECK_Y+1.145,bow_end.z)
		var ramp_lens := ARRIVAL_THRESHOLD+o+Vector3.UP*.84+Vector3(0,-.024,.035)
		_beam(n,"RoadEdgeLightJoin",bow_lens,ramp_lens,.075,"light")
		_arrival_lens_mount(n,"ArrivalLensJunctionMount",side,bow_end.lerp(guard_end,.5),bow_lens.lerp(ramp_lens,.5))
	# Keep a slim entry arch rather than two full-depth solid walls. The
	# surrounding bow canopy remains the actual overhead weather cover.
	const PORTAL_Z := 89.0
	for x: float in [83.8,98.2]:
		_box(n,"RecessedPortalJamb",Vector3(x,14.10,PORTAL_Z),Vector3(.82,6.20,.92),"panel",true)
		_box(n,"PortalVerticalLight",Vector3(x,14.1,PORTAL_Z+.49),Vector3(.16,4.3,.12),"light")
	var portal_lintel := _box(n,"RecessedPortalLintel",Vector3(91,17.51,PORTAL_Z),Vector3(15.22,.64,.92),"panel",true)
	_mount_blasta_insignia(portal_lintel)
	var roof_a:=Vector3(67,17.85,53)
	var roof_b:=Vector3(115,17.85,53)
	var roof_c:=Vector3(104,17.85,91)
	var roof_d:=Vector3(78,17.85,91)
	_roof_slab(n,"IntegratedBowOverhang","IntegratedBowSoffit",roof_a,roof_b,roof_c,roof_d,"floor")
	# Carry the museum's structural rhythm into the older arrival canopy.
	# The taper follows the actual roof footprint at each station, and the
	# ribs seat against the 24 cm soffit without changing the roof or doorway.
	for z:float in [60.0,70.0,80.0]:
		var half_width:float=lerpf(24.0,13.0,(z-53.0)/38.0)-.42
		_box(n,"BowCanopyCrossbeam",Vector3(91.0,17.44,z),Vector3(half_width*2.0,.34,.38),"frame",true)
		_box(n,"BowCanopyDiffuser",Vector3(91.0,17.234,z),Vector3(half_width*1.35,.072,.15),"light",true)

	# The mullions are infill between the sill and header, not a second
	# full-height layer over the rail faces and roof soffit.
	const BOW_GLASS_TOP:=17.85
	const BOW_GLASS_HEIGHT:=BOW_GLASS_TOP-DECK_Y
	const BOW_GLASS_CENTER:=(BOW_GLASS_TOP+DECK_Y)*.5
	const BOW_FRAME_BOTTOM:=11.37+.73*.5
	const BOW_FRAME_TOP:=17.63-.22*.5
	const BOW_FRAME_HEIGHT:=BOW_FRAME_TOP-BOW_FRAME_BOTTOM
	const BOW_FRAME_Y:=(BOW_FRAME_TOP+BOW_FRAME_BOTTOM)*.5
	for edge: float in [-1,1]:
		var shoulder:=_bow_shoulder_profile(edge)
		var shoulder_start:=shoulder[0]
		var shoulder_end:=shoulder[1]
		# The exposed shoulder extends beyond the roof slab and glazing.
		_beam(n,"BowShoulder",shoulder_start,shoulder_end,.68,"panel",true)
		# Recess both wing runs into the actual underside of the trapezoid
		# instead of suspending the luminous tubes below/beyond it.
		var strip_a:=Vector3(91+edge*13.05,17.61,88.74)
		var strip_b:=Vector3(91+edge*7.9,17.61,90.61)
		var strip_axis:=strip_b-strip_a
		var strip_basis:=Basis(Vector3.UP,atan2(strip_axis.x,strip_axis.z))
		var wing_seat:=_box(n,"PortalWingLightSeat",(strip_a+strip_b)*.5-Vector3.UP*.030,Vector3(.22,.072,strip_axis.length()),"rim",false,strip_basis)
		_box(n,"PortalWingLight",wing_seat.position-Vector3.UP*.052,Vector3(.105,.041,strip_axis.length()-.12),"light",false,strip_basis)
		# Derive window and sill directly from the diagonal trim datum. Mesh
		# and physics share the same yaw, so a glass panel is not left floating.
		var glazing_axis:=shoulder_end-shoulder_start
		var midpoint_at_glass:=shoulder_start.lerp(shoulder_end,(BOW_GLAZING_NEAR_T+BOW_GLAZING_FAR_T)*.5)
		var glazing_basis:=Basis(Vector3.UP,atan2(glazing_axis.x,glazing_axis.z))
		var glazing_length:=glazing_axis.length()*(BOW_GLAZING_FAR_T-BOW_GLAZING_NEAR_T)
		if edge<0.0:
			# Use the same full-height deck-to-roof datum as the facing pane.
			# Seat the original sill 5 mm into the deck, keeping its top,
			# jambs and the deliberately open transom passage unchanged.
			const SILL_FOOT:=DECK_Y-.005
			_box(n,"HubGlazedWing",Vector3(midpoint_at_glass.x,BOW_GLASS_CENTER,midpoint_at_glass.z),
				Vector3(.24,BOW_GLASS_HEIGHT,glazing_length),"glass",true,glazing_basis)
			_box(n,"HubLowerGlazingSill",Vector3(midpoint_at_glass.x,(SILL_FOOT+BOW_FRAME_BOTTOM)*.5,midpoint_at_glass.z),
				Vector3(.48,BOW_FRAME_BOTTOM-SILL_FOOT,glazing_length),"rim",true,glazing_basis)
		# Frame the nearly transparent pane along its exact diagonal datum.
		# Decorative trim shares the glazing envelope, not a second collider.
		var pane_start:=shoulder_start.lerp(shoulder_end,BOW_GLAZING_NEAR_T)
		var pane_end:=shoulder_start.lerp(shoulder_end,BOW_GLAZING_FAR_T)
		var pillar:=Vector3(91+edge*7.2,17.60,89.0)
		var return_axis:=pillar-pane_end
		var return_mid:=(pillar+pane_end)*.5
		var return_basis:=Basis(Vector3.UP,atan2(return_axis.x,return_axis.z))
		# Both headers share the exact bisected corner section. The old
		# rectangular return extended into the other header by 11cm,
		# creating overlapping coplanar faces at the bend.
		var header_corner:=_rim_corner(pane_start,pane_end,pillar)
		_bow_header_span(n,"BowWindowHeader",pane_start,pane_end,
			(pane_end-pane_start).normalized().cross(Vector3.UP),header_corner,true,false)
		var return_tip:=pillar+return_axis.normalized()*.11
		_bow_header_span(n,"PortPortalTransomHeader" if edge<0.0 else "PortalReturnHeader",pane_end,return_tip,
			header_corner,return_axis.normalized().cross(Vector3.UP),false,true)
		# Preserve the quarters route beneath a framed upper connection.
		if edge<0.0:
			# Lower this isolated upper pane, not either neighboring wing.
			# The fitted lower rail still leaves 3.21 m of clear headroom.
			const TRANSOM_TOP:=17.85
			const TRANSOM_BOTTOM:=DECK_Y+3.30
			_box(n,"PortPortalTransom",Vector3(return_mid.x,(TRANSOM_TOP+TRANSOM_BOTTOM)*.5,return_mid.z),
				Vector3(.24,TRANSOM_TOP-TRANSOM_BOTTOM,return_axis.length()+.22),"glass",true,return_basis)
			_box(n,"PortPortalTransomLowerRail",Vector3(return_mid.x,TRANSOM_BOTTOM,return_mid.z),Vector3(.32,.18,return_axis.length()+.22),"frame",true,return_basis)
			# Extend only the marked end of the infill. The remaining eight
			# metres of the return stay open below the existing upper rail.
			var return_normal:=return_axis.normalized().cross(Vector3.UP)
			var lower_tip:=pane_end+return_axis.normalized()*3.4
			_bow_frame_span(n,"PortPortalTransomFloorPane",pane_end,lower_tip,
				header_corner,return_normal,true,true,(TRANSOM_BOTTOM+DECK_Y)*.5,
				.24,TRANSOM_BOTTOM-DECK_Y,true,"glass")
		else:
			# The full-height glazing shares the same miter as its two
			# frame runs. No coplanar overlap or transparent internal end cap.
			_bow_frame_span(n,"HubGlazedWing",pane_start,pane_end,
				(pane_end-pane_start).normalized().cross(Vector3.UP),header_corner,true,false,BOW_GLASS_CENTER,.24,BOW_GLASS_HEIGHT,true,"glass")
			_bow_frame_span(n,"PortalGlazingReturn",pane_end,return_tip,
				header_corner,return_axis.normalized().cross(Vector3.UP),false,true,BOW_GLASS_CENTER,.24,BOW_GLASS_HEIGHT,true,"glass")
			_bow_frame_span(n,"HubLowerGlazingSill",pane_start,pane_end,
				(pane_end-pane_start).normalized().cross(Vector3.UP),header_corner,true,false,11.37,.48,.73,true)
			_bow_frame_span(n,"PortalGlazingReturnSill",pane_end,return_tip,
				header_corner,return_axis.normalized().cross(Vector3.UP),false,true,11.37,.48,.73,true)
			# The exposed framing extends outside the panes. Match its physical
			# profile without altering the shared glass material.
			for t:float in [.5,1.0]:
				var post:=pane_end.lerp(pillar,t)
				_box(n,"PortalReturnMullion",Vector3(post.x,BOW_FRAME_Y,post.z),Vector3(.32,BOW_FRAME_HEIGHT,.20),"frame",true,return_basis)
		for t:float in [BOW_GLAZING_NEAR_T,(BOW_GLAZING_NEAR_T+BOW_GLAZING_FAR_T)*.5]:
			var post:=shoulder_start.lerp(shoulder_end,t)
			_box(n,"BowWindowMullion",Vector3(post.x,BOW_FRAME_Y,post.z),Vector3(.32,BOW_FRAME_HEIGHT,.20),"frame",true,glazing_basis)
		# One bisected corner profile replaces the two overlapping posts.
		# The panes retain their existing solid join and the port transom
		# retains the original open passage beneath it.
		var bisector:Vector3=(glazing_basis.z+return_basis.z).normalized()
		var corner_basis:=Basis(Vector3.UP,atan2(bisector.x,bisector.z))
		_box(n,"BowCornerMullion",Vector3(pane_end.x,BOW_FRAME_Y,pane_end.z),Vector3(.40,BOW_FRAME_HEIGHT,.32),"frame",true,corner_basis)
		# Keep the opposite viewing seat; leave the marked starboard
		# window bay clear without changing either glazing wing.
		if edge<0.0:
			var inward := glazing_basis.x*(-edge)
			var bench_center := Vector3(midpoint_at_glass.x,DECK_Y,midpoint_at_glass.z)+inward*2.45
			_arrival_bench(n,bench_center,glazing_basis,inward,"Port")
	_glow(n,Vector3(91,15.8,84.0),13.,1.15)
	# Lintel underside is y=17.19. Leave the pedestrian opening and
	# original light output unchanged; seat only the decorative fixture.
	_box(n,"RecessedPortalLightSeat",Vector3(91,17.157,89),Vector3(10.59,.08,.31),"rim")
	_box(n,"RecessedPortalLight",Vector3(91,17.093,89),Vector3(10.4,.056,.20),"light")

# Small flight-agency badge, seated on a solid portal face. It does
# not replace the Meridian nameplate or add a protruding collision volume.
func _mount_blasta_insignia(lintel: MeshInstance3D) -> void:
	var support := Node3D.new()
	support.name = "BLASTAInsignia"
	support.position = Vector3(6.25,0.0,lintel.get_aabb().end.z)
	lintel.add_child(support)
	var roundel := MeshInstance3D.new()
	roundel.name = "RoundelBezel"
	var ring := CylinderMesh.new()
	ring.top_radius = .242
	ring.bottom_radius = .242
	ring.height = .026
	ring.radial_segments = 24
	ring.rings = 0
	roundel.mesh = ring
	roundel.rotation.x = PI*.5
	roundel.position.z = .010
	roundel.material_override = _colors["rim"]
	support.add_child(roundel)
	var face := MeshInstance3D.new()
	face.name = "FlightAgencyArtwork"
	var enamel := QuadMesh.new()
	enamel.size = Vector2.ONE*.46
	face.mesh = enamel
	face.position.z = .024
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = preload("res://art/blasta_insignia.svg")
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	finish.alpha_scissor_threshold = .45
	finish.roughness = .67
	finish.metallic = .08
	face.material_override = finish
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	support.add_child(face)


func _arrival_bench(parent: Node3D,center: Vector3,orientation: Basis,inward: Vector3,side: String) -> void:
	var fixture := Node3D.new()
	fixture.name = side+"ViewingBench"
	parent.add_child(fixture)
	_box(fixture,"Seat",center+Vector3.UP*.57,Vector3(.82,.18,3.40),"wood",true,orientation)
	_box(fixture,"Back",center-inward*.34+Vector3.UP*.91,Vector3(.14,.57,3.40),"panel",true,orientation)
	for offset: float in [-1.25,1.25]:
		_box(fixture,"Leg",center+orientation.z*offset+Vector3.UP*.24,Vector3(.62,.48,.22),"frame",true,orientation)
		_box(fixture,"Foot",center+orientation.z*offset+Vector3.UP*.055,Vector3(.78,.11,.34),"rim",true,orientation)
	_box(fixture,"BackTrim",center-inward*.34+Vector3.UP*1.215,Vector3(.16,.05,3.38),"warm",true,orientation)

func _bridge() -> void:
	var n:=_parent("SkybridgeBelowTrack")
	var deck:=_box(n,"BridgeDeck",Vector3(0,DECK_Y-.46,0),Vector3(132.3,.92,8.76),"frame",true)
	# Keep the original overlapping floor collider over both dock seams.
	# Draw only to the edge of each flight deck so the level top faces
	# don't compete for the same pixels at either end.
	var visible_deck:=BoxMesh.new()
	visible_deck.size=Vector3(INNER_X*2.0,.92,8.76)
	deck.mesh=visible_deck
	_box(n,"BridgeRoof",Vector3(0,DECK_Y+5.22,0),Vector3(132.04,.55,9.0),"panel",true)
	# Close the daylight slit where the lower bridge returns to the port keel.
	# The transom sits above the original 5 m clear opening.
	# Match the exact end planes of BridgeRoof (±66.02), preserving the outer edges.
	_box(n,"PortBridgeNeckRoof",Vector3(-66.54,DECK_Y+5.22,0),Vector3(1.04,.55,9.0),"panel",true)
	_box(n,"PortReturnBulkhead",Vector3(-67.10,DECK_Y+6.615,0),Vector3(.42,2.31,9.0),"panel",true)
	for edge: float in [-1,1]:
		_box(n,"PortBridgeNeckWallNorth" if edge>0.0 else "PortBridgeNeckWallSouth",Vector3(-66.46,DECK_Y+2.495,edge*4.38),Vector3(1.12,5.05,.20),"panel",true)
	# Tie the centerline physically into the inboard gallery doorway.
	_box(n,"MuseumBridgeNeckRoof",Vector3(69.16,DECK_Y+5.22,0),Vector3(6.28,.55,9.0),"panel",true)
	for edge: float in [-1,1]:
		var z:=edge*4.38
		# Match deck and roof datums and join the two transparent spans
		# at their common endpoint instead of stacking coplanar glass.
		_box(n,"ContinuousTurquoiseGlazing",Vector3(0,DECK_Y+2.495,z),Vector3(131.8,5.05,.17),"glass",true)
		# The museum's perpendicular 22 cm pane begins at x=71.89.
		# Butt the neck into its outer plane; the doorway jamb still
		# overlaps the narrow opaque edge, but glass no longer crosses glass.
		_box(n,"MuseumBridgeNeckGlass",Vector3(68.895,DECK_Y+2.495,z),Vector3(5.99,5.05,.17),"glass",true)
		# Cover the lowest part of the existing glass with continuous metal
		# shoe rails. Their exposed width needs its own matching collision.
		_box(n,"BridgeLowerGlazingTrim",Vector3(0,DECK_Y+.27,z),Vector3(131.8,.50,.26),"frame",true)
		# The adjoining museum base rail is 44 cm thick; terminate
		# the shoe at its outer face rather than overlaying it.
		_box(n,"MuseumNeckLowerGlazingTrim",Vector3(68.84,DECK_Y+.27,z),Vector3(5.88,.50,.26),"frame",true)
		_box(n,"PortNeckLowerGlazingTrim",Vector3(-66.46,DECK_Y+.27,z),Vector3(1.12,.50,.26),"frame",true)
		# A narrow lower fascia caps the exposed edge without changing
		# the bridge floor, pedestrian width or the original deck solid.
		_box(n,"BridgeLowerDeckTrim",Vector3(0,DECK_Y-.63,edge*4.38),Vector3(132.3,.40,.16),"rim",true)
		_box(n,"LitSafetySil",Vector3(0,DECK_Y+1.12,z),Vector3(131.8,.105,.18),"light")
		for i in 15:
			var x:=-66.+float(i)*9.42857
			# Upright supports extend past the pane and share its exact frame datum.
			_box(n,"BridgeGlazingMullion",Vector3(x,DECK_Y+2.58,z),Vector3(.23,5.25,.25),"frame",true)
			if i<14:
				var xx:=x+9.42857
				var y:=DECK_Y+.29 if i%2==0 else DECK_Y+4.95
				var yy:=DECK_Y+4.95 if i%2==0 else DECK_Y+.29
				# These exposed diagonal braces extend beyond the glass plane.
				# Give each its exact oriented box, without widening the pane.
				_beam(n,"Diagonal",Vector3(x,y,z),Vector3(xx,yy,z),.20,"warm",true)
	# Turn the glazed passage into a continuous structural frame. Each
	# transverse rib terminates at the inner face of the two roof ties;
	# the ties are seated into the existing mullions and roof soffit.
	# Keep the end necks, roof walking plane and central aisle untouched.
	for side:float in [-1.0,1.0]:
		_box(n,"BridgeRoofTie",Vector3(0,DECK_Y+4.82,side*4.22),Vector3(131.8,.32,.34),"frame",true)
	for i in range(1,14):
		var x:float=-66.0+float(i)*9.42857
		var rib:=_box(n,"BridgeCeilingRib",Vector3(x,DECK_Y+4.82,0),Vector3(.27,.32,8.10),"frame",true)
		if i==7:
			_bridge_wayfinding(n,rib)

func _bridge_wayfinding(parent:Node3D,rib:MeshInstance3D) -> void:
	# One double-faced physical board on the midpoint rib. From either
	# direction it names the far keel and destinations reached from there.
	# Leave the 3.5 m clearance and the central glazed sightline open.
	const BOARD_DEPTH := .16
	const BOARD_WIDTH := 4.85
	const BOARD_HEIGHT := .58
	var frame := Basis(Vector3.UP,PI*.5)
	var soffit := rib.position.y+rib.get_aabb().position.y
	var at := Vector3(rib.position.x,DECK_Y+3.96,0)
	var board := _box(parent,"BridgeRouteBoard",at,Vector3(BOARD_WIDTH,BOARD_HEIGHT,BOARD_DEPTH),"keel",true,frame)
	var cap_y := at.y+BOARD_HEIGHT*.5
	for side:float in [-1.0,1.0]:
		var bracket_at:=Vector3(at.x,(cap_y+soffit)*.5,side*1.75)
		_box(parent,"BridgeRouteMount",bracket_at,Vector3(.16,soffit-cap_y,.19),"frame",true)
	for side:float in [-1.0,1.0]:
		var face := Label3D.new()
		var port := side>0.0
		face.name="BridgePortDestination" if port else "BridgeStarboardDestination"
		face.text="PORT KEEL  /  TRAINING & SKYWAY" if port else "STARBOARD KEEL  /  GALLERY & ARRIVAL"
		face.font_size=48
		face.pixel_size=.010
		face.outline_size=4
		face.modulate=Color("#eacfaa") if port else Color("#bce9df")
		face.double_sided=false
		face.no_depth_test=false
		SignFit.fit(face,Vector2(BOARD_WIDTH-.40,BOARD_HEIGHT-.14))
		parent.add_child(face)
		face.basis = frame if port else Basis(Vector3.UP,-PI*.5)
		face.position = board.position + Vector3.RIGHT*side*(BOARD_DEPTH*.5+.025)

# A shallow elliptical glazed roof retracts towards the outside ring.
# Keep the existing lift approach as an actual opening in the shell.
func _dome_vertex(surface:SurfaceTool,azimuth:float,latitude:float,outer:bool,trim:bool=false,raised:bool=false) -> void:
	var thickness:=TRACK_DOME_THICKNESS if outer else 0.0
	if raised:
		thickness+=TRACK_DOME_TRIM_DEPTH if outer else -TRACK_DOME_TRIM_DEPTH
	# The vertex tags preserve both skins, edge caps and deep steel ribs.
	surface.set_color(Color(1.0 if outer else 0.0,1.0 if trim else 0.0,1.0 if raised else 0.0,1.0))
	surface.set_uv(Vector2(azimuth/TAU,latitude/(PI*.5)))
	surface.add_vertex(Vector3(cos(azimuth)*(ROAD_OUTER+thickness)*cos(latitude),TRACK_Y+TRACK_BARRIER_HEIGHT+(TRACK_DOME_HEIGHT+thickness)*sin(latitude),sin(azimuth)*(ROAD_OUTER+thickness)*cos(latitude)))

func _dome_patch(surface:SurfaceTool,a:float,b:float,lo:float,hi:float,outer:bool,top:bool) -> void:
	if outer:
		_dome_vertex(surface,a,lo,true)
		_dome_vertex(surface,b,lo,true)
		_dome_vertex(surface,b,hi,true)
		if not top:
			_dome_vertex(surface,a,lo,true)
			_dome_vertex(surface,b,hi,true)
			_dome_vertex(surface,a,hi,true)
	else:
		_dome_vertex(surface,a,lo,false)
		_dome_vertex(surface,b,hi,false)
		_dome_vertex(surface,b,lo,false)
		if not top:
			_dome_vertex(surface,a,lo,false)
			_dome_vertex(surface,a,hi,false)
			_dome_vertex(surface,b,hi,false)

func _dome_edge(surface:SurfaceTool,a:float,lo:float,b:float,hi:float) -> void:
	# Bridge the inner and outer panes at the exposed cut edge.
	_dome_vertex(surface,a,lo,false,true)
	_dome_vertex(surface,b,hi,false,true)
	_dome_vertex(surface,b,hi,true,true)
	_dome_vertex(surface,a,lo,false,true)
	_dome_vertex(surface,b,hi,true,true)
	_dome_vertex(surface,a,lo,true,true)

# Closed rectangular ribbon in angular coordinates. The same depth tags
# drive the retraction shader, so framing travels with its pane.
func _dome_trim_ribbon(surface:SurfaceTool,a:float,b:float,lo:float,hi:float) -> void:
	var points:=[Vector2(a,lo),Vector2(b,lo),Vector2(b,hi),Vector2(a,hi)]
	for index:int in [0,1,2,0,2,3]:
		_dome_vertex(surface,points[index].x,points[index].y,true,true,true)
	for index:int in [0,2,1,0,3,2]:
		_dome_vertex(surface,points[index].x,points[index].y,false,true,true)
	for i in 4:
		var j:=(i+1)%4
		var start:Vector2=points[i]
		var end:Vector2=points[j]
		_dome_vertex(surface,start.x,start.y,false,true,true)
		_dome_vertex(surface,end.x,end.y,false,true,true)
		_dome_vertex(surface,end.x,end.y,true,true,true)
		_dome_vertex(surface,start.x,start.y,false,true,true)
		_dome_vertex(surface,end.x,end.y,true,true,true)
		_dome_vertex(surface,start.x,start.y,true,true,true)

func _dome_portal_gap(segment:int,band:int) -> bool:
	# The existing lift landing is centered on negative X. Keep its full
	# approach clear and give the portal a taller center and stepped shoulders.
	return (segment>=62 and segment<=65 and band<2) or (segment>=63 and segment<=64 and band==2)

func _build_track_dome(parent:Node3D,stage_ship := false) -> void:
	var surface:=_surface()
	var framing:=_surface()
	for i in 128:
		var a:=TAU*float(i)/128.0
		var b:=TAU*float(i+1)/128.0
		for band in 12:
			if _dome_portal_gap(i,band):
				continue
			var lo:=PI*.5*float(band)/12.0
			var hi:=PI*.5*float(band+1)/12.0
			_dome_patch(surface,a,b,lo,hi,true,band==11)
			_dome_patch(surface,a,b,lo,hi,false,band==11)
			# Keep all framing inside the existing pane footprint, including
			# the portal shoulders and its stepped overhead edge.
			var w:=TRACK_DOME_TRIM_ANGLE
			_dome_trim_ribbon(framing,a,b,lo,lo+w)
			var cap:=hi-w if band<11 and _dome_portal_gap(i,band+1) else hi
			if cap<hi:
				_dome_trim_ribbon(framing,a,b,cap,hi)
			if band<11 and (i%4==0 or _dome_portal_gap(posmod(i-1,128),band)):
				_dome_trim_ribbon(framing,a,a+w,lo+w,cap)
			if band<11 and _dome_portal_gap(posmod(i+1,128),band):
				_dome_trim_ribbon(framing,b-w,b,lo+w,cap)
			if band==0 or _dome_portal_gap(i,band-1):
				_dome_edge(surface,a,lo,b,lo)
			if band<11 and _dome_portal_gap(i,band+1):
				_dome_edge(surface,b,hi,a,hi)
			if _dome_portal_gap(posmod(i-1,128),band):
				_dome_edge(surface,a,hi,a,lo)
			if _dome_portal_gap(posmod(i+1,128),band):
				_dome_edge(surface,b,lo,b,hi)
		if stage_ship and i%16==15:
			await get_tree().process_frame
	_finish(parent,"RetractableTrackDome",surface,"glass",true)
	_track_dome=parent.get_node("RetractableTrackDome") as MeshInstance3D
	_track_dome_body=parent.get_node("RetractableTrackDomeBody") as StaticBody3D
	_finish(parent,"RetractableTrackDomeSteel",framing,"frame")
	_track_dome_trim=parent.get_node("RetractableTrackDomeSteel") as MeshInstance3D
	# Retain the original collider identity; its faces now include steel.
	var shell_shape:=_track_dome_body.get_child(0) as CollisionShape3D
	var merged:=ConcavePolygonShape3D.new()
	var faces:=_track_dome.mesh.get_faces()
	faces.append_array(_track_dome_trim.mesh.get_faces())
	merged.set_faces(faces)
	merged.backface_collision=true
	shell_shape.shape=merged
	var skin:=ShaderMaterial.new()
	skin.shader=TRACK_DOME_SHADER
	skin.set_shader_parameter(&"radius",ROAD_OUTER)
	skin.set_shader_parameter(&"height",TRACK_DOME_HEIGHT)
	skin.set_shader_parameter(&"base_y",TRACK_Y+TRACK_BARRIER_HEIGHT)
	skin.set_shader_parameter(&"thickness",TRACK_DOME_THICKNESS)
	skin.set_shader_parameter(&"trim_depth",TRACK_DOME_TRIM_DEPTH)
	skin.set_shader_parameter(&"outside_tint",TRACK_DOME_OUTSIDE_TINT)
	skin.set_shader_parameter(&"inside_tint",TRACK_DOME_INSIDE_TINT)
	skin.set_shader_parameter(&"opening",0.0)
	_track_dome.material_override=skin
	var steel:=ShaderMaterial.new()
	steel.shader=TRACK_DOME_STEEL_SHADER
	for uniform_name:StringName in [&"radius",&"height",&"base_y",&"thickness",&"trim_depth",&"opening"]:
		steel.set_shader_parameter(uniform_name,skin.get_shader_parameter(uniform_name))
	_track_dome_trim.material_override=steel
	_track_dome_trim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_track_dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _update_track_dome(opening:float) -> void:
	if not is_instance_valid(_track_dome) or is_equal_approx(opening,_track_dome_open):
		return
	_track_dome_open=opening
	# Moving glazing never leaves invisible collision across the aperture.
	_track_dome_body.collision_layer=1 if is_zero_approx(opening) else 0
	_track_dome.visible=opening<.999
	_track_dome_trim.visible=_track_dome.visible
	(_track_dome.material_override as ShaderMaterial).set_shader_parameter(&"opening",opening)
	(_track_dome_trim.material_override as ShaderMaterial).set_shader_parameter(&"opening",opening)

## Sound cover follows the closed inner dome and its authored boarding
## aperture. Just a local-space calculation; no per-frame collision rays.
func track_canopy_covers(listener: Vector3) -> bool:
	if not is_instance_valid(_track_dome_body) or _track_dome_body.collision_layer==0:
		return false
	var point := to_local(listener)
	var radial := Vector2(point.x,point.z).length()/ROAD_OUTER
	if point.y<TRACK_Y-.55 or radial>=1.0:
		return false
	var latitude := acos(radial)
	if point.y>=TRACK_Y+TRACK_BARRIER_HEIGHT+TRACK_DOME_HEIGHT*sin(latitude):
		return false
	# Only the negative-X approach has missing panels. Reuse the very
	# same division and gap selector as the rendered shell and collider.
	if point.x>=0.0:
		return true
	var sector := mini(127,floori(fposmod(atan2(point.z,point.x),TAU)*128.0/TAU))
	var band := mini(11,floori(latitude*24.0/PI))
	return not _dome_portal_gap(sector,band)

func _track_entry_throat(segment: int) -> bool:
	var a:=TAU*posmod(segment,128)/128.0
	var b:=a+TAU/128.0
	return absf(sin(a)*ROAD_OUTER)<5.0 and absf(sin(b)*ROAD_OUTER)<5.0 and cos(a)<0.0

func _track_guard(front:SurfaceTool,back:SurfaceTool,a:Vector3,b:Vector3,da:Vector3,db:Vector3,segment:int,open_ends:=true) -> void:
	# Preserve the original barrier line and add a real road/infield-side shell.
	var rise:=Vector3.UP*TRACK_BARRIER_HEIGHT
	var c:=a-da*TRACK_BARRIER_THICKNESS
	var d:=b-db*TRACK_BARRIER_THICKNESS
	_quad(front,a,b,b+rise,a+rise)
	_quad(back,c,c+rise,d+rise,d)
	_quad(front,a+rise,b+rise,d+rise,c+rise)
	_quad(front,a,c,d,b)
	if open_ends and _track_entry_throat(segment-1):
		_quad(front,a,a+rise,c+rise,c)
	if open_ends and _track_entry_throat(segment+1):
		_quad(front,b,d,d+rise,b+rise)

func _racetrack(stage_ship := false) -> void:
	var n:=_parent("OpenSkyCircularTrack")
	var deck:=_surface()
	var center:=_surface()
	var hatch_wall:=_surface()
	var hatch_leaves:Array[SurfaceTool]=[_surface(),_surface()]
	var skirts:=_surface()
	var underside:=_surface()
	var inner_riser:=_surface()
	var outer_rail:=_surface()
	var inner_rail:=_surface()
	var outer_inside:=_surface()
	var inner_inside:=_surface()
	# The closed guard is folded steel: don't average cap and skin
	# normals across the sharp bends or the sealed entry ends.
	for skin: SurfaceTool in [outer_rail,inner_rail,outer_inside,inner_inside]:
		skin.set_smooth_group(-1)
	for i in 128:
		var a:=TAU*i/128.
		var b:=TAU*(i+1)/128.
		var da:=Vector3(cos(a),0,sin(a))
		var db:=Vector3(cos(b),0,sin(b))
		var h:=Vector3.UP*TRACK_Y
		var ia:=da*ROAD_INNER+h
		var ib:=db*ROAD_INNER+h
		var oa:=da*ROAD_OUTER+h
		var ob:=db*ROAD_OUTER+h
		_quad(deck,ia,oa,ob,ib)
		var ca:=ia-Vector3.UP*.52
		var cb:=ib-Vector3.UP*.52
		var floor_y:=TRACK_Y-.52
		var ha:=da*PARTY_HATCH_RADIUS+Vector3.UP*floor_y
		var hb:=db*PARTY_HATCH_RADIUS+Vector3.UP*floor_y
		_quad(center,ca,cb,hb,ha)
		_quad(hatch_wall,ha,hb,hb-Vector3.UP*5.65,ha-Vector3.UP*5.65)
		var leaf:=0 if cos((a+b)*.5)<0.0 else 1
		_tri(hatch_leaves[leaf],ha,hb,Vector3.UP*floor_y)
		var lower_a := da*48+Vector3.UP*(TRACK_Y-6.2)
		var lower_b := db*48+Vector3.UP*(TRACK_Y-6.2)
		_quad(skirts,oa,lower_a,lower_b,ob)
		# Close the underside of the structural bowl and the vertical
		# datum between ring and infield; match existing segment endpoints.
		_tri(underside,lower_a,Vector3.UP*(TRACK_Y-6.2),lower_b)
		_quad(inner_riser,ia,ca,cb,ib)
		# The port lift enters the outer lane; keep only that approach open.
		# The marked inner gap opposite the lift is not an entry to the track.
		var at_entry_throat := _track_entry_throat(i)
		if not at_entry_throat:
			_track_guard(outer_rail,outer_inside,oa,ob,da,db,i)
		_track_guard(inner_rail,inner_inside,ia,ib,da,db,i,false)
		if i%4==0:
			var mid:=a+TAU/256.
			var norm:=Vector3(cos(mid),0,sin(mid))
			var rot:=Basis(Vector3.UP,-mid)
			_box(n,"TrackDash",norm*((ROAD_INNER+ROAD_OUTER)*.5)+h+Vector3.UP*.02,Vector3(.14,.025,2.8),"paint",false,rot)
			# With no barrier at the throat there is no mount for its
			# marker; leave the approach clear and all other rim lights in place.
			if not at_entry_throat:
				# Seat the accent on the inner portion of the exact guard chord.
				# Leave the outer lane clear for the retractable glazing's steel
				# foot; never bury the light inside either surface.
				var chord_radius:=ROAD_OUTER*cos(PI/128.0)
				var light_width:=.09
				var light_height:=.04
				var light_radius:=chord_radius-.255
				_box(n,"AmberRaceRim",norm*light_radius+h+Vector3.UP*(TRACK_BARRIER_HEIGHT+.006+light_height*.5),Vector3(light_width,light_height,2.2),"light",false,rot)
	if stage_ship:
		await get_tree().process_frame
		await _build_track_dome(n,true)
		await get_tree().process_frame
	else:
		_build_track_dome(n)
	_finish(n,"ContinuousRingRoad",deck,"road",true)
	_finish(n,"RecessedInfield",center,"keel",true)
	_finish(n,"PartyHatchWellWall",hatch_wall,"rim",true)
	for i in 2:
		var label:="PartyHatchLeft" if i==0 else "PartyHatchRight"
		_finish(n,label,hatch_leaves[i],"frame",true)
		_party_hatch_panels.append(n.get_node(label) as MeshInstance3D)
		_party_hatch_bodies.append(n.get_node(label+"Body") as StaticBody3D)
	# These three visible structural faces form the ceiling above the
	# lower bridge and the sides of the track. The road and infield
	# surfaces are separate and cannot stop a capsule crossing these faces.
	_finish(n,"StructuralRaceBowl",skirts,"panel",true)
	_finish(n,"StructuralRaceBowlUnderside",underside,"keel",true)
	_finish(n,"InfieldDatumRiser",inner_riser,"rim",true)
	# The existing deck supplies upper shadow coverage; avoid duplicate shadows.
	(n.get_node("StructuralRaceBowlUnderside") as MeshInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(n.get_node("InfieldDatumRiser") as MeshInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_finish(n,"OutsideTrackBarrier",outer_rail,"frame",true)
	_finish(n,"InsideTrackBarrier",inner_rail,"rim",true)
	# The inner skin shares the same collider owner as the outer skin and caps.
	_finish(n,"OutsideTrackBarrierReverse",outer_inside,"frame")
	_finish(n,"InsideTrackBarrierReverse",inner_inside,"rim")
	for title: String in ["OutsideTrackBarrier","InsideTrackBarrier"]:
		var reverse:=n.get_node(title+"Reverse") as MeshInstance3D
		var body:=n.get_node(title+"Body") as StaticBody3D
		var shape:=CollisionShape3D.new()
		var skin:=reverse.mesh.create_trimesh_shape()
		skin.backface_collision=true
		shape.shape=skin
		body.add_child(shape)
	for z: float in [-18,18]:
		for side: float in [-1,1]:
			# Keep the starboard support entirely outside the museum's
			# inboard glazing at x=72, including the rotated box corners.
			# Seat its lower end into the exterior deck rather than the gallery.
			var foot := Vector3(70.5,DECK_Y+.55,z) if side>0.0 else Vector3(-73,DECK_Y+1,z)
			# Broaden the support in the fore/aft direction only. Its
			# transverse section and slope remain unchanged so the
			# starboard supports cannot intrude into the museum glazing.
			var top:=Vector3(side*47,TRACK_Y-4,z)
			var span:=top-foot
			var orientation:=Basis(Quaternion(Vector3.UP,span.normalized()))
			_box(n,"ExternalRaceTruss",(foot+top)*.5,Vector3(1.55,span.length(),2.35),"rim",true,orientation)

func _museum() -> void:
	var n:=_parent("StarboardPanoramicMuseum")
	var museum_roof:=_box(n,"ContinuousMuseumRoof",Vector3(91,22.2,-23),Vector3(38.4,.88,121),"panel",true)
	var roof_soffit:=museum_roof.position.y+museum_roof.get_aabb().position.y
	const MUSEUM_SILL_TOP:=11.52+1.04*.5
	const MUSEUM_CROWN_BOTTOM:=21.78-.75*.5
	const MUSEUM_MULLION_HEIGHT:=MUSEUM_CROWN_BOTTOM-MUSEUM_SILL_TOP
	const MUSEUM_MULLION_Y:=(MUSEUM_CROWN_BOTTOM+MUSEUM_SILL_TOP)*.5
	for face_x: float in [72.0,110.0]:
		if face_x==72.0:
			# Open the inboard glazing directly in line with the bridge's
			# 8.76 m deck. Cut both glazing and sill collision, not just art.
			# Extend to the rear pane's outside plane. The rear pane
			# terminates against the inside of this longitudinal pane.
			for span: Vector2 in [Vector2(-82.12,-4.40),Vector2(4.40,36.0)]:
				var mid := (span.x+span.y)*.5
				_box(n,"MuseumGalleryGlass",Vector3(face_x,16.76,mid),Vector3(.22,10.12,span.y-span.x),"glass",true)
			for span: Vector2 in [Vector2(-82.5,-4.40),Vector2(4.40,36.5)]:
				_box(n,"MuseumBaseRail",Vector3(face_x,11.52,(span.x+span.y)*.5),Vector3(.44,1.04,span.y-span.x),"rim",true)
			_box(n,"MuseumBridgeTransom",Vector3(face_x,19.11,0),Vector3(.22,5.42,8.80),"glass",true)
			_box(n,"MuseumBridgeLintel",Vector3(face_x,16.55,0),Vector3(.56,.30,8.80),"panel",true)
			for z: float in [-4.65,4.65]:
				_box(n,"MuseumBridgeJamb",Vector3(face_x,13.77,z),Vector3(.58,5.54,.44),"frame",true)
		else:
			_box(n,"MuseumGalleryGlass",Vector3(face_x,16.76,-23.06),Vector3(.22,10.12,118.12),"glass",true)
			_box(n,"MuseumBaseRail",Vector3(face_x,11.52,-23),Vector3(.44,1.04,119),"rim",true)
		# The structural crown protrudes beyond the glazing and below the roof.
		_box(n,"MuseumCrownRail",Vector3(face_x,21.78,-23),Vector3(.42,.75,119),"panel",true)
		for z: int in range(-80,38,10):
			if face_x==72.0 and z==0:
				continue
			_box(n,"MuseumGlazingMullion",Vector3(face_x,MUSEUM_MULLION_Y,z),Vector3(.37,MUSEUM_MULLION_HEIGHT,.35),"frame",true)
	# Both museum wings open into the covered atrium, rather than
	# leaving an internal glass wall and a single narrow doorway.
	# The boundary glazing below now follows the exterior shoulders.
	# Extend the existing solid pane behind the decorative sill to the deck.
	# Butt the rear glass into the inside faces of the 22 cm side panes.
	# The original rear corner posts hide the join without intersecting
	# transparent faces. Preserve the full-height rear wall and sill.
	_box(n,"MuseumEndGlass",Vector3(91,16.4825,-82.0),Vector3(38.0-.22,11.005,.24),"glass",true)
	# The structural cross rails extend beyond the glass. Butt them
	# into the inside faces of the longitudinal
	# rails instead of overlaying coplanar top/bottom faces at each corner.
	# The long rails retain their original silhouette and solid footprints.
	_box(n,"MuseumEndSill",Vector3(91,11.52,-82.0),Vector3(38.0-.44,1.04,.44),"rim",true)
	# The rear header extends beyond the pane, just like the side crowns.
	_box(n,"MuseumEndHeader",Vector3(91,21.78,-82.0),Vector3(38.0-.42,.75,.42),"panel",true)
	for x:float in [72.0,81.5,91.0,100.5,110.0]:
		# Square bisected posts at the two rear glazing corners keep the
		# profile within the 44cm rail envelope on both sides of the bend.
		var corner_post:=x==72.0 or x==110.0
		var profile:=Vector3(.31,MUSEUM_MULLION_HEIGHT,.31) if corner_post else Vector3(.35,MUSEUM_MULLION_HEIGHT,.37)
		var yaw:=PI*.25 if corner_post else 0.0
		_box(n,"MuseumEndWindowMullion",Vector3(x,MUSEUM_MULLION_Y,-82.0),profile,"frame",true,Basis(Vector3.UP,yaw))
	# All three roof sections share one slope and one 24cm thickness.
	# The center and the tapered returns meet at exact common edges.
	# Retain the established return endpoints at the neighboring roofs.
	var link:=_parent("CoveredMuseumAtriumWalk")
	var roof_shoulder:=_bow_shoulder_profile(1.0)
	var roof_join_z:=roof_shoulder[0].lerp(roof_shoulder[1],BOW_GLAZING_NEAR_T+.06/37.0).z
	var roof_high:=Vector3(91,22.20,35.80)
	var roof_low:=Vector3(91,17.85,roof_join_z)
	const CENTER_HALF_WIDTH:=19.10
	_roof_slab(link,"GalleryWalkCanopy","GalleryWalkCanopySoffit",
		roof_high+Vector3.LEFT*CENTER_HALF_WIDTH,roof_high+Vector3.RIGHT*CENTER_HALF_WIDTH,
		roof_low+Vector3.RIGHT*CENTER_HALF_WIDTH,roof_low+Vector3.LEFT*CENTER_HALF_WIDTH,"panel")
	# Both exterior walls meet the existing bow glazing at its actual
	# near edge. The entrance connection is handled separately in _arrival.
	for side:float in [-1.0,1.0]:
		var shoulder:=_bow_shoulder_profile(side)
		var join:=shoulder[0].lerp(shoulder[1],BOW_GLAZING_NEAR_T+.06/37.0)
		var museum_x:=91.0+side*19.0
		var wall_a:=Vector3(museum_x,DECK_Y,35.90)
		var wall_b:=Vector3(join.x,DECK_Y,join.z)
		var wall_c:=Vector3(join.x,17.85,join.z)
		var wall_d:=Vector3(museum_x,22.20,35.90)
		var return_wall:=_surface()
		if side>0.0:
			_quad(return_wall,wall_a,wall_b,wall_c,wall_d)
		else:
			_quad(return_wall,wall_d,wall_c,wall_b,wall_a)
		var suffix:="Outboard" if side>0.0 else "Inboard"
		_finish(link,suffix+"DiagonalReturn",return_wall,"glass",true)
		_beam(link,suffix+"ReturnSill",wall_a+Vector3.UP*.28,wall_b+Vector3.UP*.28,.56,"rim",true)
		_beam(link,suffix+"ReturnCrown",wall_d,wall_c,.30,"panel",true)
		# Three thin vertical architectural profiles reveal the glass
		# silhouette without tinting the panoramic view or narrowing the aisle.
		for t:float in [.08,.50,.92]:
			var foot:=wall_a.lerp(wall_b,t)+Vector3.UP*.55
			var top:=wall_d.lerp(wall_c,t)-Vector3.UP*.14
			# The pane is a zero-thickness surface; each exposed frame
			# projects 10 cm beyond it on both sides.
			_beam(link,suffix+"WindowMullion",foot,top,.20,"frame",true)
		# Use the very same center edge at both heights, not an
		# overlapping strip with a different slope and thickness.
		var canopy_a:=roof_high+Vector3.RIGHT*(side*CENTER_HALF_WIDTH)
		var canopy_b:=Vector3(museum_x+side*.30,roof_high.y,roof_high.z)
		var canopy_c:=Vector3(join.x+side*.18,roof_low.y,roof_low.z)
		var canopy_d:=roof_low+Vector3.RIGHT*(side*CENTER_HALF_WIDTH)
		var canopy_label:="GalleryWalkCanopyReturn" if side>0.0 else "GalleryWalkInboardCanopyReturn"
		if side>0.0:
			_roof_slab(link,canopy_label,canopy_label+"Soffit",canopy_a,canopy_b,canopy_c,canopy_d,"panel")
		else:
			_roof_slab(link,canopy_label,canopy_label+"Soffit",canopy_d,canopy_c,canopy_b,canopy_a,"panel")
	for i in 7:
		var z:=-70.0+i*15.0
		# Compact fitted shelving keeps the specimens but frees the central aisle.
		_box(n,"FittedExhibitShelf",Vector3(MUSEUM_EXHIBIT_X,12.38,z),Vector3(3.5,.18,7.4),"frame",true)
		for offset:float in [-2.6,2.6]:
			_box(n,"ExhibitShelfSupport",Vector3(MUSEUM_EXHIBIT_X+1.0,11.64,z+offset),Vector3(.35,1.30,.35),"frame",true)
		_box(n,"GalleryLightHousing",Vector3(101.0,21.74,z),Vector3(9.1,.18,.47),"rim",true)
		_box(n,"MuseumPendantWarmth",Vector3(101.0,21.63,z),Vector3(8.9,.12,.33),"light",true)
		_glow(n,Vector3(100,18.3,z),14,1.1)

	for z:float in [-61.0,-36.0,-10.0,15.0]:
		_box(n,"ExhibitLaneBezel",Vector3(96.15,11.022,z),Vector3(.105,.010,13.0),"frame")
	for z:float in [-76.,24.]:
		_box(n,"GalleryLightHousing",Vector3(81.0,21.74,z),Vector3(9.1,.18,.47),"rim",true)
		_box(n,"MuseumPendantWarmth",Vector3(81.0,21.63,z),Vector3(8.9,.12,.33),"light",true)

	# Express the building's load path instead of leaving the gallery
	# roof as a featureless flat plate. Keep the entire pedestrian volume
	# and panoramic windows clear beneath the structural ribs.
	for z:float in [-80.0,-60.0,-40.0,-20.0,0.0,20.0]:
		# Extend to the actual roof underside, retaining the old beam's
		# lower face so lighting, brace joints and headroom remain unchanged.
		const CROSSBEAM_UNDERSIDE:=21.14
		_box(n,"MuseumRoofCrossbeam",Vector3(91.0,(roof_soffit+CROSSBEAM_UNDERSIDE)*.5,z),
			Vector3(38.0,roof_soffit-CROSSBEAM_UNDERSIDE,.54),"frame",true)
		for side:float in [-1.0,1.0]:
			_beam(n,"MuseumRoofKneeBrace",Vector3(91.0+side*18.6,19.65,z),Vector3(91.0+side*15.6,21.40,z),.26,"frame",true)
			# The service rail protrudes below the structural crossbeam;
			# its exposed lower face is not covered by the roof collider.
			_box(n,"MuseumRoofServiceRail",Vector3(91.0+side*13.0,21.06,z),Vector3(.22,.18,1.25),"rim",true)
		_box(n,"MuseumCrossbeamDiffuser",Vector3(91.0,21.106,z),Vector3(13.0,.075,.17),"light",true)
	for x:float in [78.0,104.0]:
		_box(n,"MuseumLongitudinalRoofStringer",Vector3(x,21.70,-23.0),Vector3(.26,.30,117.0),"frame",true)
	_build_utility_exhibit(n)
	_build_western_cinema_exhibit(n)

func _build_western_cinema_exhibit(parent:Node3D) -> void:
	# Put the cinema gallery opposite the bridge where a first-time visitor
	# sees it on entry. The shelf fits the 7.6 m gap between the -10 and +5
	# finish shelves and matches their aisle edge.
	var display:=Node3D.new()
	display.name="WesternCinemaExhibit"
	parent.add_child(display)
	display.position=Vector3(MUSEUM_EXHIBIT_X,DECK_Y,-2.5)
	_box(display,"CinemaShelf",Vector3(0,1.38,0),Vector3(3.5,.18,5.6),"frame",true)
	for z:float in [-2.2,2.2]:
		_box(display,"CinemaShelfLeg",Vector3(1.0,.65,z),Vector3(.34,1.30,.34),"frame",true)
	# A shallow, framed header distinguishes this collection from the finish
	# samples without closing the window behind it. Keep both posts on the shelf.
	for z:float in [-2.50,2.50]:
		_box(display,"CinemaMarqueePost",Vector3(.96,2.53,z),Vector3(.20,2.12,.18),"frame",true)
	_box(display,"CinemaMarqueeFrame",Vector3(.96,3.49,0),Vector3(.24,.88,5.20),"frame",true)
	var nameplate:=_box(display,"CinemaMarqueePlate",Vector3(.817,3.49,0),Vector3(.058,.70,4.99),"wood")
	_box(display,"CinemaMarqueeDiffuser",Vector3(.63,3.03,0),Vector3(.44,.06,4.82),"light")
	_glow(display,Vector3(-.28,2.71,0),6.6,.72)
	var name_label:=Label3D.new()
	name_label.name="CinemaMarqueeTitle"
	name_label.text="WESTERN CINEMA"
	name_label.double_sided=false
	name_label.no_depth_test=false
	name_label.font_size=64
	name_label.pixel_size=.022
	name_label.outline_size=2
	name_label.modulate=Color("#ffe2a1")
	display.add_child(name_label)
	name_label.position=nameplate.position+Vector3.LEFT*.036
	name_label.rotation.y=-PI*.5
	SignFit.fit(name_label,Vector2(4.76,.57))
	# The main marquee faces the bridge. Give both longitudinal approaches
	# their own face so visitors entering from the atrium or aft can find
	# the collection without looking sideways at the marquee or a HUD marker.
	for sign_end: float in [-1.,1.]:
		var end_title := "Atrium" if sign_end>0.0 else "Aft"
		var end_mount := Basis(Vector3.UP,0.0 if sign_end>0.0 else PI)
		var end_case := _box(display,"Cinema"+end_title+"WayfindingFrame",
			Vector3(.34,3.49,sign_end*2.59),Vector3(1.46,.64,.14),"frame",true)
		var end_face := _box(display,"Cinema"+end_title+"WayfindingPlate",
			end_case.position+end_mount.z*.076,Vector3(1.33,.52,.025),"wood")
		var end_caption := Label3D.new()
		end_caption.name="Cinema"+end_title+"WayfindingTitle"
		end_caption.text="WESTERN\nCINEMA"
		end_caption.font_size=48
		end_caption.pixel_size=.01
		end_caption.outline_size=3
		end_caption.modulate=Color("#ffe2a1")
		end_caption.double_sided=false
		end_caption.no_depth_test=false
		display.add_child(end_caption)
		end_caption.position=end_face.position+end_mount.z*.025
		end_caption.basis=end_mount
		SignFit.fit(end_caption,Vector2(1.20,.43))
	var gold:=StandardMaterial3D.new()
	gold.albedo_color=Color("#d9ab45")
	gold.metallic=.94
	gold.roughness=.29
	var felt:=StandardMaterial3D.new()
	felt.albedo_color=Color("#eee4cf")
	felt.roughness=.85
	var band:=StandardMaterial3D.new()
	band.albedo_color=Color("#76523a")
	band.roughness=.78
	for i in 3:
		var bay:=Node3D.new()
		bay.name=["GoldMemorabilia","FilmReferencePlaque","CowboyHatMemorabilia"][i]
		display.add_child(bay)
		bay.position=Vector3(0,1.47,-1.8+float(i)*1.8)
		_box(bay,"CinemaPlinth",Vector3(0,.08,0),Vector3(2.65,.16,1.52),"rim",true)
		match i:
			0:
				_build_cinema_coin_bag(bay,gold)
			2:
				# Fold the white felt silhouette instead of stacking
				# primitives. The upward side roll and dent remain visible
				# from the bridge-facing cabinet and the gallery aisle.
				_exhibit_felt_mesh(bay,"HatBrim",[
					Vector4(.21,.34,.29,.00),Vector4(.22,.56,.42,.05),
					Vector4(.25,.69,.51,.14),Vector4(.23,.69,.51,.14),
					Vector4(.19,.55,.42,.05),Vector4(.16,.34,.29,.00),Vector4(.21,.34,.29,.00),
				],felt,false)
				_exhibit_felt_mesh(bay,"HatCrown",[
					Vector4(.205,.405,.342,.00),Vector4(.35,.395,.331,.00),
					Vector4(.58,.351,.31,.024),Vector4(.66,.285,.257,.046),
					Vector4(.625,.139,.191,.075),Vector4(.592,.001,.001,.00),
				],felt,true)
				var ribbon:=_exhibit_cylinder(bay,"HatBand",Vector3(0,.266,0),.038,.340,.340,"wood",32,Vector3.UP)
				ribbon.scale=Vector3(1.20,1.0,1.02)
				ribbon.material_override=band
		if i==1:
			_mount_cinema_prop_display(bay)
		else:
			_add_gallery_specimen_contact(bay,&"CinemaPlinth")

func _build_cinema_coin_bag(bay:Node3D,gold:Material) -> void:
	var canvas:=StandardMaterial3D.new()
	canvas.albedo_color=Color("#855c39")
	canvas.roughness=.94
	var linen:=StandardMaterial3D.new()
	linen.albedo_color=Color("#c99961")
	linen.roughness=.82
	# Flatten the base and gather the covered canvas into a pinched neck.
	# Each folded ring shares its phase with the next; no smooth balloon silhouette.
	var bag:=SurfaceTool.new()
	bag.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS:=36
	var rings:Array[PackedVector3Array]=[]
	for layer:Vector4 in [
		Vector4(.160,.002,.002,-.16),Vector4(.160,.31,.29,-.16),
		Vector4(.205,.44,.36,-.17),Vector4(.323,.51,.405,-.19),
		Vector4(.466,.46,.385,-.15),Vector4(.591,.35,.297,-.10),
		Vector4(.681,.22,.187,-.065),Vector4(.736,.112,.105,-.038),
		Vector4(.767,.148,.136,-.021),Vector4(.849,.166,.150,-.008),
		Vector4(.846,.002,.002,-.008),
	]:
		var ring:=PackedVector3Array()
		for i in SEGMENTS:
			var angle:=TAU*float(i)/SEGMENTS
			var radius:=1.0+sin(angle*6.0+.35)*lerpf(.025,.135,smoothstep(.48,.74,layer.x))+sin(angle*3.0)*.043
			var lip:=sin(angle*7.0)*.014 if layer.x>.84 and layer.y>.008 else 0.0
			ring.append(Vector3(layer.w+cos(angle)*layer.y*radius,layer.x+lip,sin(angle)*layer.z*radius))
		rings.append(ring)
	for j in range(rings.size()-1):
		for i in SEGMENTS:
			var next:=(i+1)%SEGMENTS
			for point:Vector3 in [rings[j][i],rings[j][next],rings[j+1][next],rings[j][i],rings[j+1][next],rings[j+1][i]]:
				bag.add_vertex(point)
	bag.generate_normals()
	bag.index()
	var sack:=MeshInstance3D.new()
	sack.name="CoinBagCanvas"
	sack.mesh=bag.commit()
	sack.material_override=canvas
	bay.add_child(sack)
	var tie:=_exhibit_cylinder(bay,"CoinBagTie",Vector3(-.037,.741,0),.026,.133,.135,"wood",24,Vector3.UP)
	tie.material_override=linen
	var knot:=_exhibit_cylinder(bay,"CoinBagTieKnot",Vector3(-.161,.743,.029),.086,.023,.030,"wood",10,Vector3.BACK)
	knot.material_override=linen
	# Small visible gold pieces beside the bag tell the story without bars.
	for i in 7:
		var pile:Vector3=[Vector3(.40,.172,.18),Vector3(.56,.174,.22),Vector3(.49,.174,.36),
			Vector3(.69,.174,.33),Vector3(.64,.172,.48),Vector3(.43,.193,.19),Vector3(.49,.195,.37)][i]
		var coin:=_exhibit_cylinder(bay,"LooseGoldCoin",pile,.022,.071,.071,"warm",20,Vector3.UP)
		coin.material_override=gold

func _mount_cinema_prop_display(bay:Node3D) -> void:
	# The imported art stays visual only. A separate generic museum volume
	# fills its reserved shelf space without using the imported mesh.
	var exhibit := Node3D.new()
	exhibit.name="SalkovFilmPropDisplay"
	exhibit.process_mode=Node.PROCESS_MODE_DISABLED
	bay.add_child(exhibit)
	var prop: Node3D = preload("res://art/cinema/salkov_movie_prop_display.glb").instantiate() as Node3D
	if prop==null:
		exhibit.queue_free()
		return
	exhibit.add_child(prop)
	var bounds := AABB()
	var parts := 0
	# Lay the unchanged, display-only asset on its side using the exhibit
	# transform; compute bounds in that pose so its lowest face meets the table.
	var pose := Basis(Vector3.BACK,PI*.5)
	var into_exhibit := exhibit.global_transform.affine_inverse()
	for item: MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
		var aabb := Transform3D(pose,Vector3.ZERO)*(into_exhibit*item.global_transform)*item.get_aabb()
		bounds=aabb if parts==0 else bounds.merge(aabb)
		parts+=1
	if parts==0 or not bounds.has_volume():
		exhibit.queue_free()
		return
	# Preserve the approved physical display scale from the upright pose.
	var fit := minf(.98/bounds.size.x,minf(.50/bounds.size.z,.40/bounds.size.y))
	var center := bounds.get_center()
	exhibit.basis=pose.scaled(Vector3.ONE*fit)
	exhibit.position=Vector3(0,.161,0)-Vector3(center.x,bounds.position.y,center.z)*fit
	var extent:=bounds.size*fit
	_gallery_display_box(bay,"CinemaDisplayProtection",Vector3(0,.161+extent.y*.5,0),extent)

# Ring profile in display-local space: elevation, fore/aft half-length,
# width and rolled-side height. Crown rings lean into the center dent.
func _exhibit_felt_mesh(holder: Node3D,tag: String,profile: Array[Vector4],felt: Material,crown: bool) -> void:
	const SEGMENTS := 36
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for layer: Vector4 in profile:
		var ring := PackedVector3Array()
		for i in SEGMENTS:
			var angle := TAU*float(i)/SEGMENTS
			var side := pow(absf(sin(angle)),2.15)
			ring.append(Vector3(cos(angle)*layer.y,layer.x+layer.w*side,sin(angle)*layer.z))
		rings.append(ring)
	for row in rings.size()-1:
		for i in SEGMENTS:
			var next := (i+1)%SEGMENTS
			var a := rings[row][i]
			var b := rings[row+1][i]
			var c := rings[row+1][next]
			var d := rings[row][next]
			var triangles := [a,c,b,a,d,c] if crown else [a,b,c,a,c,d]
			for point: Vector3 in triangles:
				skin.add_vertex(point)
	skin.generate_normals()
	skin.index()
	var mesh := MeshInstance3D.new()
	mesh.name=tag
	mesh.mesh=skin.commit()
	mesh.material_override=felt
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mesh)

func _exhibit_cylinder(parent:Node3D,label:String,at:Vector3,length:float,front:float,back:float,finish:String,segments:=20,axis:=Vector3.LEFT) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=label
	var mesh:=CylinderMesh.new()
	mesh.height=length
	mesh.top_radius=front
	mesh.bottom_radius=back
	mesh.radial_segments=segments
	part.mesh=mesh
	part.material_override=_colors[finish]
	parent.add_child(part,true)
	part.position=at
	part.basis=Basis(Quaternion(Vector3.UP,axis))
	return part

func _build_utility_exhibit(parent:Node3D) -> void:
	var display:=Node3D.new()
	display.name="FieldUtilityExhibit"
	parent.add_child(display)
	display.position=Vector3(MUSEUM_EXHIBIT_X,11.0,29.0)
	# A separate fitted shelf leaves every original finish sample intact.
	_box(display,"UtilityShelf",Vector3(0,1.38,0),Vector3(3.5,.18,5.6),"frame",true)
	for z:float in [-2.2,2.2]:
		_box(display,"UtilityShelfLeg",Vector3(1.0,.65,z),Vector3(.34,1.30,.34),"frame",true)
	_box(display,"UtilityBackboard",Vector3(1.53,2.22,0),Vector3(.16,1.55,5.6),"rim",true)
	_box(display,"UtilityDisplayLight",Vector3(1.395,2.91,0),Vector3(.12,.10,5.2),"light")
	# The emissive strip is visible but does not light the three utility bays.
	_glow(display,Vector3(-.30,2.68,0),6.6,.66)
	for i in 3:
		var bay:=Node3D.new()
		bay.name=["FlashlightExhibit","OpticsExhibit","RadioExhibit"][i]
		display.add_child(bay)
		bay.position=Vector3(0,1.47,-1.8+float(i)*1.8)
		_box(bay,"PresentationPlinth",Vector3(0,.08,0),Vector3(2.65,.16,1.52),"rim",true)
		match i:
			0:
				_build_exhibit_flashlight(bay)
			1:
				var specimen := ExhibitOptics.specimen_model()
				specimen.position.y = .36
				bay.add_child(specimen)
			2:
				_build_exhibit_radio(bay)
		for part:Node in bay.find_children("*","MeshInstance3D",true,false):
			if not String(part.name).begins_with("PresentationPlinth"):
				(part as MeshInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Match the cinema exhibit's fitted visitor-facing plaques.
		var plaque:=_box(bay,"UtilityCaptionPlaque",Vector3(-1.345,.20,0),Vector3(.08,.28,1.50),"keel")
		plaque.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var caption:=Label3D.new()
		caption.name="UtilityCaption"
		caption.text=["FLASHLIGHT","BINOCULARS","FIELD RADIO"][i]
		caption.double_sided=false
		caption.no_depth_test=false
		caption.font_size=36
		caption.pixel_size=.007
		caption.modulate=Color("#dce9e7")
		caption.outline_size=2
		bay.add_child(caption)
		caption.position=plaque.position+Vector3.LEFT*.051
		caption.rotation.y=-PI*.5
		# Each bay is only 1.52 metres wide. Keep all three captions
		# within the plinth face even with a replacement font.
		SignFit.fit(caption,Vector2(1.40,.22))
		_add_gallery_specimen_contact(bay,&"PresentationPlinth")

func _add_gallery_specimen_contact(bay: Node3D, plinth_name: StringName) -> void:
	# Each stationary specimen group shares one fixed collider. Real mesh
	# triangles keep the sculpted overhangs and gaps, so no empty space
	# becomes impassable and the existing aisle/plinth solids are unchanged.
	var faces := PackedVector3Array()
	var in_bay := bay.global_transform.affine_inverse()
	for part: MeshInstance3D in bay.find_children("*","MeshInstance3D",true,false):
		if part.name==plinth_name or part.mesh==null:
			continue
		var transform := in_bay*part.global_transform
		for point: Vector3 in part.mesh.get_faces():
			faces.append(transform*point)
	if faces.is_empty():
		return
	var collision := ConcavePolygonShape3D.new()
	collision.set_faces(faces)
	# Include thin trim sheets and the rolled brim on either exposed side.
	collision.backface_collision=true
	var body := _body(bay,"FittedSpecimenContact")
	var shape := CollisionShape3D.new()
	shape.shape=collision
	body.add_child(shape)


func _build_exhibit_flashlight(bay:Node3D) -> void:
	# Separate machined surfaces are legible even under red station lighting.
	# All pieces are display-only and contained within the existing plinth.
	_exhibit_cylinder(bay,"FlashlightBody",Vector3(.04,.40,0),1.12,.18,.18,"frame",12)
	_exhibit_cylinder(bay,"FlashlightHead",Vector3(-.61,.40,0),.36,.27,.19,"panel",12)
	_exhibit_cylinder(bay,"FlashlightBezel",Vector3(-.80,.40,0),.11,.285,.275,"frame",12)
	_exhibit_cylinder(bay,"FlashlightLensLip",Vector3(-.861,.40,0),.035,.253,.253,"keel",20)
	_exhibit_cylinder(bay,"FlashlightGasket",Vector3(-.883,.40,0),.015,.227,.227,"warm",24)
	_exhibit_cylinder(bay,"FlashlightLens",Vector3(-.898,.40,0),.018,.200,.206,"thruster_glow",28)
	_exhibit_cylinder(bay,"FlashlightOpticCore",Vector3(-.912,.40,0),.014,.087,.097,"light",20)
	_exhibit_cylinder(bay,"FlashlightTailCap",Vector3(.65,.40,0),.14,.20,.20,"frame",12)
	_exhibit_cylinder(bay,"FlashlightTailSeal",Vector3(.716,.40,0),.036,.177,.177,"warm",12)
	_exhibit_cylinder(bay,"FlashlightTailButton",Vector3(.747,.40,0),.059,.106,.119,"keel",12)
	for k in 8:
		_exhibit_cylinder(bay,"FlashlightGripRing",Vector3(-.25+k*.103,.40,0),.028,.192,.192,"keel",12)
	for k in 3:
		_exhibit_cylinder(bay,"FlashlightCoolingFin",Vector3(-.60+k*.08,.40,0),.023,.266-k*.024,.266-k*.024,"frame",12)
	_box(bay,"FlashlightSwitchHousing",Vector3(-.30,.589,0),Vector3(.26,.064,.165),"keel")
	_box(bay,"FlashlightSwitch",Vector3(-.316,.628,0),Vector3(.164,.029,.113),"warm")
	for k in 3:
		_box(bay,"FlashlightSwitchTread",Vector3(-.36+k*.043,.645,0),Vector3(.013,.013,.087),"rim")
	_box(bay,"FlashlightClip",Vector3(.37,.572,.116),Vector3(.48,.043,.07),"warm")
	_box(bay,"FlashlightClipFoot",Vector3(.51,.535,.116),Vector3(.10,.075,.076),"frame")
	# Seat the large optic clear of the plinth and support both different
	# radii with bridges fitted to the actual rotated specimen meshes.
	for part:MeshInstance3D in bay.find_children("Flashlight*","MeshInstance3D",false,false):
		part.position.y+=.056
	for item:String in ["FlashlightBezel","FlashlightBody"]:
		var instrument:=bay.get_node(item) as MeshInstance3D
		var bounds: AABB = instrument.transform*instrument.get_aabb()
		var contact_y:=bounds.position.y+.004
		var plinth_top:=.160
		var x:=instrument.position.x if item=="FlashlightBezel" else .42
		_box(bay,"FlashlightCradle",Vector3(x,(contact_y+plinth_top)*.5,0),
			Vector3(.16,contact_y-plinth_top,.228),"frame")

func _build_exhibit_radio(bay:Node3D) -> void:
	_box(bay,"RadioBody",Vector3(0,.55,0),Vector3(.40,.78,.82),"keel")
	_box(bay,"RadioBackPlate",Vector3(.198,.55,0),Vector3(.07,.67,.73),"panel")
	_box(bay,"RadioFacePlate",Vector3(-.214,.552,0),Vector3(.08,.69,.72),"frame")
	_box(bay,"RadioFaceFrame",Vector3(-.262,.743,-.05),Vector3(.048,.25,.52),"rim")
	_box(bay,"RadioFace",Vector3(-.29,.743,-.05),Vector3(.018,.176,.443),"light")
	_box(bay,"RadioDisplayInset",Vector3(-.302,.744,-.05),Vector3(.01,.126,.397),"keel")
	for k in 5:
		var height:=.022+.012*k
		_box(bay,"RadioLevelBar",Vector3(-.309,.70+height*.5,-.179+k*.049),Vector3(.010,height,.024),"thruster_glow")
	_box(bay,"RadioPresetMark",Vector3(-.310,.748,.107),Vector3(.010,.027,.046),"light")
	_box(bay,"RadioSpeakerPanel",Vector3(-.263,.414,-.008),Vector3(.066,.32,.60),"rim")
	for k in 7:
		_box(bay,"RadioSpeakerSlot",Vector3(-.301,.311+k*.034,-.008),Vector3(.023,.014,.50),"keel")
	for z:float in [-.37,.37]:
		_box(bay,"RadioCornerGuard",Vector3(-.09,.545,z),Vector3(.39,.74,.098),"panel")
		for y:float in [.202,.888]:
			_box(bay,"RadioCornerCap",Vector3(-.13,y,z),Vector3(.35,.076,.11),"warm")
		for y:float in [.25,.65]:
			_exhibit_cylinder(bay,"RadioFaceFastener",Vector3(-.304,y,z),.032,.023,.023,"warm",8)
	for z:float in [-.23,.034]:
		_exhibit_cylinder(bay,"RadioTunerSeat",Vector3(-.075,.964,z),.047,.093,.093,"rim",12,Vector3.UP)
		_exhibit_cylinder(bay,"RadioDial",Vector3(-.075,1.015,z),.086,.072,.083,"warm",12,Vector3.UP)
		_box(bay,"RadioTunerTick",Vector3(-.107,1.06,z),Vector3(.060,.011,.010),"keel")
	_exhibit_cylinder(bay,"RadioAntennaSocket",Vector3(.095,.994,.275),.13,.071,.074,"frame",10,Vector3.UP)
	_exhibit_cylinder(bay,"RadioAntennaBase",Vector3(.095,1.144,.275),.20,.039,.043,"keel",10,Vector3.UP)
	_exhibit_cylinder(bay,"RadioAntenna",Vector3(.095,1.397,.275),.33,.018,.025,"warm",10,Vector3.UP)
	_exhibit_cylinder(bay,"RadioAntennaTip",Vector3(.095,1.573,.275),.052,.027,.027,"frame",10,Vector3.UP)
	for z:float in [-.28,-.10]:
		_box(bay,"RadioHandleFoot",Vector3(.149,.990,z),Vector3(.065,.145,.047),"frame")
	_box(bay,"RadioCarryHandle",Vector3(.149,1.056,-.19),Vector3(.091,.047,.232),"warm")

func _port_rooms() -> void:
	var n:=_parent("PortTraining")
	var rooms:=["Tutorial","PressureHall","SentryFoundry"]
	for i in rooms.size():
		var first_part:=n.get_child_count()
		var z:float=[60.,35.,-35.][i]
		_box(n,rooms[i]+"Roof",Vector3(-100,18.1,z),Vector3(27.7,.72,22.7),"panel",true)
		_box(n,rooms[i]+"ExteriorGlass",Vector3(-113.4,14.4,z),Vector3(.27,6.8,22.17),"glass",true)
		# Give each of the three existing outer training panes the same
		# readable structural profile as the gallery. The steel projects
		# 6 cm beyond each glass face; match the exposed solid profile.
		_box(n,"TrainingExteriorWindowSill",Vector3(-113.4,11.09,z),Vector3(.39,.18,22.17),"frame",true)
		_box(n,"TrainingExteriorWindowHeader",Vector3(-113.4,17.71,z),Vector3(.39,.18,22.17),"frame",true)
		for offset:float in [-10.93,0.0,10.93]:
			_box(n,"TrainingExteriorWindowMullion",Vector3(-113.4,14.4,z+offset),Vector3(.39,6.44,.22),"frame",true)
		for dz: float in [-11.,11.]:
			# Both facing bulkheads open to one enclosed combat sim. Leave
			# the original upper planes and the two exterior entries intact.
			if (i==0 and dz<0) or (i==1 and dz>0):
				# Keep the continuous overhead seal but open the paired
				# standing-height dividers across the outboard lane.
				_box(n,rooms[i]+"LinkHeader",Vector3(-100,16.56,z+dz),Vector3(27.0,2.48,.38),"panel",true)
			elif i==1 and dz<0.0:
				# Marked aisle-side garage, independent of the glazed east face.
				for side:float in [-1.0,1.0]:
					_box(n,"CenterBaySideGaragePier",Vector3(-100.0+side*9.275,14.4,z+dz),Vector3(8.45,6.8,.38),"panel",true)
			else:
				_box(n,rooms[i]+"SideWall",Vector3(-100,14.4,z+dz),Vector3(27,6.8,.38),"panel",true)
		for dz: float in [-8.,8.]:
			_box(n,rooms[i]+"EntryWing",Vector3(-87,14.4,z+dz),Vector3(.50,6.8,6.0),"glass",true)
		_box(n,rooms[i]+"Bench",Vector3(-107.7,11.6,z),Vector3(6,1.2,4.5),"wood",true)
		_box(n,rooms[i]+"Lintel",Vector3(-87,17.21,z),Vector3(.45,.70,10),"panel",true)
		# A fitted cap closes the small slot between each existing lintel
		# and the underside of its roof without lowering the opening.
		_box(n,rooms[i]+"LintelCap",Vector3(-87,17.65,z),Vector3(.45,.18,10),"frame",true)
		if i==0:
			# Glaze the marked oversized opening, retaining a centered
			# 3.6 m pedestrian route and the previously removed shutter.
			for side:float in [-1.0,1.0]:
				var center_z:=z+side*3.4
				_box(n,"TutorialPortalGlass",Vector3(-87,13.93,center_z),Vector3(.50,5.86,3.2),"glass",true)
				_box(n,"TutorialPortalSill",Vector3(-87,11.18,center_z),Vector3(.64,.36,3.2),"frame",true)
				_box(n,"TutorialPortalJamb",Vector3(-87,14.11,z+side*1.88),Vector3(.64,5.50,.16),"frame",true)
				_box(n,"TutorialOuterMullion",Vector3(-87,14.11,z+side*5.0),Vector3(.64,5.50,.16),"frame",true)
			_box(n,"TutorialPortalTransom",Vector3(-87,15.63,z),Vector3(.50,2.46,3.6),"glass",true)
			_box(n,"TutorialPortalHeader",Vector3(-87,14.46,z),Vector3(.64,.12,3.6),"frame",true)
		if i==1:
			# The former middle garage opening meets the two 6 m wings at
			# z +/-5 exactly. An extra 8 cm per end caused coplanar glass.
			_box(n,"SharedRoomEntryInfill",Vector3(-87,14.4,z),Vector3(.50,6.8,10.0),"glass",true)
			_box(n,"SharedRoomGlazingSill",Vector3(-87,11.29,z),Vector3(.65,.58,22.0),"frame",true)
			_box(n,"SharedRoomGlazingHeader",Vector3(-87,17.64,z),Vector3(.65,.30,22.0),"frame",true)
			for edge_z:float in [z-11.0,z-5.0,z,z+5.0,z+11.0]:
				_box(n,"SharedRoomGlazingMullion",Vector3(-87,14.535,edge_z),Vector3(.63,5.91,.22),"frame",true)
		# Bridge the 45 mm gap between the lens and roof underside with
		# a shallow steel seat, without changing light position or output.
		_box(n,rooms[i]+"CeilingLightSeat",Vector3(-100,17.7175,z),Vector3(10.12,.055,.49),"frame",true)
		_box(n,rooms[i]+"CeilingLight",Vector3(-100,17.63,z),Vector3(10.0,.13,.39),"light",true)
		_glow(n,Vector3(-101,16,z),12,.8)
		_batch_training_trim(n,first_part,"TrainingGlazingBatch"+str(i))
		_batch_training_panels(n,first_part,"TrainingPanelBatch"+str(i))
	var link:=Node3D.new()
	link.name="CombatSimConnection"
	n.add_child(link)
	# Separate spans meet at their own exact adjoining face planes.
	# Previously a single 3.12m length overlapped both roofs and panes.
	_box(link,"LinkRoof",Vector3(-100.0,18.10,47.50),Vector3(27.7,.72,2.30),"panel",true)
	_box(link,"LinkExteriorGlass",Vector3(-113.4,14.4,47.50),Vector3(.27,6.8,2.83),"glass",true)
	_box(link,"TrainingExteriorWindowSill",Vector3(-113.4,11.09,47.50),Vector3(.39,.18,2.83),"frame",true)
	_box(link,"TrainingExteriorWindowHeader",Vector3(-113.4,17.71,47.50),Vector3(.39,.18,2.83),"frame",true)
	# The short connector was an opaque interruption between the two
	# fixed entrance windows. Match their thickness, plane and tint.
	_box(link,"LinkEntryInfill",Vector3(-87.0,14.4,47.50),Vector3(.50,6.8,3.0),"glass",true)
	_box(link,"LinkEntryGlazingSill",Vector3(-87.0,11.29,47.50),Vector3(.65,.58,3.0),"frame",true)
	_box(link,"LinkEntryGlazingHeader",Vector3(-87.0,17.64,47.50),Vector3(.65,.30,3.0),"frame",true)
	_box(link,"LinkEntryGlazingMullion",Vector3(-87.0,14.535,49.0),Vector3(.63,5.91,.22),"frame",true)
	_box(link,"LinkCeilingLightSeat",Vector3(-103.50,17.7175,47.50),Vector3(3.82,.055,.50),"frame",true)
	_box(link,"LinkCeilingLight",Vector3(-103.50,17.63,47.50),Vector3(3.7,.13,.4),"light",true)
	# A dogleg breaks the line from the training route into the live lane.
	# The overlap with the portal sightline is deliberate; both flanks
	# remain open and the connecting centerline has walkable clearance.
	_box(link,"LiveLaneBaffle",Vector3(-103.50,12.60,41.45),Vector3(7.5,3.2,.48),"panel",true)
	_batch_training_trim(link,0,"TrainingGlazingBatch3")
	_batch_training_panels(link,0,"TrainingPanelBatch3")

func _batch_training_trim(parent:Node3D,first_part:int,label_:String) -> void:
	# A single static surface per room retains independent room culling.
	# Keep the individual non-rendering source nodes for geometry checks.
	# Glass, collision, lenses and any dynamic finishes are not batched.
	var builder:=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts:Array[MeshInstance3D]=[]
	for i in range(first_part,parent.get_child_count()):
		var part:=parent.get_child(i) as MeshInstance3D
		if part==null or not _fixed_glazing_trim(String(part.name)):
			continue
		builder.append_from(part.mesh,0,part.transform)
		parts.append(part)
	if parts.is_empty():
		return
	var batch:=MeshInstance3D.new()
	batch.name=label_
	batch.mesh=builder.commit()
	batch.material_override=parts[0].material_override
	batch.set_meta(&"source_part_count",parts.size())
	parent.add_child(batch)
	for part:MeshInstance3D in parts:
		part.hide()

func _batch_training_panels(parent:Node3D,first_part:int,label_:String) -> void:
	# The roof, structural wall panels and lintels share one opaque
	# world-projected finish. Keep their independent collision shapes
	# and leave transparent glass and animated fixtures unmerged.
	var builder:=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts:Array[MeshInstance3D]=[]
	for i in range(first_part,parent.get_child_count()):
		var part:=parent.get_child(i) as MeshInstance3D
		if part==null or not part.visible or part.material_override!=_colors["panel"]:
			continue
		builder.append_from(part.mesh,0,part.transform)
		parts.append(part)
	if parts.size()<2:
		return
	var batch:=MeshInstance3D.new()
	batch.name=label_
	batch.mesh=builder.commit()
	batch.material_override=_colors["panel"]
	batch.set_meta(&"source_part_count",parts.size())
	parent.add_child(batch)
	for part:MeshInstance3D in parts:
		part.hide()

func _port_profile() -> void:
	var n:=_parent("ContinuousPortRoofAndGlazedTrainingElevation")
	# Flat top follows the port keel perimeter; its center slot is the
	# real lift opening, not a continuous plate over the moving car.
	var top:=PORT_ROOF_Y
	var spans:Array[PackedVector3Array]=[
		PackedVector3Array([Vector3(-67,top,-99),Vector3(-83,top,-108),Vector3(-115,top,-88),Vector3(-67,top,-88)]),
		PackedVector3Array([Vector3(-67,top,-88),Vector3(-115,top,-88),Vector3(-115,top,-PORT_SHAFT_HALF_Z),Vector3(-67,top,-PORT_SHAFT_HALF_Z)]),
		PackedVector3Array([Vector3(-67,top,PORT_SHAFT_HALF_Z),Vector3(-115,top,PORT_SHAFT_HALF_Z),Vector3(-115,top,77),Vector3(-67,top,77)]),
		PackedVector3Array([Vector3(-67,top,77),Vector3(-115,top,77),Vector3(-104,top,94.8),Vector3(-78,top,94.8)]),
		PackedVector3Array([Vector3(-67,top,-PORT_SHAFT_HALF_Z),Vector3(PORT_SHAFT_MAX_X,top,-PORT_SHAFT_HALF_Z),Vector3(PORT_SHAFT_MAX_X,top,PORT_SHAFT_HALF_Z),Vector3(-67,top,PORT_SHAFT_HALF_Z)]),
		PackedVector3Array([Vector3(PORT_SHAFT_MIN_X,top,-PORT_SHAFT_HALF_Z),Vector3(-115,top,-PORT_SHAFT_HALF_Z),Vector3(-115,top,PORT_SHAFT_HALF_Z),Vector3(PORT_SHAFT_MIN_X,top,PORT_SHAFT_HALF_Z)]),
	]
	# Keep the roof's top datum and central lift slot. Close the two
	# skins with a 24cm fascia only around the true perimeter and shaft,
	# not along the internal edges between the six spans.
	var drop:=Vector3.DOWN*.24
	var roof:=_surface()
	roof.set_smooth_group(-1)
	for face:PackedVector3Array in spans:
		_quad(roof,face[0],face[1],face[2],face[3])
		_quad(roof,face[0]+drop,face[3]+drop,face[2]+drop,face[1]+drop)
	var shaft:=PackedVector2Array([Vector2(PORT_SHAFT_MAX_X,-PORT_SHAFT_HALF_Z),Vector2(PORT_SHAFT_MAX_X,PORT_SHAFT_HALF_Z),Vector2(PORT_SHAFT_MIN_X,PORT_SHAFT_HALF_Z),Vector2(PORT_SHAFT_MIN_X,-PORT_SHAFT_HALF_Z)])
	for outline:PackedVector2Array in [_port_roof_outline,shaft]:
		for i in outline.size():
			var start:=Vector3(outline[i].x,top,outline[i].y)
			var end:=Vector3(outline[(i+1)%outline.size()].x,top,outline[(i+1)%outline.size()].y)
			_quad(roof,start,start+drop,end+drop,end)
	_finish(n,"PortFlushUpperDeck",roof,"floor",true)
	var rear:=_surface()
	rear.set_smooth_group(-1)
	var ra:=Vector3(-83,top,-108)
	var rb:=Vector3(-110,top,-99)
	var rc:=Vector3(-115,top,-88)
	_tri(rear,ra,rb,rc)
	_tri(rear,ra+drop,rc+drop,rb+drop)
	_finish(n,"ChamferedSternShoulder",rear,"floor",true)
	# A narrow inboard support rhythm gives the long port roof a visible
	# load path. The two ties meet its exact soffit, and the posts land
	# on the physical deck outside the established pedestrian centerline.
	# Leave a sixteen-metre gap around the lower skybridge and lift access.
	const PORT_EDGE_SUPPORT_X := -67.65
	const PORT_EDGE_TIE_HEIGHT := .38
	var tie_top := PORT_ROOF_Y-.24
	var post_top := tie_top-PORT_EDGE_TIE_HEIGHT
	for section:Vector2 in [Vector2(-88,-8),Vector2(8,77)]:
		_box(n,"PortInboardRoofTie",Vector3(PORT_EDGE_SUPPORT_X,tie_top-PORT_EDGE_TIE_HEIGHT*.5,(section.x+section.y)*.5),
			Vector3(.58,PORT_EDGE_TIE_HEIGHT,section.y-section.x),"frame",true)
	for station:float in [-84,-72,-60,-48,-36,-24,-12,12,24,36,48,60,72]:
		_box(n,"PortInboardRoofPost",Vector3(PORT_EDGE_SUPPORT_X,(DECK_Y+post_top)*.5,station),
			Vector3(.42,post_top-DECK_Y,.42),"frame",true)
	# Seat the two terminal panes against full-height end posts. Their
	# outer faces align with the roof tie end planes; no unsupported
	# glass edge or extra obstruction extends beyond the covered deck.
	for station:float in [-87.79,76.79]:
		_box(n,"PortGalleryTerminalPost",Vector3(PORT_EDGE_SUPPORT_X,(DECK_Y+post_top)*.5,station),
			Vector3(.42,post_top-DECK_Y,.42),"frame",true)
	# Retain the existing short approach pane next to the central opening.
	# The adjacent race-support bay is now fitted around the solid support.
	for bay:Vector2 in [Vector2(-11.79,-8.0)]:
		var center_z:float=(bay.x+bay.y)*.5
		var pane_height:float=post_top-DECK_Y
		_box(n,"PortApproachWindow",Vector3(PORT_EDGE_SUPPORT_X,(DECK_Y+post_top)*.5,center_z),Vector3(.20,pane_height,bay.y-bay.x),"glass",true)
		_box(n,"PortApproachWindowSill",Vector3(PORT_EDGE_SUPPORT_X,DECK_Y+.16,center_z),Vector3(.33,.32,bay.y-bay.x),"frame",true)
		_box(n,"PortApproachWindowHeader",Vector3(PORT_EDGE_SUPPORT_X,post_top-.09,center_z),Vector3(.33,.18,bay.y-bay.x),"frame",true)
	# Extend the sheltered gallery between existing posts, with fitted
	# transparent infill. Preserve the 16 m central access slot.
	for bay:Vector2 in [Vector2(-87.58,-84.21),Vector2(-83.79,-72.21),Vector2(-71.79,-60.21),Vector2(-59.79,-48.21),Vector2(-47.79,-36.21),Vector2(-35.79,-24.21),Vector2(8.0,11.79),Vector2(24.21,35.79),Vector2(36.21,47.79),Vector2(48.21,59.79),Vector2(60.21,71.79),Vector2(72.21,76.58)]:
		var center_z:float=(bay.x+bay.y)*.5
		var pane_height:float=post_top-DECK_Y
		var span:float=bay.y-bay.x
		_box(n,"PortInboardGalleryPane",Vector3(PORT_EDGE_SUPPORT_X,(DECK_Y+post_top)*.5,center_z),Vector3(.20,pane_height,span),"glass",true)
		_box(n,"PortInboardGallerySill",Vector3(PORT_EDGE_SUPPORT_X,DECK_Y+.16,center_z),Vector3(.33,.32,span),"frame",true)
		_box(n,"PortInboardGalleryHeader",Vector3(PORT_EDGE_SUPPORT_X,post_top-.09,center_z),Vector3(.33,.18,span),"frame",true)
	# The two sloped race supports cross this glazing plane at z=±18.
	# Calculate the swept opening across the pane thickness, instead of
	# intersecting the steel with a single full-height transparent box.
	var truss_foot:=Vector2(-73.0,DECK_Y+1.0)
	var truss_top:=Vector2(-47.0,TRACK_Y-4.0)
	var truss_run:Vector2=truss_top-truss_foot
	var rise_per_m:float=truss_run.y/truss_run.x
	var crossing_y:float=truss_foot.y+(PORT_EDGE_SUPPORT_X-truss_foot.x)*rise_per_m
	var cut_half_y:float=.775*truss_run.length()/absf(truss_run.x)+.1*absf(rise_per_m)+.025
	var cut_half_z:float=2.35*.5+.025
	var cut_low:float=crossing_y-cut_half_y
	var cut_high:float=crossing_y+cut_half_y
	for station:float in [-18.0,18.0]:
		var bay_start:float=station-5.79
		var bay_end:float=station+5.79
		var cut_start:float=station-cut_half_z
		var cut_end:float=station+cut_half_z
		for rect:Vector4 in [Vector4(bay_start,cut_start,DECK_Y,post_top),Vector4(cut_end,bay_end,DECK_Y,post_top),Vector4(cut_start,cut_end,DECK_Y,cut_low),Vector4(cut_start,cut_end,cut_high,post_top)]:
			_box(n,"PortTrussGlazing",Vector3(PORT_EDGE_SUPPORT_X,(rect.z+rect.w)*.5,(rect.x+rect.y)*.5),Vector3(.20,rect.w-rect.z,rect.y-rect.x),"glass",true)
		# Thin metal trim conceals the clearance around the angled steel.
		# Match the narrow exposed trim as well as the glazing and support.
		for level:float in [cut_low,cut_high]:
			_box(n,"PortTrussOpeningTrim",Vector3(PORT_EDGE_SUPPORT_X,level,station),Vector3(.28,.16,2.0*cut_half_z+.12),"frame",true)
		for edge:float in [cut_start,cut_end]:
			_box(n,"PortTrussOpeningTrim",Vector3(PORT_EDGE_SUPPORT_X,crossing_y,edge),Vector3(.28,cut_high-cut_low,.16),"frame",true)
		_box(n,"PortTrussBaySill",Vector3(PORT_EDGE_SUPPORT_X,DECK_Y+.16,station),Vector3(.33,.32,11.58),"frame",true)
		_box(n,"PortTrussBayHeader",Vector3(PORT_EDGE_SUPPORT_X,post_top-.09,station),Vector3(.33,.18,11.58),"frame",true)
	# Match the full straight roof span (-88 to 77) instead of leaving
	# the last three metres at the stern without glazing or framing.
	const GLAZING_STERN := -88.0
	const GLAZING_BOW := 77.0
	# One continuous plan fixes all three chamfer joins. Each pane and
	# both rails meet the same bisector instead of overlapping boxes.
	var glazing_plan:Array[Vector3]=[
		Vector3(-83,0,-108),Vector3(-110,0,-99),Vector3(-115,0,GLAZING_STERN),
		Vector3(-115,0,GLAZING_BOW),Vector3(-104,0,94.8)]
	var prefixes:Array[String]=["PortSternInner","PortSternOuter","IntegratedOutboard","PortBow"]
	for segment:int in range(glazing_plan.size()-1):
		var start:=glazing_plan[segment]
		var end:=glazing_plan[segment+1]
		var normal:Vector3=(end-start).normalized().cross(Vector3.UP)
		var start_miter:=normal if segment==0 else _rim_corner(glazing_plan[segment-1],start,end)
		var end_miter:=normal if segment==glazing_plan.size()-2 else _rim_corner(start,end,glazing_plan[segment+2])
		var label_:String=prefixes[segment]
		var glass_label:="IntegratedOutboardTrainingGlass" if segment==2 else label_+"Glass"
		_port_glazing_section(n,glass_label,start,end,start_miter,end_miter,14.92,.21,7.30,"glass",segment==0,segment==3)
		_port_glazing_section(n,label_+"Brow",start,end,start_miter,end_miter,
			(PORT_GLAZING_BROW_TOP+PORT_GLAZING_BROW_BOTTOM)*.5,.63,PORT_GLAZING_BROW_TOP-PORT_GLAZING_BROW_BOTTOM,"frame",segment==0,segment==3)
		_port_glazing_section(n,label_+"Sill",start,end,start_miter,end_miter,
			(PORT_GLAZING_SILL_TOP+PORT_GLAZING_SILL_BOTTOM)*.5,.71,PORT_GLAZING_SILL_TOP-PORT_GLAZING_SILL_BOTTOM,"frame",segment==0,segment==3)
	# Fit the entire framing rhythm between the actual sill and brow,
	# using one bisected profile at each shared corner. The former
	# straight and chamfered runs both placed posts at the stern join.
	const FRAME_BOTTOM := PORT_GLAZING_SILL_TOP
	const FRAME_TOP := PORT_GLAZING_BROW_BOTTOM
	var frame_size:=Vector3(.33,FRAME_TOP-FRAME_BOTTOM,.34)
	var frame_y:float=(FRAME_TOP+FRAME_BOTTOM)*.5
	var frame_labels:Array[String]=["PortSternInnerMullion","PortSternOuterMullion","TrainingElevationMullion","PortBowMullion"]
	for segment:int in range(glazing_plan.size()-1):
		var start:=glazing_plan[segment]
		var end:=glazing_plan[segment+1]
		var direction:Vector3=(end-start).normalized()
		var divisions:=21 if segment==2 else maxi(1,ceili(start.distance_to(end)/7.71))
		for i in range(divisions+1):
			# The preceding run owns the shared end post.
			if segment>0 and i==0:
				continue
			var at:=start.lerp(end,float(i)/divisions)
			var frame_axis:=direction
			if i==divisions and segment+2<glazing_plan.size():
				frame_axis=(direction+(glazing_plan[segment+2]-end).normalized()).normalized()
			var orientation:=Basis(Vector3.UP,atan2(frame_axis.x,frame_axis.z))
			# The .33 m frame extends past the .21 m pane. Match the
			# physical profile, including the bisected corner orientations.
			_box(n,frame_labels[segment],at+Vector3.UP*frame_y,frame_size,"frame",true,orientation)
			if segment==2 and i%3==1:
				_box(n,"TrainingWarmWindowStrip",at+Vector3(.23,16.88,0),Vector3(.12,.08,3.7),"light")

func _bow_header_span(parent:Node3D,label_:String,start:Vector3,end:Vector3,start_miter:Vector3,end_miter:Vector3,cap_start:bool,cap_end:bool) -> void:
	_bow_frame_span(parent,label_,start,end,start_miter,end_miter,cap_start,cap_end,17.63,.32,.22,true)

func _bow_frame_span(parent:Node3D,label_:String,start:Vector3,end:Vector3,start_miter:Vector3,end_miter:Vector3,cap_start:bool,cap_end:bool,center_y:float,width:float,height:float,solid:bool,finish:="frame") -> void:
	var axis:=end-start
	var orientation:=Basis(Vector3.UP,atan2(axis.x,axis.z))
	var midpoint:=(start+end)*.5
	var inverse:=orientation.inverse()
	var surface:=_surface()
	surface.set_smooth_group(-1)
	var at:=Vector3(midpoint.x,center_y,midpoint.z)
	var body:StaticBody3D=null
	if solid:
		body=_body(parent,label_+"Body")
		body.position=at
		body.basis=orientation
	_rim_span(surface,inverse*(start-midpoint)+Vector3.DOWN*height*.5,inverse*(end-midpoint)+Vector3.DOWN*height*.5,
		inverse*start_miter*width*.5,inverse*end_miter*width*.5,height,cap_start,cap_end,body)
	if body!=null:
		body.get_child(0).set_meta(&"hub_polish_kind",&"window" if finish=="glass" else &"wall")
	surface.generate_normals()
	var mesh:=MeshInstance3D.new()
	mesh.name=label_
	mesh.mesh=surface.commit()
	mesh.material_override=_authored_hull_finish(label_,finish)
	if finish=="glass":
		# The miter extends the longitudinal AABB beyond the nominal span.
		# Fittings use the original centerline envelope, not that extension.
		mesh.set_meta(&"glazing_datum_size",Vector3(width,height,axis.length()))
	parent.add_child(mesh,true)
	mesh.position=at
	mesh.basis=orientation

func _port_glazing_section(parent:Node3D,label:String,start:Vector3,end:Vector3,start_miter:Vector3,end_miter:Vector3,center_y:float,width:float,height:float,finish:String,cap_start:bool,cap_end:bool) -> void:
	var axis:=end-start
	var orientation:=Basis(Vector3.UP,atan2(axis.x,axis.z))
	var midpoint:=(start+end)*.5
	var at:=midpoint+Vector3.UP*center_y
	var inverse:=orientation.inverse()
	var body:=_body(parent,label+"Body")
	body.position=at
	body.basis=orientation
	var surface:=_surface()
	surface.set_smooth_group(-1)
	var low:=Vector3.DOWN*height*.5
	_rim_span(surface,inverse*(start-midpoint)+low,inverse*(end-midpoint)+low,
		inverse*start_miter*width*.5,inverse*end_miter*width*.5,height,cap_start,cap_end,body)
	var collider:=body.get_child(0) as CollisionShape3D
	collider.set_meta(&"hub_polish_kind",&"window" if finish=="glass" else &"wall")
	_finish(parent,label,surface,finish)
	var mesh:=parent.get_node(label) as MeshInstance3D
	mesh.position=at
	mesh.basis=orientation

# The race ring is a 128-sided polygon, not a mathematically smooth
# circle. Use its exact vertices and linear chords for the landing joint.
static func _upper_track_edge_x(z:float) -> float:
	var dz:=absf(z)
	var step:=TAU/128.0
	var z1:=ROAD_OUTER*sin(step)
	var z2:=ROAD_OUTER*sin(step*2.0)
	var x1:=-ROAD_OUTER*cos(step)
	var x2:=-ROAD_OUTER*cos(step*2.0)
	if dz<=z1:
		return lerpf(-ROAD_OUTER,x1,dz/z1)
	return lerpf(x1,x2,(dz-z1)/(z2-z1))

func _upper_landing(parent:Node3D) -> void:
	const START_X:float=-85.12
	const HALF_WIDTH:float=4.15
	var z1:=ROAD_OUTER*sin(TAU/128.0)
	var sections:Array[float]=[-HALF_WIDTH,-z1,0.0,z1,HALF_WIDTH]
	var deck:=_surface()
	deck.set_smooth_group(-1)
	var drop:=Vector3.DOWN*.86
	var perimeter:Array[Vector3]=[Vector3(START_X,TRACK_Y,-HALF_WIDTH)]
	for z:float in sections:
		perimeter.append(Vector3(_upper_track_edge_x(z),TRACK_Y,z))
	perimeter.append(Vector3(START_X,TRACK_Y,HALF_WIDTH))
	for i in range(sections.size()-1):
		var p:=Vector3(START_X,TRACK_Y,sections[i])
		var q:=Vector3(_upper_track_edge_x(sections[i]),TRACK_Y,sections[i])
		var r:=Vector3(_upper_track_edge_x(sections[i+1]),TRACK_Y,sections[i+1])
		var s:=Vector3(START_X,TRACK_Y,sections[i+1])
		_quad(deck,p,q,r,s)
		_quad(deck,p+drop,s+drop,r+drop,q+drop)
	for i in perimeter.size():
		var p:=perimeter[i]
		var q:=perimeter[(i+1)%perimeter.size()]
		_quad(deck,p,p+drop,q+drop,q)
	_finish(parent,"UpperLanding",deck,"frame",true)
	# Match the adjacent outer guard's height and clip each rail end to
	# the very same chord, instead of projecting onto the racetrack.
	var rail:=_surface()
	rail.set_smooth_group(-1)
	var body:=_body(parent,"UpperLandingRailBody")
	for side:float in [-1.0,1.0]:
		var z:=side*5.4*.766
		var low:=Vector3(_upper_track_edge_x(z-.155),TRACK_Y,z-.155)
		var high:=Vector3(_upper_track_edge_x(z+.155),TRACK_Y,z+.155)
		var end:Vector3=(low+high)*.5
		_rim_span(rail,Vector3(START_X,TRACK_Y,z),end,Vector3.BACK*.155,(high-low)*.5,TRACK_BARRIER_HEIGHT,true,true,body)
	_finish(parent,"UpperLandingRail",rail,"frame")

func _lift_tower() -> void:
	var n:=_parent("PortGlassLift")
	_box(n,"LiftCrown",Vector3(-86.5,32.78,0),Vector3(13,1.10,11.5),"panel",true)
	_upper_landing(n)
	for i in 4:
		var x:float=-86.5+(-5.8 if i%2==0 else 5.8)
		var z:float=-5.4 if i<2 else 5.4
		_box(n,"LiftTowerPost",Vector3(x,22,z),Vector3(.43,22,.43),"frame",true)
	# Fixed interior wayfinding above the ground-deck approach. The rear
	# face of the new header meets the two inboard posts; short mounts
	# attach the readable plaque without changing the passenger volume.
	var label_basis:=Basis(Vector3.UP,PI*.5)
	_box(n,"SkywayLiftCaptionRail",Vector3(-80.40,15.10,0),Vector3(10.8,.19,.17),"frame",true,label_basis)
	for offset:float in [-1.12,1.12]:
		_box(n,"SkywayLiftCaptionMount",Vector3(-80.27,15.10,offset),Vector3(.17,.24,.09),"rim",true,label_basis)
	var plaque:=_box(n,"SkywayLiftCaptionPanel",Vector3(-80.185,15.10,0),Vector3(3.35,.64,.08),"keel",true,label_basis)
	var sign:=Label3D.new()
	sign.name="SkywayLiftCaption"
	sign.text="SKYWAY LIFT"
	sign.font_size=48
	sign.pixel_size=.009
	sign.outline_size=4
	sign.modulate=Color("#e5c491")
	sign.no_depth_test=false
	sign.double_sided=false
	n.add_child(sign)
	sign.basis=plaque.basis
	sign.position=plaque.position+plaque.basis.z*.051
	SignFit.fit(sign,Vector2(3.10,.48))
	# The two landings share the exact same fixed and moving gate datums.
	const SHAFT_SIDE_Z := 5.40
	const SHAFT_SIDE_GLASS := .20
	const GATE_X := -84.90
	const GATE_DEPTH := .21
	const GATE_HEIGHT := 2.52
	const GATE_HALF_WIDTH := 4.08
	for z: float in [-SHAFT_SIDE_Z,SHAFT_SIDE_Z]:
		_box(n,"FullHeightLiftGlass",Vector3(-86.5,22,z),Vector3(11.6,22,SHAFT_SIDE_GLASS),"glass",true)
	# Outer pane and gate returns terminate at the inside faces of the
	# side panes rather than laying coplanar transparent geometry over them.
	const INNER_GLASS_Z := SHAFT_SIDE_Z-SHAFT_SIDE_GLASS*.5
	_box(n,"OuterGlazing",Vector3(-92.3,22,0),Vector3(.22,22,INNER_GLASS_Z*2.0),"glass",true)
	for y:float in [14.7,19.7,24.7,29.7]:
		for z:float in [-5.43,5.43]:
			_box(n,"LiftFloorBand",Vector3(-86.5,y,z),Vector3(12.01,.27,.31),"frame",true)
	# A closed landing gate used to leave a 1.22 m opening on either
	# side, wide enough to pass a standing player. Fixed steel returns
	# close those bypasses without entering the cabin's travel envelope
	# or reducing the existing 8.16 m central boarding clearance.
	const RETURN_WIDTH := INNER_GLASS_Z-GATE_HALF_WIDTH
	const RETURN_CENTER := (INNER_GLASS_Z+GATE_HALF_WIDTH)*.5
	for y:float in [DECK_Y,TRACK_Y]:
		for side:float in [-1.0,1.0]:
			var steel_return:=_box(n,"LiftGateSideReturn",Vector3(GATE_X,y+GATE_HEIGHT*.5,side*RETURN_CENTER),
				Vector3(GATE_DEPTH,GATE_HEIGHT,RETURN_WIDTH),"frame",true)
			if y==TRACK_Y:
				# The return trip is identified on the fixed frame, not
				# the moving glass gate or an overhead panel out of view.
				var route:=Label3D.new()
				route.name="UpperLiftCaption" if side>0.0 else "UpperAtriumCaption"
				route.text="SKYWAY\nLIFT" if side>0.0 else "TO\nATRIUM"
				route.font_size=54
				route.pixel_size=.0065
				route.outline_size=2
				route.modulate=Color("#f5dcae")
				route.double_sided=false
				route.no_depth_test=false
				n.add_child(route)
				route.basis=Basis(Vector3.UP,PI*.5)
				route.position=steel_return.position+Vector3(GATE_DEPTH*.5+.012,.36,side*.105)
				SignFit.fit(route,Vector2(.94,.83))
			# An inset-height illuminated edge makes the fixed frame legible
			# even while the pale glass gate is open. The steel owns collision.
			_box(n,"LiftGateReturnLens",Vector3(GATE_X+GATE_DEPTH*.5+.005,y+GATE_HEIGHT*.5,side*(GATE_HALF_WIDTH+.18)),
				Vector3(.012,GATE_HEIGHT-.40,.07),"light")
	# The gate closes the pedestrian aperture, not the whole front of
	# the shaft. Fit glazed transoms above both apertures so a jump or
	# mantle cannot enter the undocked shaft over a closed gate. Their
	# rear face is ahead of the moving car header at x = -84.345.
	const CROWN_UNDERSIDE := 32.23
	for landing: float in [DECK_Y,TRACK_Y]:
		var sill := landing+GATE_HEIGHT
		var cap := TRACK_Y if landing==DECK_Y else CROWN_UNDERSIDE
		var name_suffix := "Lower" if landing==DECK_Y else "Upper"
		_box(n,name_suffix+"LiftFrontTransom",Vector3(LIFT_SHAFT_TRANSOM_X,(sill+cap)*.5,0),
			Vector3(LIFT_SHAFT_TRANSOM_DEPTH,cap-sill,INNER_GLASS_Z*2.0),"glass",true)
	var gate_size := Vector3(GATE_DEPTH,GATE_HEIGHT,GATE_HALF_WIDTH*2.0)
	_upper_warning=_box(n,"UpperLiftGate",Vector3(GATE_X,TRACK_Y+GATE_HEIGHT*.5,0),gate_size,"glass",true)
	_upper_landing_guard=n.get_node("UpperLiftGateBody") as StaticBody3D
	_lower_warning=_box(n,"LowerLiftGate",Vector3(GATE_X,DECK_Y+GATE_HEIGHT*.5,0),gate_size,"glass",true)
	_lower_landing_guard=n.get_node("LowerLiftGateBody") as StaticBody3D
	_lower_landing_guard.collision_layer=0
	_lower_warning.visible=false
	_box(n,"LowerLiftWaitDeck",Vector3(-80.2,DECK_Y-.23,0),Vector3(7.5,.45,8.1),"frame")
	_lift=AnimatableBody3D.new()
	_lift.name="LiftCar"
	_lift.sync_to_physics=false
	_lift.collision_layer=1
	_lift.collision_mask=0
	n.add_child(_lift)
	_lift.position=LIFT_BOTTOM-Vector3.UP*(LIFT_FLOOR_SIZE.y*.5)
	var s:=CollisionShape3D.new()
	var bs:=BoxShape3D.new()
	bs.size=LIFT_FLOOR_SIZE
	s.shape=bs
	_lift.add_child(s)
	_box(_lift,"LiftCarFloor",Vector3.UP*(LIFT_FINISH_CLEARANCE*.5),bs.size+Vector3.UP*LIFT_FINISH_CLEARANCE,"floor")
	for side:float in [-1.,1.]:
		var suffix:="Left" if side<0.0 else "Right"
		_box(_lift,"FloorGlow"+suffix,Vector3(side*3.22,.250+LIFT_FINISH_CLEARANCE,0),Vector3(.125,.016,7.28),"light")
	# Seat the broad interior light on the cabin rear pane, not in the
	# passenger space. Its solid belongs to the existing moving car.
	_cabin_part("CarLantern",Vector3(-3.315,.98,0),Vector3(.15,1.38,5.9),"light")
	# The moving car is a fully enclosed cabin, not a bare platform.
	# Attach all its shapes to the existing animatable body.
	var cabin_roof:=_cabin_part("CabinRoof",Vector3(0,3.35,0),Vector3(7.15,.24,7.7),"frame")
	_cabin_part("CabinRear",Vector3(-3.48,1.79,0),Vector3(.19,3.10,7.7),"glass")
	for side:float in [-1.0,1.0]:
		var suffix:="Left" if side<0.0 else "Right"
		# Fit the side pane between rear and seated front inner faces.
		# The existing corner posts retain the same exterior envelope.
		_cabin_part("CabinSide"+suffix,Vector3(.0025,1.79,side*3.75),Vector3(6.775,3.10,.18),"glass")
		for x:float in [-3.35,3.35]:
			_cabin_part("CabinCorner"+suffix,Vector3(x,1.79,side*3.64),Vector3(.22,3.10,.22),"frame")
		_box(_lift,"CabinRoofStrip"+suffix,Vector3(0,3.21,side*2.4),Vector3(5.6,.045,.18),"light")
		var front:=_cabin_part("CabinDoor"+suffix,Vector3(3.48,1.79,side*1.875),Vector3(.18,LIFT_DOOR_HEIGHT,3.75),"glass")
		_cabin_door_meshes.append(front)
		_cabin_door_shapes.append(_lift.get_child(_lift.get_child_count()-1) as CollisionShape3D)
		# These opaque edges make the travel legible through dark or tinted glazing.
		_box(front,"CabinDoorSill"+suffix,Vector3(0,-1.46,0),Vector3(.24,.16,3.75),"frame")
		_box(front,"CabinDoorMeetingStile"+suffix,Vector3(0,0,-side*1.82),Vector3(.24,2.92,.11),"frame")
	var header:=_box(_lift,"CabinDoorPocket",Vector3(3.48,3.32,0),Vector3(.35,.23,7.7),"frame")
	# The roof already covers the center of the pocket. Fill only its
	# exposed front and lower strips, with neither duplicate roof contacts
	# nor any collider spanning the actual opening beneath the header.
	var header_bounds:=header.transform*header.get_aabb()
	var roof_bounds:=cabin_roof.transform*cabin_roof.get_aabb()
	var outer_strip:=AABB(Vector3(roof_bounds.end.x,header_bounds.position.y,header_bounds.position.z),
		Vector3(header_bounds.end.x-roof_bounds.end.x,header_bounds.size.y,header_bounds.size.z))
	var underside_strip:=AABB(header_bounds.position,
		Vector3(roof_bounds.end.x-header_bounds.position.x,roof_bounds.position.y-header_bounds.position.y,header_bounds.size.z))
	_cabin_solid("CabinDoorPocketFront",outer_strip.get_center(),outer_strip.size)
	_cabin_solid("CabinDoorPocketUnderside",underside_strip.get_center(),underside_strip.size)
	_set_cabin_door_fraction(0.0)
	_set_cabin_door_solid(false)

func _cabin_part(label:String,at:Vector3,extent:Vector3,finish:String) -> MeshInstance3D:
	var mesh:=_box(_lift,label,at,extent,finish)
	_cabin_solid(String(mesh.name),at,extent)
	return mesh

func _cabin_solid(label:String,at:Vector3,extent:Vector3) -> void:
	var solid:=CollisionShape3D.new()
	solid.name=label+"Shape"
	var shape:=BoxShape3D.new()
	shape.size=extent
	solid.shape=shape
	solid.position=at
	_lift.add_child(solid)

func _set_cabin_door_fraction(fraction:float) -> void:
	# The two telescoping panes descend from the header, keeping the guide
	# rails fixed at both outer sides. Only the fully seated leaves are solid.
	for door:MeshInstance3D in _cabin_door_meshes:
		door.visible=fraction>.001
		if door.visible:
			door.scale.y=fraction
			door.position.y=LIFT_DOOR_TOP-LIFT_DOOR_HEIGHT*fraction*.5

func _set_cabin_door_solid(closed:bool) -> void:
	for shape:CollisionShape3D in _cabin_door_shapes:
		shape.set_deferred(&"disabled",not closed)

func call_lift(to_skyway: bool) -> bool:
	if _in_transit or _at_top==to_skyway:
		return false
	_in_transit=true
	_lift_door_phase=LiftDoorPhase.CLOSING
	_lift_door_elapsed=0.0
	_set_upper_gate(true)
	_set_lower_gate(true)
	_lift_start=_lift.position
	_lift_target=(LIFT_TOP if to_skyway else LIFT_BOTTOM)-Vector3.UP*(LIFT_FLOOR_SIZE.y*.5)
	_lift_to_skyway=to_skyway
	_lift_elapsed=0.0
	await lift_arrived
	return true

func _glow(parent: Node3D,at: Vector3,reach: float,intensity: float) -> void:
	var lamp:=OmniLight3D.new()
	lamp.light_color=Color("#ffbe80")
	lamp.light_energy=intensity
	lamp.omni_range=reach
	parent.add_child(lamp)
	lamp.position=at
	lamp.set_meta(&"day_energy",intensity)
	_authored_lamps.append(lamp)
	var fixture:=to_local(lamp.global_position)
	_authored_lamp_phases.append(atan2(fixture.z,fixture.x)/TAU)
	_authored_lamp_energies.append(intensity)

## The game can align the new bow approach with its preexisting Basin road
## without moving the outdoor world or baking world coordinates into this scene.
# Both authored access lanes are paved independently of the Basin's
# indexed terrain roads. Restrict this classification to their real
# width and physical height, never the terrain directly below them.
func arrival_supports_travel(world_at:Vector3) -> bool:
	var p:=to_local(world_at)
	if p.z<96.0 or p.z>PORT_RAMP_FOOT.z:
		return false
	var port:=p.x<0.0
	var center:float=-91.0 if port else 91.0
	var foot_z:float=PORT_RAMP_FOOT.z if port else ARRIVAL_FOOT.z
	if p.z>foot_z or absf(p.x-center)>5.5:
		return false
	var grade:=lerpf(DECK_Y,-arrival_drop,clampf((p.z-96.0)/(foot_z-96.0),0.0,1.0))
	return absf(p.y-grade)<=1.12

func dry_ramp_foot() -> Vector3:
	return ARRIVAL_FOOT-Vector3.UP*arrival_drop

func align_arrival_with(world_foot:Vector3, north_yaw:float) -> void:
	global_basis=Basis(Vector3.UP,north_yaw)
	global_position=world_foot-global_basis*dry_ramp_foot()

func service_anchor(key: StringName) -> Vector3:
	var anchor := get_node_or_null(NodePath(String(key))) as Marker3D
	return anchor.global_position if anchor!=null else Vector3.INF

## Shared roof footprint for indoor lighting and roof-top glass visibility.
static func _port_roof_contains(p:Vector3) -> bool:
	if p.x>PORT_SHAFT_MIN_X and p.x<PORT_SHAFT_MAX_X and absf(p.z)<PORT_SHAFT_HALF_Z:
		return false
	return Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),_port_roof_outline)

## Pure layout classification, independent of the old room enumeration.
func layout_zone(world_at: Vector3) -> StringName:
	var p:=to_local(world_at)
	if p.y>=TRACK_Y-.55 and p.y<TRACK_Y+4.0:
		if Vector2(p.x,p.z).length()<=ROAD_OUTER+.6:
			return &"track"
		if p.x>=-92.0 and p.x<=-63.0 and absf(p.z)<4.25:
			return &"track_access"
	if p.y>=DECK_Y-.31 and p.y<DECK_Y+5.25 and p.x>-INNER_X-.05 and p.x<=72.05 and absf(p.z)<4.40:
		return &"skybridge"
	if p.y>=DECK_Y-.32 and p.y<18.05 and p.x>=-113.40 and p.x<=-86.70:
		if p.x>-107.0 and p.x < -100.0 and p.z>=46.0 and p.z<=49.0:
			return &"tutorial" if p.z>=47.5 else &"sentry_foundry"
		if absf(p.z-60)<11.2:
			return &"tutorial"
		if absf(p.z-35)<11.2:
			return &"sentry_foundry"
		if absf(p.z+35)<11.2:
			return &"pressure_hall"
	# The entire covered museum/arrival connection is indoors, including
	# the widened wings and the upper volume beneath its sloped canopy.
	# Use the same shoulder endpoints as the physical glazing, so moving
	# across the former entrance threshold cannot switch the sky rig.
	var shoulder:=_bow_shoulder_profile(1.0)
	var join:=shoulder[0].lerp(shoulder[1],BOW_GLAZING_NEAR_T+.06/37.0)
	if p.z>=35.80 and p.z<=join.z and p.y>=DECK_Y-.25:
		var t:=clampf((p.z-35.90)/(join.z-35.90),0.0,1.0)
		var half_width:=lerpf(19.0,join.x-91.0,t)
		var canopy_y:=lerpf(22.20,17.85,t)
		if absf(p.x-91.0)<=half_width and p.y<canopy_y-.18:
			return &"hub"
	if p.x>72.0 and p.x<110 and p.z>-82.0 and p.z<36.03 and p.y>=DECK_Y-.25 and p.y<21.80:
		return &"museum"
	if p.z>=96.0 and p.z<=151.0 and absf(p.x-91.0)<=5.7 and p.y>=-arrival_drop-.3:
		var height:=lerpf(DECK_Y,-arrival_drop,(p.z-96.0)/55.0)
		if p.y>=height-.35 and p.y<height+3.8:
			return &"arrival_ramp"
	if p.z>=96.0 and p.z<=PORT_RAMP_FOOT.z and absf(p.x+91.0)<=5.7:
		var port_grade:=lerpf(DECK_Y,-arrival_drop,clampf((p.z-96.0)/70.0,0.0,1.0))
		if p.y>=port_grade-.35 and p.y<port_grade+3.8:
			return &"arrival_ramp"
	if p.x>=66.0 and p.x<=116.0 and p.z>37.0 and p.z<=96.0 and p.y>=DECK_Y-.3 and p.y<17.80:
		return &"hub"
	# The covered stern extends beyond the legacy rectangular cutoff.
	if p.y>=DECK_Y-.3 and p.y<PORT_ROOF_Y-.02 and _port_roof_contains(p):
		return &"port_deck"
	if p.x<=-66.0 and p.x>=-116.0 and absf(p.z)<96.0 and p.y>=DECK_Y-.3 and p.y<18.75:
		return &"port_deck"
	# Open-looking catwalks and angled ends are still the lower hub
	# deck, not Basin terrain. Keep authored bays and ramp/track
	# semantics above, and use the exact physical footprint as fallback.
	if p.y>=DECK_Y-.30 and p.y<DECK_Y+5.72 and p.z>=-110.0 and p.z<=96.0:
		var x:=absf(p.x)
		var plan_point:=Vector2(x,p.z)
		if x>=INNER_X-.62 and x<=OUTER_X+.62:
			if Geometry2D.is_point_in_polygon(plan_point,_keel_footprint):
				return &"hub"
			# The visible 1.12 m structural rim straddles the outline.
			for i in _keel_footprint.size():
				var closest:=Geometry2D.get_closest_point_to_segment(plan_point,_keel_footprint[i],_keel_footprint[(i+1)%_keel_footprint.size()])
				if closest.distance_squared_to(plan_point)<=.62*.62:
					return &"hub"
	return &"outside"

func _set_upper_gate(closed:bool) -> void:
	if is_instance_valid(_upper_landing_guard):
		_upper_landing_guard.set_deferred(&"collision_layer",1 if closed else 0)
		_upper_warning.visible=closed

func _set_lower_gate(closed:bool) -> void:
	if is_instance_valid(_lower_landing_guard):
		_lower_landing_guard.set_deferred(&"collision_layer",1 if closed else 0)
		_lower_warning.visible=closed

var dummies: Array[CharacterBody3D] = []
var _dummy_source: Script
var _lift_rider: CharacterBody3D
var _lift_offset := Vector3.ZERO
const LIFT_WALK_SPEED:=3.2
const LIFT_WALK_LIMIT:=Vector2(2.5,3.0)

# Display the original Meridian finish palette on the seven fitted shelves.
# The specimens block contact but do not add any interactions.
func _gallery_display_box(parent: Node3D,label: String,at: Vector3,size: Vector3) -> void:
	var body := _body(parent,label)
	body.position=at
	var collider := CollisionShape3D.new()
	if not _shape_pool.has(size):
		var box := BoxShape3D.new()
		box.size=size
		_shape_pool[size]=box
	collider.shape=_shape_pool[size]
	body.add_child(collider)

const LEGACY_FINISH_PAIRS := [
	[&"atrium_mahogany",&"atrium_resin"],
	[&"atrium_celadon",&"atrium_palladium"],
	[&"atrium_bronze",&"atrium_brass"],
	[&"atrium_cobalt",&"atrium_carbon"],
	[&"atrium_bismuth",&"atrium_adamantine"],
	[&"atrium_gold_trim",&"atrium_copper_panels"],
	[&"exposed_support",&"oxide"],
]

func _restore_finish_exhibits(game: Dictionary) -> void:
	var hall := get_node("StarboardPanoramicMuseum") as Node3D
	for i in LEGACY_FINISH_PAIRS.size():
		var group_name := "MeridianFinishExhibit%d"%i
		var group := hall.get_node_or_null(NodePath(group_name)) as Node3D
		for j in 2:
			var key: StringName = LEGACY_FINISH_PAIRS[i][j]
			var material: Material = game.get(key)
			if not is_instance_valid(material):
				continue
			if group==null:
				group=Node3D.new()
				group.name=group_name
				hall.add_child(group)
				group.position=Vector3(MUSEUM_EXHIBIT_X,12.47,-70.0+float(i)*15.0)
				group.rotation.y=PI*.5
			# A partial material catalog must not permanently suppress the
			# missing half of a shelf. Keep existing nodes on a later refresh.
			var existing:=group.get_node_or_null("FinishSample%d"%j) as MeshInstance3D
			if existing!=null:
				existing.material_override=material
				var support:=group.get_node_or_null("SampleSupport%d"%j) as MeshInstance3D
				if support!=null and is_instance_valid(game.get(&"trim")):
					support.material_override=game[&"trim"]
				continue
			var x := -1.85 if j==0 else 1.85
			# Use shallow architectural sample tiles rather than the previous
			# large opaque blocks. Keep the original finish and footprint.
			var base_plate := _box(group,"SampleSupport%d"%j,Vector3(x,.05,0),Vector3(2.85,.10,2.8),"frame")
			base_plate.material_override=game.get(&"trim",base_plate.material_override)
			_gallery_display_box(base_plate,"SampleSupportContact",Vector3.ZERO,(base_plate.mesh as BoxMesh).size)
			var sample := _box(group,"FinishSample%d"%j,Vector3(x,.19,0),Vector3(2.48,.18,2.42),"warm")
			sample.material_override=material
			sample.set_meta(&"legacy_finish",key)
			_gallery_display_box(sample,"FinishSampleContact",Vector3.ZERO,(sample.mesh as BoxMesh).size)
			# The support extends .19 m beyond the tile at its visitor-facing
			# edge. Label this existing surface rather than raising a new sign.
			var caption:=Label3D.new()
			caption.name="FinishCaption%d"%j
			caption.text=String(key).trim_prefix("atrium_").replace("_"," ").to_upper()
			caption.font_size=32
			caption.pixel_size=.005
			caption.outline_size=2
			caption.modulate=Color("#f4ead6")
			caption.double_sided=false
			caption.no_depth_test=false
			group.add_child(caption)
			caption.position=Vector3(x,.112,-1.305)
			caption.basis=Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-PI*.5)
			SignFit.fit(caption,Vector2(2.40,.15))

# These are the outer silhouette from the Basin, from below and from
# elevated viewpoints. Do not tint glazing, lights, safety markings,
# furnished interiors or the drivable/walkable surfaces.
const CHARCOAL_HULL_PARTS := [
	"ChamferedPlating", "ShadowChine", "ThrusterHousing", "RecessedDeckRim",
	"ArrivalRampSoffit", "PortArrivalRampSoffit", "IntegratedBowOverhang",
	"IntegratedBowSoffit", "BowShoulder", "RecessedPortalJamb", "RecessedPortalLintel",
	"HubLowerGlazingSill", "StructuralRaceBowl",
	"StructuralRaceBowlUnderside", "ExternalRaceTruss",
	"OutsideTrackBarrier", "OutsideTrackBarrierReverse", "ContinuousMuseumRoof", "MuseumCrownRail", "BridgeRoof",
	"MuseumBridgeNeckRoof", "PortBridgeNeckRoof", "PortReturnBulkhead", "GalleryWalkCanopy",
	"GalleryWalkCanopySoffit", "GalleryWalkCanopyReturn", "GalleryWalkCanopyReturnSoffit",
	"GalleryWalkInboardCanopyReturn", "GalleryWalkInboardCanopyReturnSoffit",
	"PortFlushUpperDeck", "ChamferedSternShoulder", "IntegratedOutboardBrow", "IntegratedOutboardSill",
	# All four physically mitered spans of the same exposed port rails.
	"PortSternInnerBrow", "PortSternInnerSill", "PortSternOuterBrow", "PortSternOuterSill",
	"PortBowBrow", "PortBowSill", "RoadGuardJoin", "ArrivalLensJunctionMountLeft", "ArrivalLensJunctionMountRight"
]

func _charcoal_hull_part(label_: String) -> bool:
	# Repeated add_child names receive a numeric suffix from Godot.
	for part: String in CHARCOAL_HULL_PARTS:
		if label_==part or (label_.begins_with(part) and label_.trim_prefix(part).is_valid_int()):
			return true
	return false

# Keep the same dark shell when instantiated directly in previews and
# when the full Meridian finish set is not yet available.
var _charcoal_fallbacks: Dictionary = {}

func _fixed_glazing_trim(label_: String) -> bool:
	for part: String in ["HubLowerGlazingSill","BowWindowHeader","BowWindowMullion","BowCornerMullion",
			"PortalGlazingReturnSill","PortalReturnHeader","PortalReturnMullion","PortPortalTransomHeader",
			"PortPortalTransomLowerRail","BridgeLowerGlazingTrim","MuseumNeckLowerGlazingTrim","PortNeckLowerGlazingTrim",
			"MuseumBaseRail","MuseumCrownRail","MuseumGlazingMullion","MuseumEndSill","MuseumEndHeader",
			"MuseumEndWindowMullion","OutboardReturnSill","OutboardReturnCrown","OutboardWindowMullion",
			"InboardReturnSill","InboardReturnCrown","InboardWindowMullion",
			"TrainingExteriorWindowSill","TrainingExteriorWindowHeader","TrainingExteriorWindowMullion","TrainingGlazingBatch",
			"TutorialPortalSill","TutorialPortalJamb","TutorialOuterMullion","TutorialPortalHeader",
			"SharedRoomGlazingSill","SharedRoomGlazingHeader","SharedRoomGlazingMullion",
			"LinkEntryGlazingSill","LinkEntryGlazingHeader","LinkEntryGlazingMullion",
			"TrainingElevationMullion","PortSternInnerMullion","PortSternOuterMullion","PortBowMullion"]:
		if label_==part or (label_.begins_with(part) and label_.trim_prefix(part).is_valid_int()):
			return true
	return false

func _authored_hull_finish(label_: String, finish: String) -> Material:
	var fixed_trim:=_fixed_glazing_trim(label_)
	var recipe: String="frame" if fixed_trim else finish
	var original: StandardMaterial3D = _colors[recipe]
	if not fixed_trim and not _charcoal_hull_part(label_):
		return original
	# Cache by the actual material recipe, not the caller's nominal finish.
	# Otherwise an ordinary dark hull rim could seed a window-frame coat,
	# or a window could contaminate a later hull piece in a direct preview.
	if not _charcoal_fallbacks.has(recipe):
		var coat := original.duplicate() as StandardMaterial3D
		coat.albedo_color=coat.albedo_color.lerp(Color("#24282a"),.70)
		coat.roughness=maxf(coat.roughness,.43)
		_charcoal_fallbacks[recipe]=coat
	return _charcoal_fallbacks[recipe]

func use_game_materials(game: Dictionary) -> Array[ShaderMaterial]:
	var shader:=load("res://shaders/skyway_cabin.gdshader") as Shader
	if shader!=null:
		_cabin_floor_finish=_lift_finish(shader,Color("#404d50"),false)
		_cabin_floor_strip=_lift_finish(shader,Color("#54a6a0"),true)
		_cabin_side_finish=_lift_finish(shader,Color("#acf4e7"),true)
		_lift.get_node("LiftCarFloor").material_override=_cabin_floor_finish
		_lift.get_node("FloorGlowLeft").material_override=_cabin_floor_strip
		_lift.get_node("FloorGlowRight").material_override=_cabin_floor_strip
		_lift.get_node("CarLantern").material_override=_cabin_side_finish
	# Same game finish recipes on newly authored geometry. Materials remain
	# distinct: machined deck, brushed plates, polished rails, honed cladding.
	var mapping:Dictionary={"floor":&"deck","panel":&"wall_steel","frame":&"trim","rim":&"dark"}
	var charcoal: Dictionary = {}
	var charcoal_shaders: Array[ShaderMaterial] = []
	var bridge_coat: ShaderMaterial
	var arrival_rail: ShaderMaterial
	for node:Node in find_children("*","MeshInstance3D",true,false):
		var mesh:=node as MeshInstance3D
		for finish:String in mapping:
			if (mesh.material_override==_colors[finish] or mesh.material_override==_charcoal_fallbacks.get(finish)) and game.has(mapping[finish]):
				mesh.material_override=game[mapping[finish]]
				break
		var label_:=String(mesh.name)
		if label_ in ["SlopingArrivalLane","PortSlopingArrivalLane"] and game.has(&"ramp"):
			mesh.material_override=game[&"ramp"]
		elif label_=="BridgeDeck" and game.has(&"deck"):
			mesh.material_override=game[&"deck"]
		elif (label_.begins_with("MuseumGlazingMullion") or label_.begins_with("BridgeGlazingMullion") or label_.begins_with("MuseumBridgeJamb") or label_.begins_with("BridgeRoofTie") or label_.begins_with("BridgeCeilingRib") or label_.begins_with("PortInboardRoof") or label_.begins_with("LiftTowerPost")) and game.has(&"exposed_support"):
			mesh.material_override=game[&"exposed_support"]
		elif (label_.begins_with("RoadGuardJoin") or label_.begins_with("ArrivalLensJunctionMount")) and game.has(&"dark"):
			# Meet the existing charcoal bow rim with exactly the same
			# metal on the short return and its fitted mounting bracket.
			mesh.material_override=game[&"dark"]
		elif label_.begins_with("RoadGuard") and game.get(&"exposed_rail") is ShaderMaterial:
			if not is_instance_valid(arrival_rail):
				arrival_rail=(game[&"exposed_rail"] as ShaderMaterial).duplicate() as ShaderMaterial
				arrival_rail.set_shader_parameter(&"station_arrival_rail_end",mesh.get_aabb().size.y*.5)
				charcoal_shaders.append(arrival_rail)
			mesh.material_override=arrival_rail
		elif (label_.begins_with("RoadGuard") or label_.begins_with("PortRoadGuard") or label_.begins_with("ThrusterCore")) and game.has(&"exposed_rail"):
			mesh.material_override=game[&"exposed_rail"]
		elif label_ in ["ContinuousMuseumRoof","PortFlushUpperDeck","IntegratedBowOverhang","IntegratedBowSoffit"] and game.has(&"cladding"):
			mesh.material_override=game[&"cladding"]
		elif label_.begins_with("RecessedRouteLens") and game.has(&"floor_guide_amber"):
			mesh.material_override=game[&"floor_guide_amber"]
		elif label_.begins_with("RecessedRouteLip") and game.has(&"floor_guide_lip"):
			mesh.material_override=game[&"floor_guide_lip"]
		# Match all these window frames to the museum mullions' shared,
		# atlas-bound brushed steel instead of replacing the mullions' finish.
		if _fixed_glazing_trim(label_) and game.has(&"exposed_support"):
			mesh.material_override=game[&"exposed_support"]
		elif _charcoal_hull_part(label_) and mesh.material_override is ShaderMaterial:
			var original := mesh.material_override as ShaderMaterial
			if not charcoal.has(original):
				var coat := original.duplicate() as ShaderMaterial
				coat.set_shader_parameter(&"station_exterior_charcoal",true)
				charcoal_shaders.append(coat)
				charcoal[original]=coat
			mesh.material_override=charcoal[original]
		if label_ in ["BridgeRoof","PortBridgeNeckRoof","MuseumBridgeNeckRoof"] and mesh.material_override is ShaderMaterial:
			if not is_instance_valid(bridge_coat):
				bridge_coat=mesh.material_override.duplicate() as ShaderMaterial
				bridge_coat.set_shader_parameter(&"station_bridge_matte",true)
				charcoal_shaders.append(bridge_coat)
			mesh.material_override=bridge_coat
	_restore_finish_exhibits(game)
	for fixture:Node in find_children("*","CollisionShape3D",true,false):
		var part:=fixture.get_parent()
		var label_:=String(part.name)
		var mat: Material = null
		if label_.begins_with("RoadGuard") or label_.begins_with("PortRoadGuard") or label_.begins_with("ThrusterCore"):
			mat=game.get(&"exposed_rail")
		elif label_.begins_with("SlopingArrivalLane") or label_.begins_with("PortSlopingArrivalLane"):
			mat=game.get(&"ramp")
		elif label_.begins_with("FlightDeck") or label_.begins_with("BridgeDeck"):
			mat=game.get(&"deck")
		if mat is ShaderMaterial:
			var id:Variant = mat.get_shader_parameter(&"surface_material_id")
			if id is int and id>=0:
				fixture.set_meta(&"crackshot_surface_id",id)

	_prepare_party_lenses()
	return charcoal_shaders

func _lift_finish(shader:Shader,tint:Color,powered:bool) -> ShaderMaterial:
	var material:=ShaderMaterial.new()
	material.shader=shader
	material.set_shader_parameter(&"steel_tint",tint)
	material.set_shader_parameter(&"powered_strip",1.0 if powered else 0.0)
	material.set_shader_parameter(&"strip_gain",1.0)
	return material

func _detail_floor_routes() -> void:
	var paths:=_parent("KeelRouteGuideLenses")
	# Lens top flush with walk surface. Thin strips are visual only; the
	# continuous structural deck still owns all walking and ride collision.
	for row: Array in [[91.,45.,44.],[-78.,35.,19.],[-78.,-35.,19.],[-78.,61.,16.]]:
		for side:float in [-1.,1.]:
			var x:float = float(row[0])+side*4.1
			var span:float = row[2]
			_box(paths,"RecessedRouteLens",Vector3(x,DECK_Y+.021,row[1]),Vector3(.13,.032,span),"light")
			for lip:float in [-1.,1.]:
				_box(paths,"RecessedRouteLip",Vector3(x+lip*.125,DECK_Y+.017,row[1]),Vector3(.09,.025,span),"rim")
	var signs:=_parent("KeelWayfinding")
	for arrow:Array in [
		[ShipIdentity.CAPS,Vector3(91,15.45,89),"#f5dfc3"],
		["SKYWAY ELEVATOR",Vector3(-86.4,15.0,5.76),"#bce9df"],
		["COMBAT SIM / LIVE DRILL",Vector3(-87,17.2,36.4),"#f5dfc3"],
		["TARGET PRACTICE",Vector3(-87,17.2,-33.6),"#f5dfc3"],
		["COMBAT SIM / TUTORIAL",Vector3(-87,17.2,61.4),"#f5dfc3"],
	]:
		var label:=Label3D.new()
		label.text=arrow[0]
		label.font_size=46
		label.outline_size=4
		label.pixel_size=.037
		label.double_sided=false
		label.no_depth_test=false
		SignFit.fit(label,WAYFINDING_SAFE_AREA)
		label.modulate=Color(arrow[2])
		var at:Vector3=arrow[1]
		if at.x<0 and at.x> -88.0 and str(arrow[0])!="SKYWAY ELEVATOR":
			label.rotation.y=PI*.5
		# Put collision on the full-size backing at the same registered
		# transform, not on the lettering or beyond the existing steel.
		var orientation:=label.basis
		var board:=_box(signs,"PhysicalSignBacking",at-orientation.z*.09,Vector3(9.2,1.6,.16),"keel",true,orientation)
		signs.add_child(label)
		# Keep the text ahead of the .16 m backing even at grazing angles.
		label.position=board.position+board.basis.z*.115
		if label.text==ShipIdentity.CAPS:
			# Suspend the arrival plaque from the actual portal lintel;
			# its rear face is visible from the interior arrival lounge.
			var lintel:=get_node("StarboardArrival/RecessedPortalLintel") as MeshInstance3D
			var lower_y:float=board.position.y+board.get_aabb().end.y
			var upper_y:float=lintel.position.y+lintel.get_aabb().position.y
			for side:float in [-1.0,1.0]:
				_box(signs,"ArrivalPlaqueHanger",Vector3(board.position.x+side*3.65,(lower_y+upper_y)*.5,board.position.z),Vector3(.18,upper_y-lower_y,.16),"frame",true)
			var reverse:=label.duplicate() as Label3D
			reverse.name="InteriorArrivalCaption"
			reverse.text="ARRIVAL / EXIT"
			SignFit.fit(reverse,WAYFINDING_SAFE_AREA)
			board.add_child(reverse)
			reverse.position=Vector3(0,0,-.115)
			reverse.rotation.y=PI

func lift_landing(where: Vector3) -> int:
	var p:=to_local(where)
	if absf(p.z)>4.65 or p.x< -92.05 or p.x> -78.4:
		return -1
	if absf(p.y-DECK_Y)<1.2:
		return 0
	if absf(p.y-TRACK_Y)<1.2:
		return 1
	return -1

func prompt(world_pos: Vector3) -> String:
	var level:=lift_landing(world_pos)
	# Dock volumes own the boarding/call prompts. During a ride the HUD
	# still reports carriage status to its actual passenger between decks.
	var viewing_as_rider:=_in_transit and is_instance_valid(_lift_rider) and _lift_rider.global_position.is_equal_approx(world_pos)
	if level<0 and not viewing_as_rider:
		return ""
	if _in_transit:
		if _lift_blocked:
			return "Clear the elevator bay"
		if _lift_door_phase==LiftDoorPhase.CLOSING:
			return "Skyway doors closing"
		if _lift_door_phase==LiftDoorPhase.OPENING:
			return "Skyway doors opening"
		return "Skyway elevator moving"
	var in_car:=_inside_lift_car(to_local(world_pos))
	if _at_top!=(level==1):
		return "Call the Skyway elevator" if not in_car else "Step out of the elevator opening"
	if not in_car:
		return "Step into the Skyway elevator"
	return "Ride to the hub" if _at_top else "Ride to the track"

func start_lift_for_player(actor: CharacterBody3D) -> bool:
	if not is_instance_valid(actor) or _in_transit:
		return false
	var level:=lift_landing(actor.global_position)
	if level<0:
		return false
	var p:=to_local(actor.global_position)
	var in_car:=_inside_lift_car(p)
	if _at_top!=(level==1):
		if not in_car:
			_lift_caller=actor
			call_lift(level==1)
		return true
	# An airborne or fallen actor is not a passenger, even inside the bay.
	if not in_car or not actor.is_on_floor() or absf(p.y-(_lift.position.y+LIFT_FLOOR_SIZE.y*.5))>.24:
		return true
	if actor.get(&"motorcycle_active")==true and actor.has_method(&"_set_motorcycle_active"):
		actor.call(&"_set_motorcycle_active",false)
	_lift_rider=actor
	# Center the feet on the car and keep the capsule clear of the closing gates.
	var cabin_point:=_lift.to_local(actor.global_position)
	cabin_point.x=clampf(cabin_point.x,-LIFT_WALK_LIMIT.x,LIFT_WALK_LIMIT.x)
	cabin_point.z=clampf(cabin_point.z,-LIFT_WALK_LIMIT.y,LIFT_WALK_LIMIT.y)
	cabin_point.y=.29
	actor.global_position=_lift.to_global(cabin_point)
	_lift_offset=cabin_point
	if actor.has_method(&"set_lift_passenger"):
		actor.call(&"set_lift_passenger",true)
	call_lift(not _at_top)
	return true

func _inside_lift_car(p: Vector3) -> bool:
	return absf(p.x-LIFT_BOTTOM.x)<3.35 and absf(p.z-LIFT_BOTTOM.z)<3.55

func _descent_obstructed(next: Vector3) -> bool:
	if not is_instance_valid(_lift_caller) or next.y>=_lift.position.y:
		return false
	var feet:=to_local(_lift_caller.global_position)
	var body:=_lift_caller.get_node_or_null(^"BodyCapsule") as CollisionShape3D
	var capsule:=body.shape as CapsuleShape3D if is_instance_valid(body) else null
	var radius: float=capsule.radius if capsule!=null else .40
	var height: float=capsule.height if capsule!=null else 1.9
	var edge:=Vector2(maxf(absf(feet.x-next.x)-LIFT_FLOOR_SIZE.x*.5,0),
		maxf(absf(feet.z-next.z)-LIFT_FLOOR_SIZE.z*.5,0))
	var underside:=next.y-LIFT_FLOOR_SIZE.y*.5
	# Test the swept underside before moving it into the caller's capsule.
	# The bay has other approaches even when the landing gate is shut.
	return edge.length_squared()<(radius+LIFT_CLEARANCE)*(radius+LIFT_CLEARANCE) \
		and feet.y<(_lift.position.y+LIFT_FLOOR_SIZE.y*.5-.04) \
		and feet.y+height+LIFT_CLEARANCE>=underside

func _physics_process(dt:float) -> void:
	if not _in_transit:
		return
	if _lift_door_phase!=LiftDoorPhase.SEALED:
		_tick_lift_doors(dt)
		return
	var elapsed:=minf(_lift_elapsed+dt,LIFT_TRAVEL_SECONDS)
	var t:=.5-.5*cos(PI*elapsed/LIFT_TRAVEL_SECONDS)
	var next:=_lift_start.lerp(_lift_target,t)
	var blocked:=_descent_obstructed(next)
	if blocked!=_lift_blocked:
		_lift_blocked=blocked
		# Do not trap a player behind the gate while waiting for them to leave.
		_set_lower_gate(not blocked)
	if blocked:
		return
	_lift_elapsed=elapsed
	_lift.position=next
	_pin_lift_rider(dt)
	if _lift_elapsed>=LIFT_TRAVEL_SECONDS:
		_lift_door_phase=LiftDoorPhase.OPENING
		_lift_door_elapsed=0.0
		_set_cabin_door_solid(false)

func _pin_lift_rider(dt:float=0.0) -> void:
	if is_instance_valid(_lift_rider):
		if _lift_rider.has_method(&"lift_walk_wish"):
			if not bool(_lift_rider.get(&"lift_passenger")):
				_lift_rider=null
				return
			# Walk in the cabin plane only. Keep the entire capsule inside
			# the rear, sides and closing front leaves, even at the corners.
			var world_wish:Vector3=_lift_rider.call(&"lift_walk_wish")
			var wish:=_lift.global_basis.inverse()*world_wish
			_lift_offset.x=clampf(_lift_offset.x+wish.x*LIFT_WALK_SPEED*dt,-LIFT_WALK_LIMIT.x,LIFT_WALK_LIMIT.x)
			_lift_offset.z=clampf(_lift_offset.z+wish.z*LIFT_WALK_SPEED*dt,-LIFT_WALK_LIMIT.y,LIFT_WALK_LIMIT.y)
		# Use the same physics sample for the platform and its passenger.
		_lift_rider.global_position=_lift.to_global(_lift_offset)
		_lift_rider.velocity=Vector3.ZERO
		if _lift_rider.has_method(&"_reset_view_samples"):
			_lift_rider.call(&"_reset_view_samples")

func _tick_lift_doors(dt:float) -> void:
	_pin_lift_rider(dt)
	_lift_door_elapsed=minf(_lift_door_elapsed+dt,LIFT_DOOR_SECONDS)
	var progress:=smoothstep(0.0,LIFT_DOOR_SECONDS,_lift_door_elapsed)
	var closing:=_lift_door_phase==LiftDoorPhase.CLOSING
	_set_cabin_door_fraction(progress if closing else 1.0-progress)
	if _lift_door_elapsed<LIFT_DOOR_SECONDS:
		return
	if closing:
		_set_cabin_door_solid(true)
		_lift_door_phase=LiftDoorPhase.SEALED
		return
	_lift_door_phase=LiftDoorPhase.OPEN
	_at_top=_lift_to_skyway
	_in_transit=false
	_set_upper_gate(not _at_top)
	_set_lower_gate(_at_top)
	if is_instance_valid(_lift_rider) and _lift_rider.has_method(&"set_lift_passenger"):
		_lift_rider.call(&"set_lift_passenger",false)
	_lift_rider=null
	_lift_caller=null
	# The sound means the doors are clear, never merely that the car moved.
	LiftAudio.spatial(_lift,&"lift_arrived",_lift.to_global(Vector3.UP*1.15),-17.0,13.0)
	lift_arrived.emit(_at_top)

func in_transit() -> bool:
	return _in_transit

func view_light_mix(where:Vector3) -> float:
	var floor_id:=lift_landing(where)
	if floor_id<0:
		return -1.0
	return float(floor_id)

func contains_world(where:Vector3) -> bool:
	return layout_zone(where) in [&"track",&"track_access"]

func recover_legacy_checkpoint(where:Vector3) -> Vector3:
	return where

func _paint_exhaust(index: int,tint: Color,energy: float) -> void:
	var core:=_rainbow_exhausts[index]
	core.albedo_color=tint
	core.emission=tint
	core.emission_energy_multiplier=energy
	if index<_exhaust_plumes.size():
		var plume:=_exhaust_plumes[index]
		plume.albedo_color=Color(tint.r,tint.g,tint.b,.64)
		plume.emission=tint
		plume.emission_energy_multiplier=energy*.70

# Prepare static fixture materials before music starts; reuse between shows.
func _prepare_party_lenses() -> void:
	var existing:Dictionary={}
	for i in _rainbow_lenses.size():
		if is_instance_valid(_rainbow_lenses[i]):
			existing[_rainbow_lenses[i].get_instance_id()]=_rainbow_lens_materials[i]
	_rainbow_lenses.clear()
	_rainbow_lens_materials.clear()
	_rainbow_lens_phases.clear()
	_rainbow_lens_perimeter.clear()
	for child in find_children("*","MeshInstance3D",true,false):
		var mesh:=child as MeshInstance3D
		if mesh.material_override!=_colors["light"]:
			continue
		var lens:StandardMaterial3D=existing.get(mesh.get_instance_id()) as StandardMaterial3D
		if lens==null:
			lens=(_colors["light"] as StandardMaterial3D).duplicate() as StandardMaterial3D
		_rainbow_lenses.append(mesh)
		_rainbow_lens_materials.append(lens)
		var fixture_position:=to_local(mesh.global_position)
		_rainbow_lens_phases.append(atan2(fixture_position.z,fixture_position.x)/TAU)
		_rainbow_lens_perimeter.append(mesh in _rainbow_perimeter)

func set_underside_rainbow(enabled: bool,delta: float,kickstart:=false) -> void:
	var dt:=clampf(delta,0.0,.1)
	if dt>0.0:
		_exhaust_phase=fposmod(_exhaust_phase+dt,EXHAUST_PHASE_PERIOD)
		for i in _exhaust_meshes.size():
			var p:=_exhaust_meshes[i]
			var pulse:=sin(_exhaust_phase*2.1+float(i)*1.73)
			p.scale=Vector3(1.0+.13*pulse,1.0+.23*sin(_exhaust_phase*1.6+float(i)),1.0-.10*pulse)
			# Stretch from the nozzle outlet instead of the mesh's origin.
			p.position.y=float(p.get_meta(&"exhaust_center_y",0.0))+EXHAUST_ROOT_Y*(1.0-p.scale.y)
	if enabled or kickstart:
		_kickstart_red=kickstart and not enabled
	_kickstart_red_mix=move_toward(_kickstart_red_mix,1.0 if _kickstart_red else 0.0,dt/1.2)
	_party_strength=move_toward(_party_strength,1.0 if enabled or kickstart else 0.0,clampf(delta,0.0,.1)/1.8)
	var blend:=smoothstep(0.0,1.0,_party_strength)
	# Advance the shared palette before any near or distant visual samples it.
	if enabled or kickstart or _party_strength>0.0:
		_rainbow_phase=fposmod(_rainbow_phase+dt*PARTY_PHASE_RATE,1.0)
	_heartbeat_clock=fposmod(_heartbeat_clock+dt,135.0)
	var beat:=lerpf(1.0,ShowPalette.heartbeat(_heartbeat_clock),_kickstart_red_mix*blend)
	for i in _party_far_trim.size():
		var accent:=_party_far_trim[i]
		var shown:=blend>0.0 and (_party_observer_distance<0.0 or _party_observer_distance>=PARTY_TRIM_NEAR_CUTOFF)
		if accent.visible!=shown:
			accent.visible=shown
		if shown:
			var mat:=accent.material_override as ShaderMaterial
			mat.set_shader_parameter(&"show_gain",blend*beat)
			mat.set_shader_parameter(&"tint",_party_tint(_rainbow_phase+float(i)*.16,.86))
	_update_party_ball(enabled,delta,kickstart)
	if is_instance_valid(_party_bloom):
		_party_bloom.tick((enabled or kickstart) and _party_ball_rise>.96,dt)
	var shared_extent:=0.0
	var shared_anchor:=Vector3.ZERO
	if is_instance_valid(_kickstart_chopper):
		if _kickstart_chopper.visible and _party_observer_distance>=DISTANT_SHOW_SHARED_MIN_RANGE:
			shared_extent=DISTANT_SHOW_SHARED_EXTENT
			shared_anchor=_kickstart_chopper.global_position
		_kickstart_chopper.set_shared_show_extent(shared_extent)
	if enabled or kickstart or _party_strength>0.0:
		if not _rainbow_active:
			_rainbow_active=true
			for band in _rainbow_perimeter:
				band.show()
			for beam in _party_beams:
				beam.show()
			# Install prepared finishes without scene traversal or allocation.
			for i in _rainbow_lenses.size():
				var mesh:=_rainbow_lenses[i]
				if is_instance_valid(mesh):
					mesh.material_override=_rainbow_lens_materials[i]
		_party_sweep=fposmod(_party_sweep+clampf(delta,0.0,.1),PARTY_SWEEP_PERIOD)
		for i in _rainbow_exhausts.size():
			var tint:=_party_tint(_rainbow_phase+float(i)/8.0,.87)
			var normal:StandardMaterial3D=_colors["thruster_glow"]
			_paint_exhaust(i,normal.emission.lerp(tint,blend),lerpf(1.45,2.35,blend)*beat)
		for i in _rainbow_lenses.size():
			var mesh:=_rainbow_lenses[i]
			if not is_instance_valid(mesh):
				continue
			var hue:=fposmod(_rainbow_phase+_rainbow_lens_phases[i],1.0)
			var perimeter:=_rainbow_lens_perimeter[i]
			var tint:=_party_tint(hue,.86)
			var lens:=_rainbow_lens_materials[i]
			var normal:StandardMaterial3D=_colors["light"]
			var albedo:=normal.albedo_color.lerp(tint,blend)
			if perimeter:
				albedo.a=blend
				var mode:=BaseMaterial3D.TRANSPARENCY_ALPHA if blend<1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
				if lens.transparency!=mode:
					lens.transparency=mode
			if not lens.albedo_color.is_equal_approx(albedo):
				lens.albedo_color=albedo
			var emission:=normal.emission.lerp(tint,blend)
			if not lens.emission.is_equal_approx(emission):
				lens.emission=emission
			var gain:=lerpf(0.0 if perimeter else normal.emission_energy_multiplier,1.65,blend)*beat
			if not is_equal_approx(lens.emission_energy_multiplier,gain):
				lens.emission_energy_multiplier=gain
		var ordinary_lamp:=Color("#d9e9ed").lerp(Color("#ffb16b"),_last_cabin_night)
		for i in _authored_lamps.size():
			var lamp:=_authored_lamps[i]
			var tint:=ordinary_lamp.lerp(_party_tint(_rainbow_phase+_authored_lamp_phases[i],.74),blend)
			if not lamp.light_color.is_equal_approx(tint):
				lamp.light_color=tint
			var day:=_authored_lamp_energies[i]
			var gain:=lerpf(day,day*.73,_last_cabin_night)*beat
			if not is_equal_approx(lamp.light_energy,gain):
				lamp.light_energy=gain
		_update_cabin_light_finishes(blend)
		var light_local:=_party_local_lighting()
		for i in _party_spots.size():
			var spot:=_party_spots[i]
			if spot.visible!=light_local:
				spot.visible=light_local
			if light_local:
				var spot_tint:=_party_tint(_rainbow_phase+float(i)/8.0,.88)
				var spot_gain:=10.0*blend*beat
				if not spot.light_color.is_equal_approx(spot_tint):
					spot.light_color=spot_tint
				if not is_equal_approx(spot.light_energy,spot_gain):
					spot.light_energy=spot_gain
			elif spot.light_energy!=0.0:
				spot.light_energy=0.0
		for i in _party_beams.size():
			var tint:=_party_tint(_rainbow_phase+float(i%6)/6.0,.86)
			var material:=_party_beams[i].material_override as ShaderMaterial
			material.set_shader_parameter(&"beam_tint",tint)
			material.set_shader_parameter(&"party_gain",blend*beat)
			material.set_shader_parameter(&"shared_proxy_extent",shared_extent)
			if shared_extent>0.0:
				material.set_shader_parameter(&"shared_proxy_anchor",shared_anchor)
			if dt>0.0:
				_update_party_beam_pose(i)
	elif _rainbow_active:
		_rainbow_active=false
		_kickstart_red=false
		_kickstart_red_mix=0.0
		_rainbow_phase=0.0
		_party_sweep=0.0
		for i in _rainbow_lenses.size():
			if is_instance_valid(_rainbow_lenses[i]):
				_rainbow_lenses[i].material_override=_colors["light"]
		# Keep the prepared inventory for the next performance.
		for band in _rainbow_perimeter:
			band.hide()
		for spot in _party_spots:
			spot.hide()
		for beam in _party_beams:
			beam.hide()
		set_cabin_night(_last_cabin_night)

func _update_cabin_light_finishes(party:float) -> void:
	var night := smoothstep(0.0,1.0,_last_cabin_night)
	if _cabin_floor_strip!=null:
		var ordinary := Color("#54a6a0").lerp(Color("#b78753"),night)
		_cabin_floor_strip.set_shader_parameter(&"steel_tint",ordinary.lerp(_party_tint(_rainbow_phase+.17,.86),party))
		var beat:=lerpf(1.0,ShowPalette.heartbeat(_heartbeat_clock),_kickstart_red_mix*party)
		_cabin_floor_strip.set_shader_parameter(&"strip_gain",lerpf(lerpf(CABIN_FLOOR_DAY_GAIN,CABIN_FLOOR_NIGHT_GAIN,night),1.0,party)*beat)
	if _cabin_side_finish!=null:
		var ordinary := Color("#acf4e7").lerp(Color("#ffce94"),night)
		_cabin_side_finish.set_shader_parameter(&"steel_tint",ordinary.lerp(_party_tint(_rainbow_phase+.53,.86),party))

func set_cabin_night(amount:float) -> void:
	var night:=clampf(amount,0.0,1.0)
	_last_cabin_night=night
	var blend:=smoothstep(0.0,1.0,night)
	var normal: StandardMaterial3D=_colors["thruster_glow"]
	normal.emission=Color("#83e8dc").lerp(Color("#ff9b44"),blend)
	normal.albedo_color=Color("#77b9b8").lerp(Color("#ff9b44"),blend)
	if not _rainbow_active:
		for i in _rainbow_exhausts.size():
			_paint_exhaust(i,normal.emission,1.45)
	_update_cabin_light_finishes(smoothstep(0.0,1.0,_party_strength))
	var panel_lamp:StandardMaterial3D=_colors["light"]
	panel_lamp.emission_energy_multiplier=lerpf(.04,.85,night)
	for lamp:OmniLight3D in _authored_lamps:
		var day:float=lamp.get_meta(&"day_energy",1.0)
		if not _rainbow_active:
			lamp.light_color=Color("#d9e9ed").lerp(Color("#ffb16b"),night)
		lamp.light_energy=lerpf(day,day*.73,night)*lerpf(1.0,ShowPalette.heartbeat(_heartbeat_clock),_kickstart_red_mix*smoothstep(0.0,1.0,_party_strength))

func build_track_targets(from: Script) -> void:
	_dummy_source=from

func ensure_targets() -> void:
	if not dummies.is_empty() or _dummy_source==null:
		return
	for i in 8:
		var a:=TAU*(float(i)+.37)/8.
		var unit:=Vector3(cos(a),0,sin(a))
		var bot:=_dummy_source.new() as CharacterBody3D
		bot.name="SkywayDummy%02d" % (i+1)
		bot.position=unit*(51.1 if i%2==0 else 61.5)+Vector3.UP*(TRACK_Y+.06)
		bot.rotation.y=atan2(unit.x,unit.z)
		bot.set_meta(&"awareness_squad",&"skyway_training")
		bot.set(&"max_health",120.0)
		add_child(bot)
		bot.set(&"active",false)
		dummies.append(bot)

func reset_targets() -> void:
	ensure_targets()
	for bot: CharacterBody3D in dummies:
		if is_instance_valid(bot) and bot.get(&"enabled")==false:
			bot.call(&"reset_enemy")

func update_finish_wear(wear:float) -> void:
	var t:=clampf(wear,0.0,1.0)
	var glass: StandardMaterial3D = _colors["glass"]
	glass.roughness=lerpf(.11,.4,t)
	var tint:=Color("#eeeeee4a").lerp(Color("#d8d8d858"),t)
	tint.a*=GLASS_TINT_STRENGTH
	glass.albedo_color=tint
	_sheet_glass.albedo_color=tint
	_sheet_glass.roughness=glass.roughness
	for name_:String in ["panel","floor","frame"]:
		var m:StandardMaterial3D=_colors[name_]
		m.roughness=lerpf(.42,.77,t)
