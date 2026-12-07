extends Node3D
## Shared, proximity-gated planar reflection for the Atrium's two panels.
## The camera looks through a frustum matching the mirror opening.
const PANEL_SIZE := Vector2(4.8,2.4)
const REFLECTION_LAYER := 20
const HELD_VIEW_LAYER := 19 # The live held mesh, shared with the planar view.
const HELD_CLEARANCE := .018
const HELD_REACH := 2.5
const UPDATE_INTERVAL := 1.0/60.0
const FAR_UPDATE_INTERVAL := 1.0/30.0
const MAX_RANGE := 90.0
const NEAR_RANGE := 17.0
const SWITCH_MARGIN := 1.5
const DETAIL_ENTER_DISTANCE := 4.0
const DETAIL_EXIT_DISTANCE := 5.5
var _edge_smoothing := false
var _quality := 1
var _panels: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _view: SubViewport
var _camera: Camera3D
var _active := -1
var _remaining := 0.0
var _close_detail := false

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
		glass.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
		panel.material_override=glass
		mount.add_child(panel)
		_panels.append(panel)
		_materials.append(glass)

func _setup() -> void:
	_view=SubViewport.new()
	_view.name="SharedWallReflection"
	_view.size=_capture_size()
	_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_view.positional_shadow_atlas_size=0
	_view.msaa_3d=capture_msaa(_quality,_edge_smoothing,OS.has_feature("web"))
	add_child(_view)
	_view.world_3d=get_world_3d()
	_camera=Camera3D.new()
	_camera.keep_aspect=Camera3D.KEEP_HEIGHT
	_camera.set_cull_mask_value(REFLECTION_LAYER,false)
	# The held model is real world-space geometry, not a second HUD overlay.
	# Use its current pose and normal scene depth from this reflected eye;
	# recursive glass remains hidden, and the primary-eye fit is independent.
	_camera.set_cull_mask_value(HELD_VIEW_LAYER,true)
	_view.add_child(_camera)
	_camera.make_current()

## Fit the camera-only rig into the space between the eye and the pane.
## Scaling around the eye preserves its perspective silhouette, grip poses,
## and aim direction. The real world / wall mirror still uses normal depth.
func held_clearance_scale(observer: Vector3, held: Node3D) -> float:
	var limit := 1.0
	if not is_visible_in_tree() or not held.is_visible_in_tree():
		return limit
	for panel in _panels:
		var frame := panel.global_transform.affine_inverse()
		var eye := frame*observer
		if eye.z<=HELD_CLEARANCE or eye.z>HELD_REACH or absf(eye.x)>PANEL_SIZE.x*.5+HELD_REACH or absf(eye.y)>PANEL_SIZE.y*.5+HELD_REACH:
			continue
		var half_size := PANEL_SIZE*.5
		for node in held.find_children("*","VisualInstance3D",true,false):
			var piece := node as VisualInstance3D
			if not piece.is_visible_in_tree():
				continue
			var box: AABB = (frame*piece.global_transform)*piece.get_aabb()
			# A point and the eye on the same outer side cannot cross
			# the glass while contracting the rig toward the eye.
			if maxf(eye.x,box.end.x)< -half_size.x or minf(eye.x,box.position.x)>half_size.x or maxf(eye.y,box.end.y)< -half_size.y or minf(eye.y,box.position.y)>half_size.y:
				continue
			if box.position.z<HELD_CLEARANCE:
				limit=minf(limit,(eye.z-HELD_CLEARANCE)/(eye.z-box.position.z))
	return limit

func _capture_size() -> Vector2i:
	if OS.has_feature("web"):
		return Vector2i(640,320)
	if _close_detail:
		return Vector2i(2560,1280) if _quality==2 else Vector2i(1920,960)
	return Vector2i(1536,768) if _quality==2 else Vector2i(1152,576)

static func _distance_to_panel(panel:MeshInstance3D,observer:Vector3) -> float:
	# Use the actual bounded pane, not the center of the mounting frame.
	# A viewer near one edge deserves the same detail as at the center.
	var local:=panel.to_local(observer)
	var nearest:=Vector3(clampf(local.x,-PANEL_SIZE.x*.5,PANEL_SIZE.x*.5),clampf(local.y,-PANEL_SIZE.y*.5,PANEL_SIZE.y*.5),0.0)
	return observer.distance_to(panel.to_global(nearest))

