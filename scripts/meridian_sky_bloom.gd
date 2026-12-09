extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")
## Recreational arcade prop: rendered sparks and the existing character
## controller, with no physical projectile, combat damage or music hooks.

const SIGN := "SKY BLOOM"
const PORT_DECK_SITE := Vector3(-91.0,18.77,47.0)
const PAD_RADIUS := 2.6
const SPARK_COUNT := 68
const SHOW_LENGTH := 2.25
const REUSE_SECONDS := 2.45
const BRASS := Color("#ffd18b")
const AMBER := Color("#ed8c57")
const AQUA := Color("#92f6ee")
const SAFE_DECK := &"PortFlushUpperDeckBody"

enum Action { NONE, BLOOM, PLAYER }

var aiming := false
var pending := Action.NONE
var cooldown := 0.0
var preview_clear := false
var launch_count := 0
var display_count := 0
var _prism: Node3D
var _guide: MeshInstance3D
var _guide_mesh: ImmediateMesh
var _guide_material: StandardMaterial3D
var _spark_node: MultiMeshInstance3D
var _spark_mesh: MultiMesh
var _spark_life := 0.0
var _spark_at := Vector3.ZERO
var _spark_directions := PackedVector3Array()
var _spark_light := Color.WHITE
var _aim_refresh := 0.0

func build() -> void:
	name = "MeridianSkyBloom"
	position = PORT_DECK_SITE
	var base := _material(Color("#252434"))
	var bronze := _material(Color("#9c5a47"))
	var paint := _material(BRASS)
	var glow := _material(AQUA,true)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.14
	ring.outer_radius = 1.21
	ring.rings = 48
	ring.ring_segments = 6
	_mesh(self,"ArcadePadInlay",ring,glow,Vector3(0,.014,0))
	var block := BoxMesh.new()
	block.size = Vector3(.54,.31,1.82)
	for sign_side: float in [-1.0,1.0]:
		var shoulder := _mesh(self,"FestivalWing",block,base,Vector3(sign_side*1.54,.19,.34))
		shoulder.rotation.y = sign_side*.36
		var jewel := PrismMesh.new()
		jewel.size = Vector3(.47,1.28,.63)
		var ornament := _mesh(self,"LanternPrism",jewel,bronze,Vector3(sign_side*1.55,1.0,.82))
		ornament.rotation.z = sign_side*.44
		var inset := SphereMesh.new()
		inset.radius=.16
		inset.height=.32
		_mesh(self,"FestivalGem",inset,glow,Vector3(sign_side*1.55,1.18,1.09))
	# Readable venue markings identify the surveyed direction without
	# making walls, steps or obstacles for ordinary rooftop traversal.
	var dash := BoxMesh.new()
	dash.size = Vector3(.047,.013,.72)
	for i in range(6):
		var at := 2.2+i*1.44
		for side: float in [-1.0,1.0]:
			_mesh(self,"ArcadeLaneLight",dash,glow,Vector3(side*1.85,.016,at))
	_prism = Node3D.new()
	add_child(_prism)
	_prism.position = Vector3(0,1.13,-1.62)
	var wreath := TorusMesh.new()
	wreath.inner_radius = .46
	wreath.outer_radius = .52
	wreath.rings = 32
	wreath.ring_segments = 6
	var decoration := _mesh(_prism,"OpenLightWreath",wreath,paint,Vector3.ZERO)
	decoration.rotation.x = PI*.5
	for i in 6:
		var jewel := PrismMesh.new()
		jewel.size = Vector3(.19,.31,.2)
		var angle := float(i)*TAU/6.0
		var accent := _mesh(_prism,"FloatingPetal",jewel,glow,Vector3(cos(angle)*.68,sin(angle)*.68,0))
		accent.rotation.z = angle-PI*.5
	var label := Label3D.new()
	label.name = "RecreationSign"
	label.text = SIGN + "  /  " + ShipIdentity.CAPS + " RECREATION"
	label.font_size = 32
	label.outline_size = 7
	label.pixel_size = .006
	label.modulate = BRASS
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0,2.2,-1.15)
	add_child(label)
	_guide_mesh = ImmediateMesh.new()
	_guide_material = _material(AQUA,true)
	_guide = _mesh(self,"ProjectedGameArc",_guide_mesh,_guide_material,Vector3.ZERO)
	_guide.hide()
	_build_sparks()
	set_process(false)

func can_begin(feet: Vector3) -> bool:
	if not feet.is_finite() or cooldown>0.0:
		return false
	var at := to_local(feet)
	return absf(at.y)<.48 and Vector2(at.x,at.z).length()<PAD_RADIUS

func stop() -> void:
	aiming = false
	pending = Action.NONE
	preview_clear = false
	_aim_refresh = 0.0
	_guide.hide()
	_prism.rotation = Vector3.ZERO

func request(action: int) -> void:
	if aiming and pending==Action.NONE and action in [Action.BLOOM,Action.PLAYER]:
		pending = action

func tick_aim(actor: CharacterBody3D, look: Vector3, gravity: float, delta: float) -> int:
	if not aiming or not can_begin(actor.global_position):
		stop()
		return Action.NONE
	_aim_refresh-=delta
	if pending==Action.NONE and _aim_refresh>0.0:
		return Action.NONE
	_aim_refresh=.085
	var solution := launch_path(actor,look,gravity)
	preview_clear = not solution.is_empty()
	_draw_guide(solution.get("points",PackedVector3Array()))
	var action := pending
	pending = Action.NONE
	if action==Action.NONE or not preview_clear:
		return Action.NONE
	var impulse: Vector3 = solution.velocity
	var preview_endpoint: Vector3 = solution.points[solution.points.size()>>1]
	_start_sparks(preview_endpoint+Vector3.UP*1.7)
	if action==Action.PLAYER:
		actor.velocity = impulse
		launch_count += 1
	stop()
	return action

