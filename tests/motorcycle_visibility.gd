extends SceneTree
## Structural test independent of a GPU. motorcycle_visibility_probe.gd
## exercises actual texture contents and projected light on a GL renderer.
const Bike := preload("res://scripts/motorcycle_presentation.gd")
var errors := 0

class WebBike extends Bike:
	func _mirror_uses_web_budget() -> bool:
		return true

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
	var web_budget := OS.has_feature("web")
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
	expect(bike._rear_view.size==Bike.MIRROR_SIZE and (bike._rear_spare==null)==web_budget,
		"default desktop retains a history image; Web stays single-target")
	bike.set_mirror_quality(2)
	bike.update_ride(.001,.2,.4,.6,false,true)
	expect(is_instance_valid(bike._rear_view) and bike._rear_view.find_world_3d()==rear_origin.get_world_3d()
		and bike._rear_view.find_world_3d()!=root.find_world_3d(),
		"offscreen view renders the actual inherited cockpit world, not the root viewport")
	expect(bike._rear_view.get_camera_3d()==bike._rear_camera and
		bike._rear_camera.global_position.is_equal_approx(bike.to_global(Bike.MIRROR_LOCAL_OFFSET))
		and (-bike._rear_camera.global_basis.z).dot(bike.global_basis.z)>.99,
		"rear camera is current and physically behind the actual bike frame")
	expect(bike._rear_view.render_target_update_mode==SubViewport.UPDATE_ONCE and
		bike._rear_view.size==(Bike.MIRROR_SIZE if web_budget else Bike.DESKTOP_MIRROR_SIZE) and bike._rear_view.positional_shadow_atlas_size==0,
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
	rear_origin.rotation.y += .30
	bike.update_ride(.10,.2,.4,.6,false,true)
	expect(bike._rear_view.render_target_update_mode==SubViewport.UPDATE_ONCE and
		not pose.basis.is_equal_approx(bike._rear_camera.global_basis),
		"turning refreshes promptly without a full-rate render")
	if not web_budget:
		expect(is_instance_valid(bike._rear_spare) and bike._rear_spare!=bike._rear_view
			and bike._rear_spare.render_target_update_mode==SubViewport.UPDATE_DISABLED
			and bike._rear_spare.find_world_3d()==rear_origin.get_world_3d(),"desktop standby holds data without a second draw")
		var original := bike._rear_view
		var demo_glass := bike._mirrors[0].material_override as ShaderMaterial
		bike._mirror_countdown=.0001
		rear_origin.position.z-=.71
		bike.update_ride(.016,.2,.4,.6,false,true)
		expect(bike._rear_view!=original and demo_glass.get_shader_parameter(&"previous_view")==original.get_texture()
			and demo_glass.get_shader_parameter(&"previous_weight")>.99
			and original.render_target_update_mode==SubViewport.UPDATE_DISABLED,"new capture blends from the preserved texture, not two full passes")
		bike.update_ride(Bike.DESKTOP_MIRROR_BLEND*.5,.2,.4,.6,false,true)
		expect(is_equal_approx(float(demo_glass.get_shader_parameter(&"previous_weight")),.5),"handoff blends through an intermediate value")
		bike.update_ride(.032,.2,.4,.6,false,true)
		expect(is_zero_approx(float(demo_glass.get_shader_parameter(&"previous_weight"))),"blend does not linger")
		bike._mirror_countdown=0.0
		rear_origin.position.z-=22.0
		bike.update_ride(.016,.2,.4,.6,false,true)
		expect(is_zero_approx(float(demo_glass.get_shader_parameter(&"previous_weight"))),
			"teleport does not blend an unrelated old image")
		var web_fixture := WebBike.new()
		rear_origin.add_child(web_fixture)
		web_fixture.set_mirror_quality(2)
		web_fixture.set_mounted(true,false)
		web_fixture.update_ride(.016,.2,.4,.6,false,true)
		expect(web_fixture._rear_spare==null and web_fixture._rear_view.size==Bike.MIRROR_SIZE,
			"Web keeps its single original viewport and resolution")
		expect(not web_fixture._mirrors[0].material_override.get_shader_parameter(&"filter_rear_edges"),
			"Web retains its original single hardware-filtered sample")
		var web_requests := _cadence(web_fixture,rear_origin,true,false)
		expect(web_requests.x==web_requests.y,"Web mirror cadence matches the previous implementation")
		web_fixture.queue_free()
	if not web_budget:
		# To avoid inventing reflection motion while parking, braking or
		# going around a sharp bend, look-ahead only tracks steady forward travel.
		var track := Bike.new()
		track._idle_rear_view()
		var rear := Vector3.BACK
		var at := Vector3(0,1.52,2)
		track._mirror_capture_lead(at,rear,1.0/60.0)
		var lead := track._mirror_capture_lead(at-Vector3.BACK,rear,1.0/60.0)
		expect(lead.z< -2.0 and lead.length()<=Bike.MIRROR_CAPTURE_LEAD_MAX,
			"straight high-speed travel advances the capture, but no more than the hard cap")
		expect(track._mirror_capture_lead(at,rear,1.0/60.0).is_zero_approx(),
			"reversing doesn't advance the capture")
		expect(track._mirror_capture_lead(at-Vector3.BACK,rear.rotated(Vector3.UP,.32),1.0/60.0).is_zero_approx(),
			"a sharp turn doesn't advance a stale heading")
		expect(track._mirror_capture_lead(at-Vector3.BACK*2.0,rear,.060).is_zero_approx(),
			"a long frame does not extrapolate")
		expect(track._mirror_capture_lead(at+Vector3.RIGHT*180.0,rear,1.0/60.0).is_zero_approx(),
			"a teleport never extrapolates")
		track.free()
	var benchmark := _cadence(bike,rear_origin,web_budget,not web_budget)
	print("CRACKSHOT MIRROR CADENCE: 600 displayed poses, %d rear passes (prior %d)"%[benchmark.x,benchmark.y])
	bike.set_mirror_quality(1)
	var live_benchmark := _cadence(bike,rear_origin,web_budget,false)
	expect(live_benchmark.x==live_benchmark.y,"Live cadence matches the previous implementation")
	print("CRACKSHOT MIRROR CADENCE live: %d rear passes (prior %d)"%[live_benchmark.x,live_benchmark.y])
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

func _cadence(bike: Node3D,rear_origin: Node3D,web_budget: bool,sharper: bool) -> Vector2i:
	var requests := 0
	var old_requests := 0
	var old_at := Vector3.INF
	var old_rear := Vector3.ZERO
	var old_age := INF
	var old_remaining := 0.0
	var old_floor := .090 if web_budget else .065
	bike.set_mirrors_enabled(false)
	bike.set_mirrors_enabled(true)
	bike.update_ride(.001,.6,.4,.6,false,true)
	bike._idle_rear_view()
	for tick in 600:
		var dt := 1.0/60.0
		rear_origin.position.z -= .71
		rear_origin.rotation.y += .004
		bike._rear_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		bike.update_ride(dt,.6,.4,.6,false,true)
		requests += int(bike._rear_view.render_target_update_mode==SubViewport.UPDATE_ONCE)
		if is_instance_valid(bike._rear_spare):
			expect(bike._rear_spare.render_target_update_mode==SubViewport.UPDATE_DISABLED,
				"standby must never enqueue extra rear work")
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
	var pixels: int = bike._rear_view.size.x*bike._rear_view.size.y*requests
	var old_pixels := Bike.MIRROR_SIZE.x*Bike.MIRROR_SIZE.y*old_requests
	expect(requests>50 and requests<=old_requests and pixels<=old_pixels
		and (sharper or requests==old_requests),
		"ten-second moving benchmark keeps prior Web budget and bounds desktop scene passes and pixels")
	return Vector2i(requests,old_requests)
