extends SceneTree

const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const CAPTURE_DIR := "res://build/leaf-contact-render/"
const MARK := Vector3(-16.87,89.87,-5506.66)
var failures := 0

class BrushWorld extends "res://scripts/open_world.gd":
	var canopies: Array[Dictionary] = []
	func _batch(holder: Node3D, label: String, mesh: Mesh, instances: Array, colors: Array = []) -> void:
		super._batch(holder,label,mesh,instances,colors)
		var mat := mesh.surface_get_material(0) as ShaderMaterial
		if mat and mat.shader and mat.shader.resource_path.ends_with("canopy_bark.gdshader"):
			canopies.append({"holder":holder,"mesh":mesh,"poses":instances})

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, subject: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT LEAF BRUSH FAIL: ", subject)

func _body_push(at: Vector3, feet: Vector3, height: float, eye_clearance := true) -> float:
	var radius := Vector2(at.x-feet.x,at.z-feet.z).length()
	var outside_h := absf(at.y-clampf(at.y,feet.y+.18,feet.y+height))
	var room := (1.0-smoothstep(.24,.66,radius))*(1.0-smoothstep(.20,.66,absf(at.y-(feet.y+height*.88))))
	return (1.0-smoothstep(.06,.65,outside_h))*(1.0-smoothstep(1.78*.24,1.78,radius))*(.96+(.62*room if eye_clearance else 0.0))

func _flex(p: Vector3, mask: float) -> float:
	return smoothstep(.075,.735,p.y)*smoothstep(.17,.45,Vector2(p.x,p.z).length())*mask

func _capture() -> Image:
	for _i in range(5):
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _count_changes(a: Image, b: Image) -> int:
	var count := 0
	for y in range(6,a.get_height()-6,2):
		for x in range(6,a.get_width()-6,2):
			var p := a.get_pixel(x,y)
			var q := b.get_pixel(x,y)
			count += int(absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b)>.035)
	return count

func _dominant_green(image: Image) -> int:
	var center := image.get_size()/2
	var count := 0
	for y in range(center.y-9,center.y+10,2):
		for x in range(center.x-9,center.x+10,2):
			var color := image.get_pixel(x,y)
			count += int(color.g>color.b+.095 and color.g>color.r+.095)
	return count

func _first_person_crossing(camera: Camera3D, stimulus: Node3D) -> void:
	# Put a single broad mapped blade just in front of the real camera.
	# None of this coarse leaf's corners are inside the comfort sphere;
	# moving only the vertices cannot guarantee that its middle clears.
	camera.far = 4.0
	var witness := Vector3(0.0,300.0,0.0)
	for path in ["res://shaders/canopy_bark.gdshader","res://shaders/basin_understory.gdshader"]:
		var mat := ShaderMaterial.new()
		mat.shader = load(path)
		mat.set_shader_parameter(&"flora_time",0.0)
		if path.ends_with("canopy_bark.gdshader"):
			mat.set_shader_parameter(&"use_environment_clock",true)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(mat)
		for index in [0,1,2,0,2,3]:
			var vertex: Vector3 = [Vector3(-1.05,-.60,0.), Vector3(1.05,-.60,0.),
				Vector3(1.05,.60,0.), Vector3(-1.05,.60,0.)][index]
			surface.set_uv(Vector2(-3.5,.5))
			# Make the shader exercise the broad triangle fallback, separately
			# from the asserted moving geometry of the real canopy above.
			surface.set_uv2(Vector2.ZERO)
			surface.set_color(Color(.08,.94,.06,1.0))
			surface.set_normal(Vector3.BACK)
			surface.add_vertex(vertex)
		var blade := MeshInstance3D.new()
		blade.mesh = surface.commit()
		blade.position = witness
		root.add_child(blade)
		camera.position = witness+Vector3(0,0,.23)
		camera.look_at(witness-Vector3.BACK)
		var prior := await _capture()
		var before_green := _dominant_green(prior)
		var min_opening := 100
		for height: float in [1.82,1.08]:
			for side: float in [-.09,0.0,.09]:
				camera.position = witness+Vector3(side,0,.23)
				camera.look_at(camera.position-Vector3.BACK)
				stimulus._update_leaf_brush(camera.position-Vector3.UP*(height*.88),height,1./60.)
				var view := await _capture()
				min_opening = mini(min_opening,100-_dominant_green(view))
		camera.position = witness+Vector3(0,0,1.12)
		camera.look_at(witness-Vector3.BACK)
		stimulus._update_leaf_brush(camera.position-Vector3.UP*1.60,1.82,1./60.)
		var far_green := _dominant_green(await _capture())
		camera.position = witness+Vector3(0,0,.23)
		camera.look_at(witness-Vector3.BACK)
		stimulus._update_leaf_brush(camera.position+Vector3(2, -1.60, 0),1.82,1./60.)
		var detached_view := _dominant_green(await _capture())
		stimulus._update_leaf_brush(Vector3.ZERO,0.0,1./60.)
		var reset_green := _dominant_green(await _capture())
		print("LEAF FIRST-PERSON CENTRE ",path.get_file(),": near before=",before_green,
			" clear minimum=",min_opening," far=",far_green," detached=",detached_view," reset=",reset_green)
		_check(before_green>=85 and min_opening>=90 and far_green>=85 and detached_view>=85 and reset_green>=85,
			"broad leaf does not obscure the standing/crouched first-person eye, but remains visible nearby and in detached views")
		blade.free()

