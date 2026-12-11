extends Node3D
## Imported, cosmetic Bronze Marshal. The old procedural rig remains the
## fallback and continues to supply the existing first-person arm anchors.
const MODEL_PATH := "res://art/player/bronze_marshal.glb"
const GAME_SCALE := 0.72
const HipAccessory := preload("res://scripts/player_holster.gd")
const Contacts := preload("res://scripts/marshal_contact_parts.gd")
static var _preview: ArrayMesh
static var _reflection_parts: Dictionary = {}
const GAIT_CLIPS := ["walk", "sprint", "crouch_walk"]
const GAIT_START_SPEED := .37
const GAIT_STOP_SPEED := .26
const LOOPING := ["idle","walk","sprint","crouch","crouch_walk","fall","slide","aim","climb","ride"]
# Pitch corrections for the six imported slide joint tracks, in degrees.
# The left boot leads; the right heel tucks underneath a bent knee.
const SLIDE_PITCH := {
	&"thigh.L": -1.1, &"shin.L": 11.3, &"foot.L": -7.2,
	&"thigh.R": -9.8, &"shin.R": -18.6, &"foot.R": 33.4,
}
const SLIDE_CLIP := "field_pose/slide"
static var _field_slide_library: AnimationLibrary
var _animation: AnimationPlayer
var _current := ""
var _grounded := true
var _landing := 0.0
var _gait_active := false
var _gait_phase := 0.0
var _gait_memory := 0.0
var _gait_rate := 1.0
var _air_rising := false
var _air_speed := 0.0
var _landing_rate := 1.0

func reset_locomotion() -> void:
	# No paused pose or impact can leak back from riding or climbing.
	_grounded = true
	_landing = 0.0
	_air_rising = false
	_air_speed = 0.0
	_gait_active = false
	_gait_memory = 0.0
	_gait_rate = 1.0

static func available() -> bool:
	return ResourceLoader.exists(MODEL_PATH,"PackedScene")

static func build(lower_only: bool) -> Node3D:
	if not available():
		return null
	var resource := ResourceLoader.load(MODEL_PATH,"PackedScene") as PackedScene
	if resource==null:
		return null
	var wrapper := Node3D.new()
	wrapper.set_script(load("res://scripts/bronze_marshal.gd"))
	var body := resource.instantiate() as Node3D
	if body==null:
		wrapper.free()
		return null
	wrapper.add_child(body)
	body.scale = Vector3.ONE*GAME_SCALE
	var meshes := body.find_children("*","MeshInstance3D",true,false)
	var players := body.find_children("*","AnimationPlayer",true,false)
	if meshes.is_empty() or players.is_empty():
		wrapper.free()
		return null
	for child in meshes:
		var instance := child as MeshInstance3D
		if instance.mesh == null:
			continue
		for i in instance.mesh.get_surface_count():
			instance.set_surface_override_material(i, Contacts.vertex_paint(instance.mesh, i))
	if lower_only:
		var kept := 0
		for child in meshes:
			var instance := child as MeshInstance3D
			var original := instance.mesh
			if original==null:
				continue
			var filtered := ArrayMesh.new()
			for i in original.get_surface_count():
				var paint := instance.get_active_material(i)
				if paint==null or not paint.resource_name.to_lower().begins_with("fps_lower_"):
					continue
				var flags: int = original.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
				filtered.add_surface_from_arrays(original.surface_get_primitive_type(i),original.surface_get_arrays(i),[],{},flags)
				filtered.surface_set_material(filtered.get_surface_count()-1,paint)
				kept += 1
			if filtered.get_surface_count()>0:
				for i in original.get_surface_count():
					instance.set_surface_override_material(i, null)
				instance.mesh = filtered
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				instance.hide()
		if kept==0:
			wrapper.free()
			return null
	wrapper.set("_animation",players[0])
	var animator := players[0] as AnimationPlayer
	# The visible first-person legs follow the controller's elapsed time,
	# not a second independently scheduled animation update.
	if lower_only:
		animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_attach_field_slide(animator)
	for clip in LOOPING:
		if animator.has_animation(clip):
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if not lower_only:
		HipAccessory.attach_standing_preview(wrapper)
	wrapper.call("play_clip","idle")
	return wrapper

