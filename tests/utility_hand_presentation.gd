extends SceneTree

const Arsenal := preload("res://scripts/arsenal.gd")
const Player := preload("res://scripts/player.gd")
var faults := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		faults+=1
		printerr("CRACKSHOT UTILITY HAND FAIL: ",label)

func _capture(label: String) -> void:
	if not OS.has_environment("UTILITY_PROOF") or DisplayServer.get_name()=="headless":
		return
	for n in 4:
		await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OS.get_environment("UTILITY_PROOF")+"-"+label+".png")==OK)

func _run() -> void:
	if OS.has_environment("UTILITY_PROOF"):
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color("#526273")
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color("#cedde8")
		env.environment.ambient_light_energy = .74
		root.add_child(env)
		var light := DirectionalLight3D.new()
		light.rotation_degrees=Vector3(-40,-32,0)
		light.light_energy = 1.1
		root.add_child(light)
	var player := Player.new()
	root.add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.camera.make_current()
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(player,player.camera)
	arsenal.select_weapon(Arsenal.PISTOL_SLOT)
	arsenal.set_process(false)
	arsenal.set_physics_process(false)
	# Present existing animation states synthetically; never invoke any
	# launch/fire action or spawn game projectiles in the visual probe.
	arsenal._grenade_aiming = true
	arsenal._process(.22)
	var prop := arsenal._utility_canister
	var wrist := arsenal._utility_hand
	var grip := wrist.get_node_or_null("UtilityFieldGlove") as Node3D
	var skin := player.first_person_rig()
	var pad := grip.find_child("PaddedPalm",true,false) as MeshInstance3D if grip!=null else null
	var cuff := grip.find_child("SegmentedFlightSleeve",true,false) as Node3D if grip!=null else null
	_check(pad!=null and pad.mesh is ArrayMesh and cuff!=null and grip.is_visible_in_tree(),
		"held pose uses a sculpted padded glove and matching cuff, not legacy boxes")
	if pad!=null:
		_check(pad.layers==0 and skin._supplement.any(func(item): return item.node==pad and item.shown)
			and skin._arm_active[0],"shared arm drives the skinned glove and joins the left sleeve")
		_check(pad.global_position.distance_to(prop.global_position)<.12,"grip stays next to the held prop")
	var prop_in_glove := grip.to_local(prop.global_position) if grip!=null else Vector3.INF
	_check(absf(prop_in_glove.x)<.034 and prop_in_glove.z>-.10 and prop_in_glove.z<-.045
		and prop_in_glove.y<-.042 and prop.is_visible_in_tree(),
		"compact held canister sits in the curled side of the live glove")
	var wrist_in_view := player.camera.to_local(wrist.global_position)
	_check(wrist_in_view.y>-.25 and wrist_in_view.x<-.27 and not arsenal._utility_emitter.visible,
		"raised canister stays on the left and does not light the shield emitter")
	await _capture("hold")
	arsenal._grenade_aiming = false
	arsenal._grenade_release_visual = Arsenal.UTILITY_RELEASE_TIME
	arsenal._process(.07)
	_check(wrist.visible and wrist.position.y>0.0 and not prop.visible and arsenal._grenades.is_empty(),
		"unchanged high follow-through removes only the held prop")
	if pad!=null:
		_check(skin._arm_active[0] and skin._supplement.any(func(item): return item.node==pad and item.shown),
			"the same shared sleeve and glove follow through release")
	# An optional second isolation snap makes the new wrist readable
	# behind the carried viewmodel; this is not gameplay visibility.
	if OS.has_environment("UTILITY_PROOF"):
		arsenal._view.hide()
	await _capture("release")
	arsenal._process(Arsenal.UTILITY_RELEASE_TIME)
	_check(not wrist.visible,"unchanged visual timeout hides the glove")
	if faults==0:
		print("CRACKSHOT UTILITY HAND PASS: skinned shared glove and sleeve, fitted synthetic hold and unchanged release")
	quit(int(faults!=0))