func _render_contacts(world: Node3D, focus: Vector3, puncture_target: Vector3) -> void:
	# Hold the actual streamed mesh, clock and camera unchanged between
	# captures. Stimulate the same globals as ordinary gameplay, not a
	# translated duplicate model. The settled capture detects global drift.
	root.size = Vector2i(800,480)
	var folder := ProjectSettings.globalize_path(CAPTURE_DIR)
	_check(DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)==OK, "create capture folder")
	RenderingServer.global_shader_parameter_set(&"crackshot_basin_motion_seconds",.55)
	world._water_mat.set_shader_parameter(&"water_time",.55)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#bbd2e2")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#e4e5e2")
	env.environment.ambient_light_energy = .8
	root.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42.,25.,0.)
	light.light_energy = 1.0
	root.add_child(light)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.far = 60.0
	camera.fov = 58.0
	camera.make_current()
	# Do not parent Arena into the render tree: the playing world's clock
	# and contact decay must be driven explicitly for matched still frames.
	var stimulus := Arena.new()
	stimulus.set_environment_motion_active(true)
	var best_touch := 0
	var best_pulse := 0
	var best_puncture := 0
	var highest_reset_noise := 0
	for view in range(3):
		var angle := .36+float(view)*TAU/3.
		var direction := Vector3(cos(angle),0.,sin(angle))
		camera.position = focus+2.65*direction+Vector3.UP*.42
		camera.position.y = maxf(camera.position.y,world._rendered_height(world._map(camera.position))+.52)
		camera.look_at(focus)
		var baseline := await _capture()
		stimulus._update_leaf_brush(MARK,1.82,1./60.)
		var body := await _capture()
		stimulus._update_leaf_brush(Vector3.ZERO,0.0,1./60.)
		var reset := await _capture()
		# Use the visual pulse interface directly. The ray passes across the
		# observed canopy; no projectile, collision or live save is involved.
		var lateral := direction.cross(Vector3.UP)
		stimulus.pulse_leaf_shot(focus-lateral*3.,focus+lateral*3.)
		var pulse := await _capture()
		stimulus._tick_leaf_shot(Arena.LEAF_PUNCTURE_SECONDS)
		var cooled := await _capture()
		var touch_pixels := _count_changes(baseline,body)
		var pulse_pixels := _count_changes(reset,pulse)
		best_touch = maxi(best_touch,touch_pixels)
		best_pulse = maxi(best_pulse,pulse_pixels)
		var reset_noise := maxi(_count_changes(baseline,reset),_count_changes(reset,cooled))
		# A separate close-up centers the tested leaf's interior. A root or
		# silhouette out of the first frame cannot make this proof vacuous.
		camera.position = puncture_target+1.62*direction+Vector3.UP*.27
		camera.position.y = maxf(camera.position.y,world._rendered_height(world._map(camera.position))+.38)
		camera.look_at(puncture_target)
		var leaf_before := await _capture()
		stimulus.pulse_leaf_shot(puncture_target-lateral*3.,puncture_target+lateral*3.)
		stimulus._tick_leaf_shot(.38)
		var punctured := await _capture()
		stimulus._tick_leaf_shot(Arena.LEAF_PUNCTURE_SECONDS)
		var leaf_cleared := await _capture()
		var puncture_pixels := _count_changes(leaf_before,punctured)
		best_puncture = maxi(best_puncture,puncture_pixels)
		reset_noise = maxi(reset_noise,_count_changes(leaf_before,leaf_cleared))
		highest_reset_noise = maxi(highest_reset_noise,reset_noise)
		for item: Array in [[baseline,"baseline"],[body,"contact"],[pulse,"pulse"],[cooled,"cleared"],
				[leaf_before,"leaf-baseline"],[punctured,"leaf-punctured"],[leaf_cleared,"leaf-cleared"]]:
			var shot: Image = item[0]
			_check(shot.save_png(CAPTURE_DIR+"%d-%s.png"%[view,item[1]])==OK, "write actual captured frame")
		print("LEAF CONTACT PIXELS view ",view,": body ",touch_pixels,", pulse ",pulse_pixels,", puncture ",puncture_pixels,", reset ",reset_noise)
	await _first_person_crossing(camera,stimulus)
	stimulus.free()
	env.free()
	light.free()
	camera.free()
	_check(highest_reset_noise <= 8, "cleared touch/pulse restores the same fixed view")
	_check(best_touch >= 20 and best_pulse >= 20, "both contacts visibly move actual streamed foliage")
	_check(best_puncture >= 4, "actual leaf surface retains a visible local puncture after settling")
	if failures == 0:
		print("CRACKSHOT LEAF CONTACT RENDER PASS: fixed camera, body, pulse, retained puncture, and reset")