static func _attach_field_slide(animator: AnimationPlayer) -> void:
	if not animator.has_animation("slide"):
		return
	if _field_slide_library==null:
		# Never mutate animation resources shared with the imported model or
		# gear previews. All lower rigs can share this one derived clip.
		var slide := animator.get_animation("slide").duplicate() as Animation
		for track in slide.get_track_count():
			var path := slide.track_get_path(track)
			if slide.track_get_type(track)!=Animation.TYPE_ROTATION_3D or path.get_subname_count()!=1:
				continue
			var bone := path.get_subname(0)
			if not SLIDE_PITCH.has(bone):
				continue
			var turn := Quaternion(Vector3.RIGHT,deg_to_rad(float(SLIDE_PITCH[bone])))
			for key in slide.track_get_key_count(track):
				var original: Quaternion = slide.track_get_key_value(track,key)
				slide.track_set_key_value(track,key,(original*turn).normalized())
		slide.loop_mode = Animation.LOOP_LINEAR
		_field_slide_library = AnimationLibrary.new()
		_field_slide_library.add_animation(&"slide",slide)
	animator.add_animation_library(&"field_pose",_field_slide_library)

func play_clip(clip: String, blend := 0.12) -> void:
	if _animation==null or _current==clip or not _animation.has_animation(clip):
		return
	_current = clip
	_animation.play(clip,blend)

func locomotion(velocity: Vector3, grounded: bool, crouched: bool, sliding: bool, sprinting: bool, delta: float) -> void:
	var dt := clampf(delta,0.0,.1)
	var pace := Vector2(velocity.x,velocity.z).length()
	if not grounded:
		if _grounded:
			_air_rising = velocity.y>.18
			_air_speed = 0.0
		elif velocity.y<-.32:
			_air_rising = false
		elif velocity.y>1.0:
			# A real air jump can re-enter ascent; apex jitter cannot.
			_air_rising = true
		_air_speed = maxf(_air_speed,-velocity.y)
	elif not _grounded:
		# Small step-downs should not play a full braced landing. A larger
		# impact gets a longer recovery and a stronger compression.
		var impact := smoothstep(1.35,13.0,_air_speed)
		_landing = lerpf(.10,.24,impact) if _air_speed>1.35 else 0.0
		_landing_rate = lerpf(1.30,.90,impact)
	_grounded = grounded
	_landing = maxf(0.0,_landing-dt)
	_gait_active = grounded and not sliding and pace > (GAIT_STOP_SPEED if _gait_active else GAIT_START_SPEED)
	var clip := "idle"
	if not grounded:
		clip = "jump" if _air_rising else "fall"
	elif sliding:
		clip = SLIDE_CLIP if is_instance_valid(_animation) and _animation.has_animation(SLIDE_CLIP) else "slide"
	elif _landing > 0.0:
		clip = "land"
	elif crouched:
		clip = "crouch_walk" if _gait_active else "crouch"
	elif _gait_active:
		clip = "sprint" if sprinting else "walk"
	if not is_instance_valid(_animation):
		return
	if _current in GAIT_CLIPS:
		_gait_phase = fposmod(_animation.current_animation_position / maxf(.001,_animation.current_animation_length),1.0)
		_gait_memory = .72
	else:
		_gait_memory = maxf(0.0,_gait_memory-dt)
	if _current != clip and _animation.has_animation(clip):
		# Contact phase survives short airborne, slide and landing breaks,
		# rather than resetting the front foot as soon as movement resumes.
		var blend := .13
		if clip==SLIDE_CLIP or clip=="land":
			blend = .075
		elif clip=="fall":
			blend = .17
		elif _current==SLIDE_CLIP or _current=="land":
			blend = .16
		play_clip(clip,blend)
		if clip in GAIT_CLIPS and _gait_memory>0.0:
			_animation.seek(_gait_phase*_animation.current_animation_length)
	var rate := 1.0
	match _current:
		"walk": rate=clampf(pace/4.5,.42,1.8)
		"sprint": rate=clampf(pace/8.0,.65,1.8)
		"crouch_walk": rate=clampf(pace/2.4,.45,1.65)
		"land": rate=_landing_rate
	_gait_rate = lerpf(_gait_rate,rate,1.0-exp(-dt*13.0))
	_animation.speed_scale = _gait_rate if _current in GAIT_CLIPS else rate
	if _animation.callback_mode_process==AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		_animation.advance(dt)

