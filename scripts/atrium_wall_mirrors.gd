extends Node3D
## Shared, proximity-gated planar reflection for the Atrium's two panels.
## The camera looks through a frustum matching the mirror opening.
const PANEL_SIZE := Vector2(4.8,2.4)
const REFLECTION_LAYER := 20
const UPDATE_INTERVAL := .05
const MAX_RANGE := 16.0
var _panels: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _view: SubViewport
var _camera: Camera3D
var _active := -1
var _remaining := 0.0

func build() -> void:
	for i in 2:
		var mount := Node3D.new()
		mount.name="AtriumMirror%d"%i
		mount.position=Vector3(26.48,11.05,-11.05 if i==0 else 11.05)
		mount.rotation.y=-PI*.5
		add_child(mount)
		var border := MeshInstance3D.new()
		var frame := BoxMesh.new()
		frame.size=Vector3(PANEL_SIZE.x+.13,PANEL_SIZE.y+.13,.065)
		border.mesh=frame
		var finish := StandardMaterial3D.new()
		finish.albedo_color=Color("#4a5459")
		finish.metallic=.8
		finish.roughness=.28
		border.material_override=finish
		mount.add_child(border)
		var panel := MeshInstance3D.new()
		panel.name="ReflectiveGlass"
		var quad := QuadMesh.new()
		quad.size=PANEL_SIZE
		panel.mesh=quad
		panel.position.z=.038
		panel.layers=1<<(REFLECTION_LAYER-1)
		panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var glass := StandardMaterial3D.new()
		glass.albedo_color=Color("#60747c")
		glass.roughness=.1
		glass.metallic=.75
		panel.material_override=glass
		mount.add_child(panel)
		_panels.append(panel)
		_materials.append(glass)

func _setup() -> void:
	_view=SubViewport.new()
	_view.name="SharedWallReflection"
	_view.size=Vector2i(640,320) if OS.has_feature("web") else Vector2i(960,480)
	_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_view.positional_shadow_atlas_size=0
	_view.msaa_3d=Viewport.MSAA_2X if not OS.has_feature("web") else Viewport.MSAA_DISABLED
	add_child(_view)
	_view.world_3d=get_world_3d()
	_camera=Camera3D.new()
	_camera.keep_aspect=Camera3D.KEEP_HEIGHT
	_camera.set_cull_mask_value(REFLECTION_LAYER,false)
	_view.add_child(_camera)
	_camera.make_current()

func _select(observer: Vector3) -> int:
	var nearest := MAX_RANGE*MAX_RANGE
	var selected := -1
	for i in _panels.size():
		var panel := _panels[i]
		var relative := observer-panel.global_position
		var depth := relative.dot(panel.global_basis.z)
		var distance := relative.length_squared()
		if depth>.12 and distance<nearest:
			nearest=distance
			selected=i
	return selected

func _deactivate() -> void:
	if _active>=0:
		_materials[_active].albedo_texture=null
		_materials[_active].albedo_color=Color("#60747c")
		_materials[_active].shading_mode=BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_active=-1
	if is_instance_valid(_view):
		_view.render_target_update_mode=SubViewport.UPDATE_DISABLED

func tick(delta: float,observer: Vector3,enabled: bool) -> void:
	var chosen := _select(observer) if enabled and is_visible_in_tree() else -1
	if chosen<0:
		_deactivate()
		return
	if not is_instance_valid(_view):
		_setup()
	if chosen!=_active:
		_deactivate()
		_active=chosen
		_materials[chosen].albedo_texture=_view.get_texture()
		_materials[chosen].albedo_color=Color(.94,.96,.97)
		_materials[chosen].shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[chosen].uv1_scale=Vector3(-1,1,1)
		_materials[chosen].uv1_offset=Vector3(1,0,0)
		_remaining=0.0
	_remaining-=maxf(delta,0.0)
	if _remaining>0.0:
		return
	_remaining=UPDATE_INTERVAL
	var panel := _panels[chosen]
	var normal := panel.global_basis.z.normalized()
	var depth := (observer-panel.global_position).dot(normal)
	var reflected := observer-2.0*depth*normal
	var camera_basis := Basis(-panel.global_basis.x,panel.global_basis.y,-normal).orthonormalized()
	var offset := camera_basis.inverse()*(panel.global_position-reflected)
	# Clip at the opening so geometry behind the reflecting surface is not drawn.
	var near_plane := depth+.04
	var scale := near_plane/depth
	_camera.global_transform=Transform3D(camera_basis,reflected)
	_camera.set_frustum(PANEL_SIZE.y*scale,Vector2(offset.x,offset.y)*scale,near_plane,100.0)
	_view.render_target_update_mode=SubViewport.UPDATE_ONCE
