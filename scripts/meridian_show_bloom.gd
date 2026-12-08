extends Node3D
## A theatrical hologram at the shared show collar. Neither the ring nor
## the light fragments own physics, inputs, damage, or avatar motion.

const PARTICLES := 48
const DURATION := 2.1
const TRACE_TIME := .46
const GAPS := [.48,3.8,2.85,4.7,3.25,5.25,3.05,4.15]
const COLORS := [Color("#8cefe4"),Color("#ffc48a"),Color("#f895d8"),Color("#b7d9fa")]

var cue_count := 0
var _beat := 0
var _until := GAPS[0]
var _age := DURATION
var _effects: MultiMeshInstance3D
var _points: MultiMesh
var festival_sculpture: Node3D
var festival_cap: MeshInstance3D
var celebration_origin: Marker3D
var _trace_center := Vector3.ZERO
var _crown_lamps: Array[MeshInstance3D] = []

# Supplied by the mesh that actually supports this decoration.
var mount_radius := 2.0
const SHOW_RADIUS := 5.40

func _ready() -> void:
	# Low, broad theatrical sculpture: a dark eight-faced skirt, a
	# serrated upper rim, and exposed copper joints around the real mast.
	# All are render meshes only. Leave the mast's clear inner opening.
	var shell := TorusMesh.new()
	shell.inner_radius=mount_radius-.035
	shell.outer_radius=SHOW_RADIUS
	shell.rings=8
	shell.ring_segments=6
	var skirt := _add_ornament("FacetedDarkSkirt",shell,Vector3(0,.1,0),Color("#293640"),false)
	skirt.scale.y=.32
	var seam := TorusMesh.new()
	seam.inner_radius=mount_radius-.025
	seam.outer_radius=mount_radius+.25
	seam.rings=24
	seam.ring_segments=5
	_add_ornament("MastContactSeam",seam,Vector3(0,.1,0),Color("#b87957"),false)
	var vane := PrismMesh.new()
	vane.size=Vector3(2.30,.68,1.08)
	var line := BoxMesh.new()
	line.size=Vector3(1.12,.045,.18)
	for i in 8:
		var azimuth := float(i)*TAU/8.0
		var axis:=Vector3(cos(azimuth),0.0,sin(azimuth))
		var armor:=_add_ornament("CrownFacet",vane,axis*4.62+Vector3.UP*.34,Color("#50616a"),false)
		armor.rotation.y=PI*.5-azimuth
		var inset:=_add_ornament("CrownFacetLight",line,axis*4.95+Vector3.UP*.65,Color("#a9fff5"))
		inset.rotation.y=PI*.5-azimuth
		_crown_lamps.append(inset)
	_build_festival_sculpture()
	_points=MultiMesh.new()
	_points.transform_format=MultiMesh.TRANSFORM_3D
	_points.use_colors=true
	var facet:=BoxMesh.new()
	facet.size=Vector3(1.05,.32,.55)
	_points.mesh=facet
	_points.instance_count=PARTICLES
	_effects=MultiMeshInstance3D.new()
	_effects.name="HolographicShowFragments"
	_effects.multimesh=_points
	_effects.material_override=_finish(Color.WHITE,true)
	_effects.custom_aabb=AABB(Vector3(-88,-4,-88),Vector3(176,66,176))
	_effects.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_effects)
	_effects.hide()

func _build_festival_sculpture() -> void:
	# The original port decoration becomes a broad sealed light sculpture on
	# the common stage. Angular cheek plates frame its warm, inset opal face.
	festival_sculpture=Node3D.new()
	festival_sculpture.name="FestivalCannonSculpture"
	add_child(festival_sculpture)
	festival_sculpture.position=Vector3(0,.37,-3.48)
	var foot:=BoxMesh.new()
	foot.size=Vector3(6.1,.25,2.05)
	_add_ornament("ShowpiecePlatform",foot,Vector3(0,-.005,.03),Color("#263542"),false,festival_sculpture)
	var glass:=SphereMesh.new()
	glass.radius=.65
	glass.height=.30
	glass.radial_segments=16
	glass.rings=6
	festival_cap=_add_ornament("GlowingSealedCap",glass,Vector3(0,.94,.02),Color("#ffdf9b"),true,festival_sculpture)
	var cap_band:=TorusMesh.new()
	cap_band.inner_radius=.60
	cap_band.outer_radius=.85
	cap_band.rings=16
	cap_band.ring_segments=5
	var band:=_add_ornament("BrassOpalSetting",cap_band,Vector3(0,.90,.02),Color("#c99357"),false,festival_sculpture)
	band.scale.y=.50
	var core:=BoxMesh.new()
	core.size=Vector3(4.8,.61,1.49)
	_add_ornament("DarkSealedLightHousing",core,Vector3(0,.52,.02),Color("#273a46"),false,festival_sculpture)
	var blade:=PrismMesh.new()
	blade.size=Vector3(1.45,.84,1.18)
	for side:float in [-1.0,1.0]:
		var cheek:=_add_ornament("SlopedCheek",blade,Vector3(side*2.30,.49,-.04),Color("#4a6069"),false,festival_sculpture)
		cheek.rotation.y=side*PI*.5
		var trim:=BoxMesh.new()
		trim.size=Vector3(1.20,.06,.14)
		var accent:=_add_ornament("CopperCheekSeam",trim,Vector3(side*2.14,.76,-.42),Color("#b87957"),false,festival_sculpture)
		accent.rotation.z=side*.21
	celebration_origin=Marker3D.new()
	celebration_origin.name="CelebrationOrigin"
	festival_cap.add_child(celebration_origin)
	celebration_origin.position.y=glass.height*.5
	_trace_center=_cap_point()