## Replace the stale baked field-suit exhibit with a rest-pose version of the
## same approved mesh. Preserve vertex colors and avoid a second live rig.
static func static_preview() -> ArrayMesh:
	if _preview != null:
		return _preview
	if not available():
		return null
	var packed := load(MODEL_PATH) as PackedScene
	if packed == null:
		return null
	var body := packed.instantiate()
	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		body.free()
		return null
	var source := (meshes[0] as MeshInstance3D).mesh
	if source == null:
		body.free()
		return null
	var bounds := source.get_aabb()
	var center := bounds.get_center()
	var origin := Vector3(center.x, bounds.position.y, center.z)
	_preview = ArrayMesh.new()
	for i in source.get_surface_count():
		var arrays := source.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for j in vertices.size():
			vertices[j] = (vertices[j]-origin)*GAME_SCALE
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_BONES] = null
		arrays[Mesh.ARRAY_WEIGHTS] = null
		_preview.add_surface_from_arrays(source.surface_get_primitive_type(i), arrays)
		_preview.surface_set_material(_preview.get_surface_count()-1, Contacts.vertex_paint(source, i))
	_preview.set_meta(&"authored_size", bounds.size*GAME_SCALE)
	_preview.set_meta(&"source_visual_size",_preview.get_aabb().size)
	body.free()
	return _preview

## Bake rigid cosmetic reflection pieces from the approved imported model.
## Its generator assigns head/neck by object and drape by cloth weights.
static func reflection_part(region: String) -> ArrayMesh:
	if _reflection_parts.has(region):
		return _reflection_parts[region] as ArrayMesh
	if region not in ["head","drape"] or not available():
		return null
	var extracting_head := region=="head"
	var packed := load(MODEL_PATH) as PackedScene
	if packed==null:
		return null
	var body := packed.instantiate()
	var result := ArrayMesh.new()
	for child in body.find_children("*","MeshInstance3D",true,false):
		var instance := child as MeshInstance3D
		if instance.mesh==null or instance.skin==null:
			continue
		var skeleton := instance.get_node_or_null(instance.skeleton) as Skeleton3D
		if skeleton==null:
			continue
		var pivot_index := skeleton.find_bone("head" if extracting_head else "chest")
		if pivot_index<0:
			continue
		var pivot := skeleton.get_bone_global_rest(pivot_index).origin
		# Classify each bind once rather than rechecking string tags for
		# every weight on every vertex. Keep the original float32 accumulation.
		var bind_roles := PackedByteArray()
		for bind in instance.skin.get_bind_count():
			var tag := String(instance.skin.get_bind_name(bind)).to_lower()
			if tag.is_empty():
				var bone := instance.skin.get_bind_bone(bind)
				if bone>=0 and bone<skeleton.get_bone_count():
					tag=String(skeleton.get_bone_name(bone)).to_lower()
			var matched := (tag=="head" or tag=="neck") if extracting_head else (tag=="cloth_front" or tag=="cloth_back")
			bind_roles.append(2 if matched else (1 if not extracting_head and tag=="chest" else 0))
		var source := instance.mesh
		for surface_index in source.get_surface_count():
			if source.surface_get_primitive_type(surface_index)!=Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays := source.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if vertices.is_empty() or arrays[Mesh.ARRAY_BONES]==null or arrays[Mesh.ARRAY_WEIGHTS]==null:
				continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var stride := int(float(bones.size())/float(vertices.size()))
			if stride<=0 or bones.size()!=weights.size():
				continue
			var matches := PackedFloat32Array()
			matches.resize(vertices.size())
			var allowed := PackedFloat32Array()
			allowed.resize(vertices.size())
			for vertex in vertices.size():
				for slot in stride:
					var index := vertex*stride+slot
					var joint := bones[index]
					if joint<0 or joint>=bind_roles.size():
						continue
					var role := bind_roles[joint]
					if role>0:
						allowed[vertex]+=weights[index]
						if role==2:
							matches[vertex]+=weights[index]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			if indices.is_empty():
				for vertex in vertices.size():
					indices.append(vertex)
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surface.set_material(Contacts.vertex_paint(source,surface_index))
			var emitted := 0
			for face in range(0,indices.size()-2,3):
				var a := indices[face]
				var b := indices[face+1]
				var c := indices[face+2]
				if minf(allowed[a],minf(allowed[b],allowed[c]))<.95:
					continue
				if maxf(matches[a],maxf(matches[b],matches[c]))<.015:
					continue
				for vertex: int in [a,b,c]:
					if normals.size()==vertices.size():
						surface.set_normal(normals[vertex])
					if colors.size()==vertices.size():
						surface.set_color(colors[vertex])
					if uvs.size()==vertices.size():
						surface.set_uv(uvs[vertex])
					surface.add_vertex((vertices[vertex]-pivot)*GAME_SCALE)
					emitted+=1
			if emitted>0:
				if normals.is_empty():
					surface.generate_normals()
				surface.commit(result)
	body.free()
	if result.get_surface_count()==0:
		return null
	result.set_meta(&"source_model",MODEL_PATH)
	result.set_meta(&"source_region",region)
	_reflection_parts[region]=result
	return result