func _run() -> void:
	var arena := Arena.new()
	arena._update_leaf_brush(MARK - Vector3(0.78,0,0),1.82,.016)
	arena._update_leaf_brush(MARK,1.82,.016)
	_check(arena._leaf_brush == Vector4(MARK.x,MARK.y,MARK.z,1.82), "live body follows the recorded contact")
	_check(arena._leaf_brush_tail.w > .6 and arena._leaf_brush_tail.x < MARK.x-.55,
		"a short spring-back wake lags the direction of travel")
	for i in 40:
		arena._update_leaf_brush(MARK,1.82,.016)
	_check(arena._leaf_brush_tail.w == 0.0, "wake relaxes promptly when movement stops")
	arena._update_leaf_brush(MARK+Vector3(30,0,0),1.08,.016)
	_check(arena._leaf_brush_tail.w == 0.0 and is_equal_approx(arena._leaf_brush.w,1.08),
		"teleport leaves no stretched trail and crouch uses the shorter body")
	arena._update_leaf_brush(Vector3.ZERO,0.0,.016)
	_check(arena._leaf_brush == Vector4.ZERO, "no body contact in the menu")
	arena.set_environment_motion_active(true)
	arena.pulse_leaf_shot(MARK,MARK+Vector3(300,0,0))
	_check(arena._leaf_shot_origin==MARK and is_equal_approx(arena._leaf_shot_origin.distance_to(arena._leaf_shot_end),48.0),
		"world contact uses a bounded visual ray")
	arena._tick_leaf_shot(.1)
	_check(arena._leaf_shot_remaining>0.0 and arena._leaf_shot_remaining<.34,"visible recoil decays")
	arena._tick_leaf_shot(.25)
	_check(is_zero_approx(arena._leaf_shot_remaining) and arena._leaf_puncture_remaining>1.9
		and is_equal_approx(arena._leaf_shot_end_sent.w,1.0),
		"local leaf mark remains after the leaf settles")
	var held_mark: Vector4 = arena._leaf_shot_end_sent
	arena._tick_leaf_shot(.1)
	_check(held_mark==arena._leaf_shot_end_sent,"stable mark keeps the same renderer value")
	var previous_origin: Vector3 = arena._leaf_shot_origin
	arena.pulse_leaf_shot(Vector3.INF,MARK)
	_check(arena._leaf_shot_origin==previous_origin and arena._leaf_puncture_remaining<Arena.LEAF_PUNCTURE_SECONDS,
		"invalid points cannot replace or prolong a mark")
	arena.pulse_leaf_shot(MARK+Vector3(1,0,1),MARK+Vector3(3,0,1))
	_check(arena._leaf_shot_origin!=previous_origin and is_equal_approx(arena._leaf_puncture_remaining,Arena.LEAF_PUNCTURE_SECONDS),
		"one newest contact replaces the prior mark")
	arena._tick_leaf_shot(2.9)
	_check(is_zero_approx(arena._leaf_puncture_remaining) and is_zero_approx(arena._leaf_shot_remaining),
		"both shake and the visual mark expire without leaving a contact")
	arena.pulse_leaf_shot(MARK,MARK+Vector3(3,0,0))
	arena.set_environment_motion_active(false)
	arena._tick_leaf_shot(.05)
	_check(is_zero_approx(arena._leaf_shot_remaining) and is_zero_approx(arena._leaf_puncture_remaining),
		"switching to a static scene clears foliage effect and mark")
	arena.free()

	Catalog.apply_render_atlases()
	var world := BrushWorld.new()
	world.expansion_mode = 1
	root.add_child(world)
	var tile := world._cell(world._map(MARK))
	for x in range(-1,2):
		for y in range(-1,2):
			world._ensure_chunk(tile+Vector2i(x,y))
	var touched := 0
	var strongest := 0.0
	var focus := MARK
	var hit_center := MARK
	var hit_score := INF
	var roots := 0
	for entry: Dictionary in world.canopies:
		var mesh: Mesh = entry.mesh
		var a := mesh.surface_get_arrays(0)
		var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var mask: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for local: Transform3D in entry.poses:
			var tr: Transform3D = entry.holder.global_transform * local
			if tr.origin.distance_to(MARK)>18.0:
				continue
			var indices: Variant = a[Mesh.ARRAY_INDEX]
			# Target the interior of a real authored leaf face, not a
			# silhouette edge where a tiny puncture could miss entirely.
			var indexed: bool = indices is PackedInt32Array and not indices.is_empty()
			var row_count: int = indices.size() if indexed else pts.size()
			for k in range(0,row_count-2,3):
				var i0: int = indices[k] if indexed else k
				var i1: int = indices[k+1] if indexed else k+1
				var i2: int = indices[k+2] if indexed else k+2
				if uv[i0].x>=-2.9 or uv[i1].x>=-2.9 or uv[i2].x>=-2.9:
					continue
				var a0 := tr*pts[i0]
				var a1 := tr*pts[i1]
				var a2 := tr*pts[i2]
				var width := (a1-a0).cross(a2-a0).length()/maxf(.01,maxf(a0.distance_to(a1),maxf(a1.distance_to(a2),a2.distance_to(a0))))
				if width<.09:
					continue
				var inside := (a0+a1+a2)/3.0
				var score := inside.distance_squared_to(MARK+Vector3.UP*1.0)
				if score<hit_score:
					hit_score=score
					hit_center=inside
			for i in pts.size():
				var flex := _flex(pts[i],mask[i].x)
				var at: Vector3 = tr * pts[i]
				if uv[i].x < -2.9:
					var bend := _body_push(at,MARK,1.82) * flex
					touched += int(bend > .025)
					if bend > strongest:
						strongest = bend
						focus = at
				elif mask[i].x <= 0.0:
					roots += 1
					_check(is_zero_approx(flex), "rigid bark and roots cannot react")
	_check(touched >= 4 and strongest > .085 and roots > 0,
		"authored leaves at the real report location intersect the brush: %d at up to %.3f m" % [touched,strongest])
	var eye := MARK+Vector3(.23,1.82*.88,0.)
	_check(_body_push(eye,MARK,1.82)>1.5*_body_push(eye,MARK,1.82,false),
		"leaves next to the eye get stronger local clearance")
	for control:Vector3 in [MARK+Vector3(.8,1.6,0),MARK+Vector3(.2,.3,0),MARK+Vector3(.4,2.4,0)]:
		_check(is_equal_approx(_body_push(control,MARK,1.82),_body_push(control,MARK,1.82,false)),
			"adjacent fronds and ground retain original push away from the eye")
	_check(is_zero_approx(_body_push(MARK + Vector3(.4,4,0),MARK,1.82))
		and is_zero_approx(_body_push(MARK + Vector3(2,1,0),MARK,1.82)),
		"higher fronds and neighboring trees outside the body radius stay in ambient motion")
	_check(hit_score<16.0,"nearby real leaf face is available for captured puncture")
	print("FOLIAGE PUNCTURE WITNESS: a real shaded leaf face %.3f m from contact height"%sqrt(hit_score))
	if "--render-contact" in OS.get_cmdline_user_args():
		if DisplayServer.get_name()=="headless":
			_check(false,"render-contact requires a real Compatibility display")
		elif failures==0:
			await _render_contacts(world,focus,hit_center)
	world.free()
	if failures == 0:
		print("CRACKSHOT LEAF BRUSH PASS: recorded canopy overlap, %d responsive leaf vertices up to %.3f m, fixed bark and roots, bounded wake" % [touched,strongest])
	quit(1 if failures > 0 else 0)