func _cap_point() -> Vector3:
	# The model never translates relative to this stage, but actual parent
	# transforms (e.g. global station rotation) still apply to both nodes.
	return festival_sculpture.position+festival_cap.position+celebration_origin.position

func tick(enabled: bool,dt: float) -> void:
	visible=enabled
	if not enabled:
		_until=GAPS[0]
		_beat=0
		_age=DURATION
		_effects.hide()
		_trace_center=_cap_point()
		for lamp in _crown_lamps:
			(lamp.material_override as StandardMaterial3D).albedo_color=Color("#a9fff5")
		return
	if dt<=0.0:
		return
	_until-=dt
	var started := _until<=0.0
	if started:
		cue_count+=1
		_beat=(_beat+1)%GAPS.size()
		_until=GAPS[_beat]
		_age=0.0
	else:
		_age=minf(DURATION,_age+dt)
	_effects.visible=_age<DURATION
	var sector:=-PI*.5+lerpf(-1.24,1.24,fposmod(float(_beat)*.618034,1.0))
	var source:=Vector3(cos(sector),0.0,sin(sector))
	for i in _crown_lamps.size():
		var lamp:=_crown_lamps[i]
		var light_gain:=maxf(0.0,source.dot(lamp.position.normalized()))
		(lamp.material_override as StandardMaterial3D).albedo_color=Color("#a9fff5").lerp(
			COLORS[_beat%COLORS.size()],light_gain*(1.0-smoothstep(.12,TRACE_TIME,_age)))
	if not _effects.visible:
		return
	var expansion:=smoothstep(TRACE_TIME,.95,_age)
	var fade:=smoothstep(0.0,.14,_age)*(1.0-smoothstep(.73,DURATION,_age))
	var bloom_center:=source*57.0+Vector3.UP*(32.0+float(_beat%3)*5.5)
	var trace_gain:=smoothstep(0.0,TRACE_TIME,_age)
	var cap_point:=_cap_point()
	var center:=cap_point.lerp(bloom_center,trace_gain)
	# Emit above the sealed art face; start the lift before spreading.
	center.y+=sin(trace_gain*PI)*14.0
	_trace_center=center
	for i in PARTICLES:
		var angle:=float(i)*TAU/float(PARTICLES)
		var layer:=float(i%4)
		# A suspended mandala blossoms in place, well outside the
		# playable deck and beneath the large show models.
		var spread:=expansion*(2.8+layer*1.8)
		var at:=center+Vector3(sin(angle)*spread,cos(angle)*spread,sin(angle*2.0+sector)*spread*.6)
		var factor:=maxf(.004,fade*(.76+layer*.14))
		var pose:=Basis(Vector3.UP,angle+_age).scaled_local(Vector3.ONE*factor)
		_points.set_instance_transform(i,Transform3D(pose,at))
		_points.set_instance_color(i,COLORS[(i+_beat)%COLORS.size()])

func _add_ornament(label: String,mesh: Mesh,at: Vector3,color: Color,unshaded:=true,parent:Node3D=null) -> MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.name=label
	item.mesh=mesh
	item.position=at
	item.material_override=_finish(color,false,unshaded)
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(self if parent==null else parent).add_child(item,true)
	return item

func _finish(color: Color,vertex_color:=false,unshaded:=true) -> StandardMaterial3D:
	var material:=StandardMaterial3D.new()
	material.albedo_color=color
	material.vertex_color_use_as_albedo=vertex_color
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if not unshaded:
		material.metallic=.55
		material.roughness=.46
	return material