func launch_path(actor: CharacterBody3D, look: Vector3, gravity: float) -> Dictionary:
	if not look.is_finite() or gravity<=0.0 or not actor.is_on_floor() or not can_begin(actor.global_position):
		return {}
	var direction := global_basis.inverse()*look
	var planar := Vector2(direction.x,direction.z)
	if planar.length_squared()<.025 or planar.normalized().y < .68:
		return {}
	var left_right := clampf(atan2(planar.x,planar.y),-.42,.42)
	var aimed_height := clampf(direction.y,-.24,.28)
	var local_impulse := Vector3(sin(left_right)*9.2,11.7+aimed_height*3.7,cos(left_right)*9.2)
	var impulse := global_basis*local_impulse
	var from: Vector3 = actor.global_position
	var support := _floor(from,actor.get_rid())
	if support.is_empty() or support.collider.name!=SAFE_DECK:
		return {}
	var time := 2.0*impulse.y/gravity
	var points := PackedVector3Array([from+Vector3.UP*.07])
	var pose := actor.global_transform
	for i in range(1,17):
		var t := time*float(i)/16.0
		var target := from+impulse*t-Vector3.UP*.5*gravity*t*t+Vector3.UP*.07
		pose.origin = points[points.size()-1]
		if actor.test_move(pose,target-pose.origin,null,.025):
			return {}
		points.append(target)
	var end := points[-1]
	# Confirm a generous footing strip around the entire landing point;
	# reject a lip, stair, open sky, or a newly closed structural change.
	for shift: Vector3 in [Vector3.ZERO,Vector3.LEFT*.65,Vector3.RIGHT*.65,Vector3.FORWARD*.65,Vector3.BACK*.65]:
		var landing := _floor(end+shift,actor.get_rid())
		if landing.is_empty() or landing.collider!=support.collider or absf(landing.position.y-from.y)>.23:
			return {}
	return {"points":points,"velocity":impulse}

func _floor(from: Vector3, actor: RID) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from+Vector3.UP*.28,from-Vector3.UP*.44,1,[actor])
	return get_world_3d().direct_space_state.intersect_ray(ray)

func _draw_guide(points: PackedVector3Array) -> void:
	_guide.hide()
	_guide_mesh.clear_surfaces()
	if points.size()<2:
		return
	_guide_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(0,points.size()-1,2):
		_guide_mesh.surface_add_vertex(to_local(points[i]+Vector3.UP*.23))
		_guide_mesh.surface_add_vertex(to_local(points[i+1]+Vector3.UP*.23))
	_guide_mesh.surface_end()
	_guide.show()
	_prism.look_at(points[points.size()>>1]+Vector3.UP*.55)

func _build_sparks() -> void:
	_spark_mesh = MultiMesh.new()
	_spark_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_spark_mesh.use_colors = true
	var jewel := PrismMesh.new()
	jewel.size = Vector3(.14,.22,.12)
	_spark_mesh.mesh = jewel
	_spark_mesh.instance_count = SPARK_COUNT
	_spark_node = MultiMeshInstance3D.new()
	_spark_node.name = "CarnivalSparkDisplay"
	_spark_node.multimesh = _spark_mesh
	_spark_node.material_override = _material(Color.WHITE,true,true)
	_spark_node.custom_aabb = AABB(Vector3(-24,-9,-28),Vector3(48,25,56))
	_spark_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spark_node)
	_spark_node.hide()

func _start_sparks(endpoint: Vector3) -> void:
	display_count += 1
	cooldown = REUSE_SECONDS
	_spark_life = SHOW_LENGTH
	_spark_at = to_local(endpoint)
	_spark_directions.clear()
	_spark_light = [AMBER,AQUA,Color("#ef99dd")][(display_count-1)%3]
	var rng := RandomNumberGenerator.new()
	rng.seed = 72103+display_count*131
	for i in SPARK_COUNT:
		var slice := float(i)*2.399963
		var height := rng.randf_range(-.50,.78)
		_spark_directions.append(Vector3(cos(slice),height,sin(slice))*rng.randf_range(1.7,3.35))
	# Upload the new show before exposing the reused multimesh. Otherwise
	# a frame can display stale particles from the preceding show.
	_update_spark_visuals(0.0)
	_spark_node.show()
	set_process(true)

func _process(delta: float) -> void:
	cooldown = maxf(0.0,cooldown-delta)
	_spark_life = maxf(0.0,_spark_life-delta)
	if _spark_life<=0.0:
		_spark_node.hide()
		if cooldown<=0.0:
			set_process(false)
		return
	_update_spark_visuals(SHOW_LENGTH-_spark_life)

func _update_spark_visuals(time: float) -> void:
	var visible_scale := smoothstep(.0,.15,time)*(1.0-smoothstep(1.6,SHOW_LENGTH,time))
	for i in SPARK_COUNT:
		var travel := _spark_directions[i]*minf(time,1.35)
		var at := _spark_at+travel-Vector3.UP*time*time*.54
		var twinkle := .62+.38*sin(time*12.0+float(i))
		var size_out := maxf(.015,visible_scale*(.43+.77*twinkle))
		_spark_mesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*size_out),at))
		_spark_mesh.set_instance_color(i,_spark_light.lerp(BRASS,twinkle*.92))

func _mesh(parent: Node3D, label: String, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	item.material_override = material
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.position = at
	parent.add_child(item)
	return item

func _material(ink: Color, lit := false, colored := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = ink
	material.roughness=.58
	material.vertex_color_use_as_albedo = colored
	if lit:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