func _update_capture_detail(distance:float) -> void:
	# Avoid repeated reallocations at the threshold. Reuse one viewport;
	# distant mirrors keep their existing render and memory budget.
	var next:=not OS.has_feature("web") and distance<(DETAIL_EXIT_DISTANCE if _close_detail else DETAIL_ENTER_DISTANCE)
	if next==_close_detail:
		return
	_close_detail=next
	if is_instance_valid(_view):
		_view.size=_capture_size()
	_remaining=0.0

static func capture_msaa(quality: int,smoothing: bool,browser: bool) -> int:
	if browser or quality==0:
		return Viewport.MSAA_DISABLED
	return Viewport.MSAA_4X if smoothing or quality==2 else Viewport.MSAA_2X

func set_quality(value: int,smoothing: bool=false) -> void:
	if value==_quality and smoothing==_edge_smoothing:
		return
	_quality=value
	_edge_smoothing=smoothing
	if is_instance_valid(_view):
		_view.size=_capture_size()
		_view.msaa_3d=capture_msaa(_quality,_edge_smoothing,OS.has_feature("web"))
	_remaining=0.0

# A conservative half-space check: only reject a panel when its entire
# bounding sphere is behind the viewer. Peripheral and close-up panels
# remain eligible; a missing direction preserves the old proximity policy.
func _in_view_half_space(panel: MeshInstance3D,observer: Vector3,forward: Vector3) -> bool:
	if not forward.is_finite() or forward.length_squared()<.0001:
		return true
	var radius := .5*sqrt(pow(PANEL_SIZE.x*panel.global_basis.x.length(),2.0)+pow(PANEL_SIZE.y*panel.global_basis.y.length(),2.0))+.1
	return (panel.global_position-observer).dot(forward.normalized())>=-radius

func _select(observer: Vector3,forward: Vector3=Vector3.ZERO) -> int:
	var nearest := MAX_RANGE*MAX_RANGE
	var selected := -1
	for i in _panels.size():
		var panel := _panels[i]
		var relative := observer-panel.global_position
		var depth := relative.dot(panel.global_basis.z)
		var distance := relative.length_squared()
		if depth>.12 and distance<nearest and _in_view_half_space(panel,observer,forward):
			nearest=distance
			selected=i
	# Keep the current panel until the alternative is meaningfully closer.
	# Recheck facing and range so hysteresis never retains an invalid panel.
	if selected>=0 and _active>=0 and selected!=_active:
		var current := _panels[_active]
		var relative := observer-current.global_position
		if relative.dot(current.global_basis.z)>.12 and relative.length()<MAX_RANGE and _in_view_half_space(current,observer,forward):
			if relative.length()<=sqrt(nearest)+SWITCH_MARGIN:
				return _active
	return selected

func _deactivate() -> void:
	if _active>=0:
		_materials[_active].albedo_texture=null
		_materials[_active].albedo_color=Color("#60747c")
		_materials[_active].shading_mode=BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_active=-1
	if is_instance_valid(_view):
		_view.render_target_update_mode=SubViewport.UPDATE_DISABLED

func tick(delta: float,observer: Vector3,enabled: bool,forward: Vector3=Vector3.ZERO) -> void:
	var chosen := _select(observer,forward) if enabled and _quality>0 and is_visible_in_tree() else -1
	if chosen<0:
		_deactivate()
		return
	var panel := _panels[chosen]
	var distance:=_distance_to_panel(panel,observer)
	_update_capture_detail(distance)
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
	var nearby := distance<NEAR_RANGE
	_remaining += UPDATE_INTERVAL if nearby and not OS.has_feature("web") else FAR_UPDATE_INTERVAL
	_remaining=maxf(_remaining,0.0)
	var normal := panel.global_basis.z.normalized()
	var depth := (observer-panel.global_position).dot(normal)
	var reflected := observer-2.0*depth*normal
	var camera_basis := Basis(-panel.global_basis.x,panel.global_basis.y,-normal).orthonormalized()
	var offset := camera_basis.inverse()*(panel.global_position-reflected)
	# Clip at the opening so geometry behind the reflecting surface is not drawn.
	var near_plane := depth+.04
	var scale := near_plane/depth
	_camera.global_transform=Transform3D(camera_basis,reflected)
	_camera.set_frustum(PANEL_SIZE.y*panel.global_basis.y.length()*scale,Vector2(offset.x,offset.y)*scale,near_plane,near_plane+100.0)
	_view.render_target_update_mode=SubViewport.UPDATE_ONCE
