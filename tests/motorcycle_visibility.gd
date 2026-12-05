extends SceneTree
## Structural test independent of a GPU. motorcycle_visibility_probe.gd
## exercises actual texture contents and projected light on a GL renderer.
const Bike := preload("res://scripts/motorcycle_presentation.gd")
var errors := 0

func _initialize() -> void:
	call_deferred(&"_run")

func expect(condition: bool,label: String) -> void:
	if not condition:
		errors += 1
		printerr("CRACKSHOT BIKE VISIBILITY FAIL: ",label)

func _run() -> void:
	var linked := SubViewport.new()
	linked.size=Vector2i(480,270)
	linked.own_world_3d=true
	root.add_child(linked)
	var rear_origin := Node3D.new()
	rear_origin.position = Vector3(53,88,-189)
	rear_origin.rotation.y = .723
	linked.add_child(rear_origin)
	var bike := Bike.new()
	rear_origin.add_child(bike)
	bike.set_mirrors_enabled(false)
	bike.set_mounted(true,false)
	bike.update_ride(.12,0.2,.4,.6,false,true)
	expect(bike._rear_view==null,"graphics toggle does not allocate a disabled feed")
	var light := bike._headlamp
	expect(is_instance_valid(light) and light.get_parent()==bike._fork and light.visible
		and not light.shadow_enabled and light.light_cull_mask==1,
		"mounted light is an actual shadowless world projector, independent from audio or mirror quality")
	expect((-light.global_basis.z).dot(-bike._fork.global_basis.z)>.975 and
		(-light.global_basis.z).dot(-bike._fork.global_basis.y)>.15 and light.spot_range>=64.0 and light.light_energy>=10.0,
		"beam follows front fork and pitches toward the road")
	bike.set_mirrors_enabled(true)
	bike.update_ride(.001,.2,.4,.6,false,true)
	expect(is_instance_valid(bike._rear_view) and bike._rear_view.find_world_3d()==rear_origin.get_world_3d()
		and bike._rear_view.find_world_3d()!=root.find_world_3d(),
		"offscreen view renders the actual inherited cockpit world, not the root viewport")
	expect(bike._rear_view.get_camera_3d()==bike._rear_camera and
		bike._rear_camera.global_position.is_equal_approx(bike.to_global(Bike.MIRROR_LOCAL_OFFSET))
		and (-bike._rear_camera.global_basis.z).dot(bike.global_basis.z)>.99,
		"rear camera is current and physically behind the actual bike frame")
	expect(bike._rear_view.render_target_update_mode==SubViewport.UPDATE_ONCE and
		bike._rear_view.size==Bike.MIRROR_SIZE and bike._rear_view.positional_shadow_atlas_size==0,
		"one bounded shadow-free auxiliary render pass is explicitly requested")
	var cam_right := bike._rear_camera.global_basis.x
	for i in 2:
		var face: MeshInstance3D = bike._mirrors[i]
		var matte := face.material_override as ShaderMaterial
		var side := -1.0 if i==0 else 1.0
		expect(signf(float(matte.get_shader_parameter(&"side_offset")))==signf(cam_right.dot(bike.global_basis.x*side)),
			"each mirror samples its physical side of the reverse-facing camera")
		expect(matte.shader==Bike.MIRROR_GLASS and matte.get_shader_parameter(&"feed_enabled") and
			matte.get_shader_parameter(&"rear_view")==bike._rear_view.get_texture(),
			"the glass carries the live shared image and not pyrite")
		var pod := face.get_parent()
		for node_name in ["MirrorHousing","MirrorTrim"]:
			var shell: MeshInstance3D = pod.get_node(node_name)
			expect((shell.material_override as ShaderMaterial).shader==Bike.PYRITE,"pyrite is limited to housing and bezel")
	# A display frame between image captures keeps the source camera
	# stationary but still follows translation and yaw in the glass shader.
	var captured := bike._rear_camera.global_transform
	bike._rear_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	rear_origin.position.z -= .48
	rear_origin.rotation.y += .019
	bike.update_ride(1.0/60.0,.2,.4,.6,false,true)
	var middle_glass := bike._mirrors[0].material_override as ShaderMaterial
	expect(bike._rear_camera.global_transform.is_equal_approx(captured)
		and bike._rear_view.render_target_update_mode==SubViewport.UPDATE_DISABLED
		and Vector3(middle_glass.get_shader_parameter(&"origin_to_capture")).length()>.45
		and not Basis(middle_glass.get_shader_parameter(&"ray_to_capture")).is_equal_approx(Basis.IDENTITY),
		"moving mirrors reproject each display frame without uncapping offscreen scene renders")
	var pose := bike._rear_camera.global_transform
	bike._rear_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	bike.update_ride(.012,.2,.4,.6,false,true)
	expect(bike._rear_view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"stable mirror does not render every tick")
	rear_origin.rotation.y += .45
	bike.update_ride(.10,.2,.4,.6,false,true)
	expect(bike._rear_view.render_target_update_mode==SubViewport.UPDATE_ONCE and
		not pose.basis.is_equal_approx(bike._rear_camera.global_basis),
		"turning refreshes promptly without a full-rate render")
	var requests := 0
	var old_requests := 0
	var old_at := Vector3.INF
	var old_rear := Vector3.ZERO
	var old_age := INF
	var old_remaining := 0.0
	var old_floor := .090 if OS.has_feature("web") else .065
	bike.set_mirrors_enabled(false)
	bike.set_mirrors_enabled(true)
	for tick in 600:
		var dt := 1.0/60.0
		rear_origin.position.z -= .71
		rear_origin.rotation.y += .004
		bike._rear_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		bike.update_ride(dt,.6,.4,.6,false,true)
		requests += int(bike._rear_view.render_target_update_mode==SubViewport.UPDATE_ONCE)
		# Replay the previous one-shot cadence against the same real pose.
		var at := bike.to_global(Bike.MIRROR_LOCAL_OFFSET)
		var rear := Vector3(bike.global_basis.z.x,0,bike.global_basis.z.z).normalized()
		old_age += dt
		old_remaining -= dt
		var moved := at.distance_squared_to(old_at)>5.6 or rear.dot(old_rear)<.998
		if old_remaining<=0.0 or (old_age>=old_floor and moved):
			old_requests += 1
			old_at=at
			old_rear=rear
			old_age=0.0
			old_remaining=.22
	expect(requests==old_requests and requests<155 and requests>50
		and bike._rear_view.size==Vector2i(248,84),
		"ten-second moving benchmark preserves exact rear scene pass and pixel budget")
	print("CRACKSHOT MIRROR CADENCE: 600 displayed poses, %d rear passes (prior %d)"%[requests,old_requests])
	bike.set_mirrors_enabled(false)
	expect(bike._rear_view.render_target_update_mode==SubViewport.UPDATE_DISABLED and
		not bike._mirrors[0].material_override.get_shader_parameter(&"feed_enabled") and light.visible,
		"mirror quality off clears stale image without disabling headlight")
	bike.update_ride(.12,0,0,0,false,false)
	expect(not light.visible,"paused gameplay turns the projector off")
	bike.update_ride(.12,0,0,0,false,true)
	bike.set_mounted(false,false)
	expect(not light.is_visible_in_tree() and bike._rear_view.render_target_update_mode==SubViewport.UPDATE_DISABLED,
		"dismount hides projector and idles texture target")
	if errors==0:
		print("CRACKSHOT BIKE VISIBILITY PASS: shared world, mirrored sides, render cadence, pyrite casing and functioning projector lifecycle")
	quit(int(errors>0))
