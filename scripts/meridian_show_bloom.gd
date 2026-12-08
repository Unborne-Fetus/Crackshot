extends Node3D
## A theatrical hologram at the shared show collar. Neither the ring nor
## the light fragments own physics, inputs, damage, or avatar motion.

const PARTICLES := 48
const ORNAMENT_SIZE := Vector3(1.0,.35,1.0)
const DURATION := 2.1
const GAPS := [.48,3.8,2.85,4.7,3.25,5.25,3.05,4.15]
const COLORS := [Color("#8cefe4"),Color("#ffc48a"),Color("#f895d8"),Color("#b7d9fa")]

var cue_count := 0
var _beat := 0
var _until := GAPS[0]
var _age := DURATION
var _effects: MultiMeshInstance3D
var _points: MultiMesh

func _ready() -> void:
	var rim := TorusMesh.new()
	rim.inner_radius=2.85
	rim.outer_radius=3.68
	rim.rings=36
	rim.ring_segments=7
	_add_ornament("BroadLanternRing",rim,Vector3.ZERO,Color("#82404f"))
	var bands := TorusMesh.new()
	bands.inner_radius=3.44
	bands.outer_radius=3.58
	bands.rings=36
	bands.ring_segments=5
	_add_ornament("OpalLightBand",bands,Vector3.UP*.24,Color("#91edde"))
	var tile := PrismMesh.new()
	tile.size = ORNAMENT_SIZE
	for i in 12:
		var azimuth := float(i)*TAU/12.0
		var leaf := _add_ornament("CrownPetal",tile,Vector3(cos(azimuth)*3.36,.38,sin(azimuth)*3.36),COLORS[i%COLORS.size()])
		leaf.rotation.y=PI*.5-azimuth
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

func tick(enabled: bool,dt: float) -> void:
	visible=enabled
	if not enabled:
		_until=GAPS[0]
		_beat=0
		_age=DURATION
		_effects.hide()
		return
	if dt<=0.0:
		return
	_until-=dt
	if _until<=0.0:
		cue_count+=1
		_beat=(_beat+1)%GAPS.size()
		_until=GAPS[_beat]
		_age=0.0
	_age=minf(DURATION,_age+dt)
	_effects.visible=_age<DURATION
	if not _effects.visible:
		return
	var expansion:=smoothstep(0.0,.85,_age)
	var fade:=smoothstep(0.0,.14,_age)*(1.0-smoothstep(.73,DURATION,_age))
	var sector:=float(_beat)*2.399963
	for i in PARTICLES:
		var angle:=float(i)*TAU/float(PARTICLES)
		var layer:=float(i%4)
		# A suspended mandala blossoms in place, well outside the
		# playable deck and beneath the large show models.
		var spread:=expansion*(2.8+layer*1.8)
		var center:=Vector3(cos(sector)*57.0,32.0+float(_beat%3)*5.5,sin(sector)*57.0)
		var at:=center+Vector3(sin(angle)*spread,cos(angle)*spread,sin(angle*2.0+sector)*spread*.6)
		var factor:=maxf(.004,fade*(.76+layer*.14))
		var pose:=Basis(Vector3.UP,angle+_age).scaled_local(Vector3.ONE*factor)
		_points.set_instance_transform(i,Transform3D(pose,at))
		_points.set_instance_color(i,COLORS[(i+_beat)%COLORS.size()])

func _add_ornament(label: String,mesh: Mesh,at: Vector3,color: Color) -> MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.name=label
	item.mesh=mesh
	item.position=at
	item.material_override=_finish(color)
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item,true)
	return item

func _finish(color: Color,vertex_color:=false) -> StandardMaterial3D:
	var material:=StandardMaterial3D.new()
	material.albedo_color=color
	material.vertex_color_use_as_albedo=vertex_color
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
