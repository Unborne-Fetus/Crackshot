extends Node3D
## Imported, cosmetic Bronze Marshal. The old procedural rig remains the
## fallback and continues to supply the existing first-person arm anchors.
const MODEL_PATH := "res://art/player/bronze_marshal.glb"
const GAME_SCALE := 0.72
const Contacts := preload("res://scripts/marshal_contact_parts.gd")
static var _preview: ArrayMesh
const LOOPING := ["idle","walk","sprint","crouch","crouch_walk","fall","slide","aim","climb","ride"]
var _animation: AnimationPlayer
var _current := ""
var _grounded := true
var _landing := 0.0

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
	for clip in LOOPING:
		if animator.has_animation(clip):
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	wrapper.call("play_clip","idle")
	return wrapper

func play_clip(clip: String) -> void:
	if _animation==null or _current==clip or not _animation.has_animation(clip):
		return
	_current = clip
	_animation.play(clip,0.12)

func locomotion(velocity: Vector3, grounded: bool, crouched: bool, sliding: bool, sprinting: bool, delta: float) -> void:
	if grounded and not _grounded:
		_landing = 0.18
	_grounded = grounded
	_landing = maxf(0.0,_landing-maxf(0.0,delta))
	var pace := Vector2(velocity.x,velocity.z).length()
	if not grounded:
		play_clip("jump" if velocity.y>0.0 else "fall")
	elif sliding:
		play_clip("slide")
	elif _landing>0.0:
		play_clip("land")
	elif crouched:
		play_clip("crouch_walk" if pace>0.3 else "crouch")
	elif pace>0.3:
		play_clip("sprint" if sprinting else "walk")
	else:
		play_clip("idle")
	if is_instance_valid(_animation):
		var speed := 1.0
		if _current=="walk":
			speed=clampf(pace/4.5,.42,1.8)
		elif _current=="sprint":
			speed=clampf(pace/8.0,.65,1.8)
		elif _current=="crouch_walk":
			speed=clampf(pace/2.4,.45,1.65)
		_animation.speed_scale=speed
		if _animation.callback_mode_process==AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			_animation.advance(clampf(delta,0.0,.1))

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
