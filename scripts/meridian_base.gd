extends Node3D
## Meridian's airborne dispatch station. All station elements share the Basin
## ground datum; the ramp has a continuous walkable surface from deck to plaza.
const SPAWN_OFFSET := Vector3(0.0,9.16,8.0)
const RAMP_FOOT := Vector3(0.0,0.0,54.0)
const RAMP_TOP := Vector3(0.0,9.0,16.0)
const RAMP_WIDTH := 8.8
const DECK_TOP := 9.0
const FIXED_TICK := 0.12
const BLUE := Color("#67ddd8")
const AMBER := Color("#ffb55e")
const INK := Color("#b5f4e8")

var _materials: Dictionary = {}
var _box_cache: Dictionary = {}
var _body: StaticBody3D
var _enemy_provider: Callable
var _turrets: Array[Dictionary] = []
var _active := false
var _time := 0.0
var _pulse_elapsed := 0.0
var _signal_mesh: BoxMesh
var _built := false

func build(enemy_provider: Callable) -> void:
	if _built:
		return
	_built = true
	_enemy_provider = enemy_provider
	_set_materials()
	_body = StaticBody3D.new()
	_body.name = "HoverStationCollision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_build_deck()
	_build_ramp()
	_build_engines()
	_build_guard(1.0)
	_build_guard(-1.0)
	_flush_boxes()

func set_defense_active(enabled: bool) -> void:
	_active = enabled
	if not _active:
		for turret: Dictionary in _turrets:
			turret["beam"].hide()

func _set_materials() -> void:
	_paint(&"steel", Color("#263c4c"),0.65,0.3)
	_paint(&"dark", Color("#17232f"),0.81,0.25)
	_paint(&"trim", Color("#537383"),0.58,0.37)
	_paint(&"oxide", Color("#a75436"),0.79,0.13)
	_paint(&"bone", Color("#e3c79a"),0.75,0.14)
	_paint(&"signal", BLUE,0.52,0.04,0.72)
	_paint(&"amber", AMBER,0.64,0.03,0.48)
	_paint(&"beam", Color("#9affee"),0.45,0.04,1.28)
	_paint(&"glass", Color("#9cebe547"),0.08,0.28)
	_materials[&"glass"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[&"glass"].cull_mode = BaseMaterial3D.CULL_DISABLED
	# Smooth-tapered flame volumes with a shared world-time shader; no particles
	# are created during play and no small objects are updated on individual ticks.
	var flame := Shader.new()
	flame.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
varying float falloff_y;
void vertex(){
	falloff_y = clamp(VERTEX.y + 0.5,0.0,1.0);
	float flutter = 1.0 + 0.055*sin(TIME*20.0 + falloff_y*21.0);
	VERTEX.xz *= flutter;
}
void fragment(){
	float pulse = 0.78 + sin(TIME*23.0 + falloff_y*33.0)*0.11;
	ALBEDO = mix(vec3(0.12,0.44,0.94),vec3(0.56,1.0,0.93),falloff_y);
	ALPHA = pulse * smoothstep(0.0,0.55,falloff_y) * 0.55;
}
"""
	var glow := ShaderMaterial.new()
	glow.shader = flame
	_materials[&"flame"] = glow
	_signal_mesh = BoxMesh.new()
	_signal_mesh.material = _materials[&"beam"]

func _paint(key: StringName, tint: Color, rough: float, metal: float, emission: float = 0.0) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = rough
	material.metallic = metal
	material.emission_enabled = emission > 0.0
	material.emission = tint
	material.emission_energy_multiplier = emission
	_materials[key] = material

func _build_deck() -> void:
	_box(Vector3(0,8.67,-0.7),Vector3(41.8,0.66,34.2),&"steel",true)
	_box(Vector3(0,7.60,-0.8),Vector3(38.6,1.50,31.2),&"dark",true)
	_box(Vector3(0,6.60,-0.8),Vector3(30.8,0.54,25.8),&"trim",true)
	_box(Vector3(0,9.012,1.9),Vector3(7.9,0.028,28.0),&"dark")
	_box(Vector3(0,13.28,-5.0),Vector3(41.0,0.55,24.8),&"steel",true)
	_box(Vector3(0,13.78,-5.0),Vector3(37.2,0.53,20.9),&"dark",true)
	for s: float in [-1.0,1.0]:
		_box(Vector3(s*3.86,9.033,1.9),Vector3(0.095,0.023,28.0),&"signal")
		# Structural jambs and glass handled as independent silhouettes.
		for i in 4:
			var z := -14.0 + float(i)*6.51
			_frame(Vector3(s*20.6,11.01,z),6.35,PI*0.5)
		for x: float in [8.7,16.9]:
			_box(Vector3(s*x,10.58,7.8),Vector3(5.5,3.1,0.55),&"dark",true)
		_box(Vector3(s*14.0,9.74,15.62),Vector3(13.7,1.48,0.34),&"steel",true)
		_box(Vector3(s*14.0,10.51,15.62),Vector3(13.7,0.11,0.42),&"amber")
		for i in 3:
			var x := s*(7.1 + float(i)*3.68)
			_box(Vector3(x,9.35,-8.0),Vector3(2.1,0.71,1.2),&"oxide",true)
			_box(Vector3(x,9.79,-8.31),Vector3(1.78,0.21,0.46),&"trim")
			_box(Vector3(x,9.923,-8.31),Vector3(1.38,0.029,0.25),&"signal")
		# Interior waiting benches and external offset fins read at different scales.
		# Alternating armored panels on the floating hull, with radiator wells
		# and an exposed lower power bus that read from the ground.
		for i in 11:
			var panel_z := -15.1+float(i)*2.83
			var edge := Vector3(s*20.83,8.35,panel_z)
			var panel_paint: StringName = &"oxide" if i%4 == 1 else &"trim"
			_box(edge,Vector3(0.23,0.45,2.56),panel_paint)
			_box(edge+Vector3(s*0.15,0.0,0),Vector3(0.08,0.17,1.93),&"dark")
			if i%2 == 0:
				_box(edge+Vector3(s*0.21,0.0,0.91),Vector3(0.05,0.11,0.19),&"amber")
		_shaft(Vector3(s*14.1,7.03,-13.6),Vector3(s*14.1,7.03,13.6),0.15,&"signal")
		for j in 3:
			var z := -11.0+float(j)*4.7
			_box(Vector3(s*16.6,9.35,z),Vector3(1.1,0.68,3.6),&"steel",true)
			_box(Vector3(s*17.0,9.67,z),Vector3(0.24,0.56,3.6),&"oxide",true)
			_box(Vector3(s*20.4,8.36,9.1+float(j)*2.0),Vector3(0.9,0.32,1.5),&"oxide",true)
		_shaft(Vector3(s*10.0,13.99,-8.9),Vector3(s*13.3,17.8,-8.9),0.25,&"steel",true)
		_box(Vector3(s*13.3,17.81,-8.9),Vector3(0.65,0.22,2.2),&"signal")
		_box(Vector3(s*19.8,10.21,11.58),Vector3(0.25,2.4,7.25),&"steel",true)
		_box(Vector3(s*20.1,10.72,11.58),Vector3(0.22,0.18,7.25),&"amber")
	for i in 6:
		_frame(Vector3(-16.8+float(i)*6.72,11.01,-17.52),6.55,0.0)
	for z: float in [-14,-7,0,7.0]:
		_box(Vector3(0,13.0,z),Vector3(37.0,0.22,0.40),&"trim",true)
		_box(Vector3(0,12.863,z),Vector3(6.7,0.034,0.081),&"signal")
	for z: float in [10.2,12.5,14.8]:
		for s: float in [-1.0,1.0]:
			_shaft(Vector3(s*0.84,9.052,z-0.43),Vector3(0,9.052,z+0.43),0.088,&"amber")
	_box(Vector3(0,9.38,-13.74),Vector3(5.8,0.76,1.45),&"dark",true)
	_box(Vector3(0,9.775,-13.74),Vector3(5.4,0.074,1.0),&"trim")
	_box(Vector3(0,9.818,-13.74),Vector3(4.2,0.027,0.55),&"signal")
	_label("MERIDIAN EXCHANGE",Vector3(0,12.26,-16.89),0.0,64,0.022,INK)
	_label("CENTRAL DISPATCH  /  ASHFALL BASIN",Vector3(0,11.68,-16.86),0.0,27,0.014,AMBER)
	_label("SURFACE RAMP",Vector3(0,12.54,7.38),PI,48,0.013,INK)
	_label("DIRECT ACCESS  /  NO DRILL REQUIRED",Vector3(0,11.96,7.38),PI,25,0.012,AMBER)
	_label("MERIDIAN  /  ARRIVAL DECK",Vector3(0,12.56,8.18),0.0,48,0.016,INK)
	# Lettering is backed, not a floating prompt across a window.
	_box(Vector3(0,12.27,7.80),Vector3(9.0,1.45,0.64),&"dark",true)
	_box(Vector3(0,11.57,7.38),Vector3(8.8,0.095,0.075),&"amber")
	_box(Vector3(0,11.57,8.19),Vector3(8.8,0.095,0.075),&"signal")

func _frame(at: Vector3, width: float, yaw: float) -> void:
	var flat := Basis(Vector3.UP,yaw)
	for row: float in [-1.64,1.70]:
		_box(at + Vector3.UP*row,Vector3(width+0.17,0.67,0.42),&"steel",true,flat)
	for s: float in [-1.0,1.0]:
		_box(at+flat*Vector3(s*width*0.5,0,0),Vector3(0.25,3.56,0.43),&"steel",true,flat)
	_box(at,Vector3(width-0.19,3.23,0.095),&"glass",true,flat)
	_box(at+flat*Vector3(0,-1.285,-0.24),Vector3(width,0.082,0.22),&"signal",false,flat)
	_box(at+flat*Vector3(0,1.28,0.21),Vector3(width-0.72,0.065,0.08),&"trim",false,flat)

func _build_ramp() -> void:
	var span := RAMP_FOOT - RAMP_TOP
	var ramp_forward := span.normalized()
	var ramp_up := ramp_forward.cross(Vector3.RIGHT)
	var incline := Basis(Vector3.RIGHT,ramp_up,ramp_forward)
	var center := (RAMP_TOP+RAMP_FOOT)*0.5
	_box(center-ramp_up*0.268,Vector3(RAMP_WIDTH,0.54,span.length()+0.16),&"steel",true,incline)
	for i in 16:
		var t := (float(i)+0.5)/16.0
		var station := RAMP_TOP.lerp(RAMP_FOOT,t)
		_box(station+ramp_up*0.014,Vector3(7.29,0.026,0.125),&"trim",false,incline)
		for s: float in [-1.0,1.0]:
			_box(station+Vector3(s*3.92,0.024,0),Vector3(0.18,0.041,span.length()/16.1),&"amber",false,incline)
			_box(station+Vector3(s*4.24,0.575,0),Vector3(0.16,1.21,0.17),&"steel",true)
	for s: float in [-1.0,1.0]:
		var cross := Vector3(s*4.24,1.15,0)
		_shaft(RAMP_TOP+cross,RAMP_FOOT+cross,0.16,&"trim",true)
		_shaft(RAMP_TOP+cross-Vector3.UP*0.53,RAMP_FOOT+cross-Vector3.UP*0.53,0.10,&"steel",true)
		_box(Vector3(s*5.47,0.62,54.1),Vector3(0.74,1.25,1.26),&"steel",true)
		_box(Vector3(s*5.47,1.28,54.1),Vector3(0.67,0.18,1.15),&"signal")
	_box(Vector3(0,0.008,55.86),Vector3(RAMP_WIDTH,0.16,4.10),&"dark",true)
	_box(Vector3(0,0.099,57.05),Vector3(8.5,0.02,0.19),&"signal")

func _build_engines() -> void:
	for s: float in [-1.0,1.0]:
		for z: float in [-10.2,8.8]:
			var at := Vector3(s*16.65,6.54,z)
			_box(at+Vector3.UP*0.93,Vector3(5.1,2.32,5.1),&"oxide",true)
			_tube(at-Vector3.UP*0.35,2.75,2.1,1.13,&"steel",true)
			_tube(at-Vector3.UP*1.02,2.30,1.98,0.31,&"trim",true)
			_tube(at-Vector3.UP*1.24,2.01,1.95,0.17,&"signal")
			for i in 6:
				var angle := TAU*float(i)/6.0
				var offset := Vector3(cos(angle),0,sin(angle))*2.18
				_box(at+offset+Vector3.UP*0.42,Vector3(0.82,1.46,0.69),&"dark",true,Basis(Vector3.UP,-angle))
			var torch := _tube(at-Vector3.UP*3.6,2.0,0.40,1.0,&"flame")
			torch.scale.y = 4.52
			var light := OmniLight3D.new()
			light.position = at-Vector3.UP*3.1
			light.light_color = BLUE
			light.light_energy = 0.68
			light.omni_range = 11.0
			add_child(light)

func _build_guard(s: float) -> void:
	var at := Vector3(s*7.09,6.35,25.1)
	var footing := Vector3(at.x,0,at.z)
	_box(footing+Vector3.UP*0.31,Vector3(2.9,0.67,3.4),&"steel",true)
	_shaft(footing+Vector3.UP*0.27,at-Vector3.UP*0.31,0.94,&"steel",true)
	_shaft(footing+Vector3(s*1.09,0.1,0.89),at-Vector3.UP*0.15,0.28,&"trim",true)
	_tube(at-Vector3.UP*0.26,0.83,0.81,0.47,&"oxide",true)
	var pivot := Node3D.new()
	pivot.name = "RampSentinelLeft" if s < 0.0 else "RampSentinelRight"
	pivot.position = at
	pivot.rotation.y = PI
	add_child(pivot)
	_dynamic_box(pivot,Vector3.ZERO,Vector3(1.1,0.69,0.75),&"trim")
	_dynamic_box(pivot,Vector3(0,0,-0.37),Vector3(0.67,0.37,1.03),&"steel")
	_dynamic_box(pivot,Vector3(0,0,-0.90),Vector3(0.42,0.24,0.08),&"signal")
	_dynamic_box(pivot,Vector3(0,0.37,0.027),Vector3(0.69,0.069,0.52),&"amber")
	var beam := MeshInstance3D.new()
	beam.mesh = _signal_mesh
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.hide()
	add_child(beam)
	_turrets.append({"pivot":pivot,"beam":beam,"last":-1.05-float(_turrets.size())*0.22,"flash_to":0.0})

func _physics_process(delta: float) -> void:
	if not _built:
		return
	_time += delta
	for turret: Dictionary in _turrets:
		if turret["beam"].visible and _time >= float(turret["flash_to"]):
			turret["beam"].hide()
	if not _active or not _enemy_provider.is_valid():
		return
	_pulse_elapsed += delta
	if _pulse_elapsed < FIXED_TICK:
		return
	_pulse_elapsed = 0.0
	var targets: Array = _enemy_provider.call()
	var state := get_world_3d().direct_space_state
	# A bounded fantasy energy pulse that requires an unobstructed exterior
	# enemy in the ramp zone. It never targets the player or training dummies.
	for turret: Dictionary in _turrets:
		if _time - float(turret["last"]) < 0.86:
			continue
		var pivot: Node3D = turret["pivot"]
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
			var d := pivot.global_position.distance_squared_to(aim)
			if d >= d_best:
				continue
			var query := PhysicsRayQueryParameters3D.create(pivot.global_position+(aim-pivot.global_position).normalized()*0.93,aim,1)
			if not state.intersect_ray(query).is_empty():
				continue
			nearest = candidate
			point = aim
			d_best = d
		if not is_instance_valid(nearest):
			continue
		var n := (point-pivot.global_position).normalized()
		if absf(n.dot(Vector3.UP)) > 0.995:
			continue
		pivot.look_at(point)
		var world_from := pivot.global_position+n*0.93
		var beam: MeshInstance3D = turret["beam"]
		var v := point-world_from
		if v.length_squared() <= 0.001:
			continue
		beam.global_transform = Transform3D(Basis(Quaternion(Vector3.UP,v.normalized())).scaled_local(Vector3(0.052,v.length(),0.052)),(point+world_from)*0.5)
		turret["flash_to"] = _time+0.10
		turret["last"] = _time
		beam.show()
		nearest.call(&"take_damage", 24.0)

func _shape(shape: Shape3D, at: Vector3, basis: Basis) -> void:
	var fixture := CollisionShape3D.new()
	fixture.shape = shape
	fixture.transform = Transform3D(basis,at)
	_body.add_child(fixture)

func _box(at: Vector3, size: Vector3, paint: StringName, solid: bool=false, basis: Basis=Basis.IDENTITY) -> void:
	if not _box_cache.has(paint):
		_box_cache[paint] = []
	_box_cache[paint].append(Transform3D(basis.scaled_local(size),at))
	if solid:
		var block := BoxShape3D.new()
		block.size = size
		_shape(block,at,basis)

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
		_shape(tube.create_convex_shape(),at,Basis.IDENTITY)
	return instance

func _dynamic_box(parent: Node3D,at: Vector3,size: Vector3,paint: StringName) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _materials[paint]
	var instance := MeshInstance3D.new()
	instance.position = at
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func _label(words: String,at: Vector3,yaw: float,font_px: int,scale_px: float,ink: Color) -> void:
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
	add_child(sign)

func _flush_boxes() -> void:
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
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
	_box_cache.clear()
