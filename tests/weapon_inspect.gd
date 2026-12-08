extends SceneTree

const Controls := preload("res://scripts/main.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const Player := preload("res://scripts/player.gd")
const Inspect := preload("res://scripts/weapon_inspect.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, what: String) -> void:
	if not value:
		failed += 1
		printerr("CRACKSHOT WEAPON INSPECT FAIL: ",what)

func _run() -> void:
	var game := Controls.new()
	game._install_controls()
	game.free()
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor,actor.camera)
	arsenal.set_physics_process(false)
	arsenal.set_process(false)
	var profiles: Array[Transform3D] = []
	for role in [0,1,2,3]:
		arsenal.select_weapon(role)
		arsenal.tick_timers(.19)
		arsenal._process(.60)
		var rest: Transform3D = arsenal._view.transform
		var camera_before := actor.camera.global_transform
		var rounds := arsenal.magazines.duplicate()
		expect(arsenal.inspect_weapon(),"stock role %d starts inspection"%role)
		arsenal._process(.48)
		expect(arsenal.is_inspecting() and not arsenal._view.transform.is_equal_approx(rest),"stock role %d visibly reveals the actual viewmodel"%role)
		expect(arsenal.magazines==rounds and actor.camera.global_transform.is_equal_approx(camera_before),"inspection changes neither ammo nor actual view/aim")
		profiles.append(arsenal._view.transform)
		arsenal._process(Inspect.duration(role,false))
		expect(not arsenal.is_inspecting() and arsenal._view.transform.is_equal_approx(rest),"stock role %d returns to exact resting transform"%role)
	for i in range(profiles.size()):
		for j in range(i):
			expect(not profiles[i].is_equal_approx(profiles[j]),"distinct inspection poses for roles %d and %d"%[i,j])

	arsenal.touch_input = true
	arsenal.set_physics_process(true)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await physics_frame
	await physics_frame
	expect(arsenal.is_inspecting(),"physical I key reaches the actual arsenal binding")
	key = InputEventKey.new()
	key.physical_keycode = KEY_I
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	arsenal.set_physics_process(false)
	arsenal._process(.40)
	var mag := arsenal.magazines[3]
	expect(arsenal.fire_weapon() and arsenal.magazines[3]==mag-1 and not arsenal.is_inspecting(),"firing cancels immediately without delaying the shot")
	arsenal._process(.016)
	expect(arsenal._inspect_last_offset.is_zero_approx(),"firing pose cannot inherit inspection offset")
	arsenal.tick_timers(1.0)
	arsenal._process(.20)
	expect(arsenal.inspect_weapon() and arsenal.reload_weapon() and not arsenal.is_inspecting(),"reload has priority over inspection")
	arsenal.tick_timers(2.0)
	arsenal._process(.20)
	expect(arsenal.inspect_weapon(),"can inspect again after a reload")
	arsenal.select_weapon(0)
	expect(not arsenal.is_inspecting(),"equip cancels inspection")
	arsenal.tick_timers(.20)
	arsenal._process(.20)
	expect(arsenal.inspect_weapon(),"can inspect a newly equipped gun")
	arsenal.melee_attack()
	expect(not arsenal.is_inspecting(),"melee input cancels inspection")
	expect(arsenal.inspect_weapon(),"can inspect after melee without a target")
	actor.traversal_motion.emit(&"dash",1.0,0.0)
	expect(not arsenal.is_inspecting(),"real traversal signal cancels on dash")
	expect(arsenal.inspect_weapon(),"can inspect after dash")
	arsenal.input_suspended = true
	expect(not arsenal.is_inspecting() and not arsenal.inspect_weapon(),"pause clears or rejects inspection")
	arsenal.input_suspended = false

	for role in [0,1,2,3]:
		arsenal.reset_arsenal()
		arsenal.select_weapon(role)
		arsenal.tick_timers(.20)
		arsenal.super_charge = 100  # Isolated weapon transformation fixture.
		expect(arsenal.activate_super(),"role %d activates its Super"%role)
		if role==2:
			expect(arsenal.sidearm_time_stop_active() and arsenal.inspect_weapon(),"Time Stop keeps the single sidearm available to inspect")
			arsenal._cancel_inspect()
		else:
			expect(not arsenal.inspect_weapon(),"inspection waits for role %d conversion"%role)
		arsenal.tick_timers(.30)
		arsenal._process(.30)
		if role in [0,3]:
			expect(not arsenal.inspect_weapon(),"inspection does not interrupt the real saw or magazine transfer")
		arsenal.tick_timers(1.30)
		arsenal._process(1.30)
		var time := arsenal.super_remaining
		var model: Node3D = arsenal._viewmodel_rigs[role]["model"]
		var form := model.transform
		expect(arsenal.inspect_weapon(),"role %d can inspect its live super form"%role)
		arsenal._process(.57)
		expect(arsenal.is_inspecting() and is_equal_approx(arsenal._super_blend,0.0 if role==2 else 1.0)
			and is_equal_approx(arsenal.super_remaining,time) and model.transform.is_equal_approx(form),
			"inspection presents role %d live form without folding it or owning the super timer"%role)
		arsenal.tick_timers(time+.01)
		expect(not arsenal.is_inspecting(),"super expiry interrupts inspection for role %d"%role)
	_check_finger_twirl(arsenal)
	_check_magazine(arsenal,actor,false)
	_check_magazine(arsenal,actor,true)
	if failed == 0:
		print("CRACKSHOT WEAPON INSPECT PASS: finger twirl, stock/converted magazine check, physical I key, and action priority")
	quit(1 if failed else 0)


func _check_finger_twirl(arsenal: Node3D) -> void:
	for enhanced: bool in [false,true]:
		arsenal.reset_arsenal()
		arsenal.select_weapon(2)
		arsenal.tick_timers(.20)
		if enhanced:
			arsenal.super_charge = 100  # Isolated weapon transformation fixture.
			arsenal.activate_super()
			arsenal.tick_timers(.75)
		arsenal._process(.75)
		var rig: Dictionary = arsenal._viewmodel_rigs[2]
		var chassis: Node3D = rig.chassis
		var second: Node3D = rig.secondary
		var resting: Transform3D = chassis.transform*second.transform
		var finger := Vector3(.021,-.075,-.051)
		var initial_mag: Array = arsenal.magazines.duplicate()
		expect(arsenal.inspect_weapon(),"pistol starts its finger twirl")
		var last := chassis.basis.z
		var angle := 0.0
		var anchored := true
		var second_stays := true
		for frame in 83:
			arsenal._process(Inspect.duration(2,enhanced)/80.0)
			var now := chassis.basis.z
			angle += atan2(last.cross(now).dot(Vector3.RIGHT),last.dot(now))
			last = now
			anchored = anchored and (chassis.transform*finger).distance_to(finger)<.0001
			second_stays = second_stays and (not enhanced or (chassis.transform*second.transform).is_equal_approx(resting))
		expect(absf(angle-3.0*TAU)<.025 and Inspect.duration(2,false)<1.65 and anchored,"pistol completes three fast, anchored turns")
		expect(second_stays and chassis.transform.is_equal_approx(Transform3D.IDENTITY),"only the right pistol turns; its chassis resets exactly")
		expect(arsenal.magazines==initial_mag,"pistol twirl never changes ammo")

func _check_magazine(arsenal: Node3D,actor: Node3D,enhanced: bool) -> void:
	arsenal.reset_arsenal()
	arsenal.select_weapon(3)
	arsenal.tick_timers(.20)
	arsenal.magazines[3] = 2
	if enhanced:
		arsenal.super_charge = 100  # Isolated weapon transformation fixture.
		arsenal.activate_super()
		arsenal.tick_timers(1.10)
		arsenal._temporary_rifle_mag = 9
	arsenal._process(.92)
	var rig: Dictionary = arsenal._viewmodel_rigs[3]
	var magazine: Node3D = rig.sleek_mag if enhanced else rig.feed
	var bolt: Node3D = rig.action
	var original := magazine.transform
	var original_bolt := bolt.transform
	var initial_rounds: Array = arsenal.magazines.duplicate()
	var initial_charge: int = arsenal._temporary_rifle_mag
	var camera_before: Transform3D = actor.camera.global_transform
	expect(arsenal.inspect_weapon(),"rifle starts an inspection on its current magazine")
	arsenal._process(Inspect.duration(3,enhanced)*.56)
	var label := rig.get("inspect_readout") as Label3D
	expect(magazine.visible and magazine.position.distance_to(original.origin)>.19,
		"support hand has removed the current magazine from its well")
	expect(not enhanced or not bool(rig.feed.visible),"converted inspection never presents a second magazine")
	var finish := magazine.get_node_or_null("SugiliteOuterSleeve/SugiliteDisplayFinish") as MeshInstance3D
	if enhanced:
		var stone := finish.material_override as ShaderMaterial if is_instance_valid(finish) else null
		expect(is_instance_valid(finish) and finish.is_visible_in_tree() and stone!=null
			and stone.shader.resource_path.ends_with("motorcycle_body_finish.gdshader")
			and stone.get_shader_parameter(&"sugilite")==true,
			"converted inspection presents the existing veined sugilite finish")
		var sleeve := magazine.get_node_or_null("SugiliteOuterSleeve") as Node3D
		expect(sleeve!=null and sleeve.scale.is_equal_approx(Vector3(.78,1.0,.93))
			and sleeve.position.is_zero_approx(),"converted outer artwork is narrower with the authored inspection seat unchanged")
	else:
		expect(finish==null,"stock inspection does not gain the conversion finish")
	var expected_readout := "9 / 12" if enhanced else "2 / 12"
	var actual_readout := label.text if is_instance_valid(label) else "<missing>"
	expect(is_instance_valid(label) and label.visible and actual_readout==expected_readout,
		"readout checks live rounds and capacity for the %s Farline magazine: expected %s, got %s"
		%["converted" if enhanced else "stock",expected_readout,actual_readout])
	var window := rig.get("inspect_fill_window") as Node3D
	expect(is_instance_valid(window) and window.visible,"inspection shows a dimensional charge cutaway")
	if is_instance_valid(window):
		var occupied := 9 if enhanced else 2
		expect(window.get_meta(&"fill_state")==Vector3i(occupied,12,int(enhanced))
			and rig.inspect_fill_cores.size()==12,"cutaway follows live occupancy")
		var visible_count := 0
		for index in 12:
			var core: MeshInstance3D = rig.inspect_fill_cores[index]
			visible_count += int(core.is_visible_in_tree())
			expect(core.mesh is PrismMesh and core.mesh.get_aabb().size.z>.004
				and core.get_parent()==rig.inspect_fill_slots[index],
				"each stored charge is a real 3D prism seated in its own recess")
			var crystal := core.material_override as ShaderMaterial
			expect(crystal!=null and crystal.get_shader_parameter(&"color")==
				(Color("#d5a7fc") if enhanced else Color("#72ebce")),
				"charge crystals distinguish stock and converted finishes")
		expect(visible_count==occupied,"only occupied recesses contain visible charge crystals")
		expect(window.get_parent()==rig.model and window.find_children("*","CollisionObject3D").is_empty(),
			"cutaway is isolated to the held inspection art")
	var camera: Camera3D = actor.camera
	if is_instance_valid(window):
		var silhouette: Rect2 = Inspect._magazine_art_rect(magazine,camera)
		var visible_rect := camera.get_viewport().get_visible_rect()
		expect(silhouette.has_area() and not camera.is_position_behind(window.global_position)
			and visible_rect.has_point(camera.unproject_position(window.global_position))
			and camera.unproject_position(window.global_position).distance_to(silhouette.get_center())<2.0,
			"graphical window is seated in the projected magazine rather than floating above it")
		var measured: Array[Vector2] = []
		for index: int in (9 if enhanced else 2):
			var core: MeshInstance3D = rig.inspect_fill_cores[index]
			var cell := camera.unproject_position(core.global_position)
			expect(silhouette.grow(2.0).has_point(cell) and visible_rect.has_point(cell)
				and not camera.is_position_behind(core.global_position),
				"the live stored charge can be seen inside the magazine face")
			for previous in measured:
				expect(previous.distance_to(cell)>2.0,"projected occupied cells remain individually countable")
			measured.append(cell)
	expect(is_instance_valid(label) and not camera.is_position_behind(label.global_position)
		and camera.get_viewport().get_visible_rect().has_point(camera.unproject_position(label.global_position)),
		"magazine readout stays in the first-person view")
	expect(rig.offhand.position.distance_to(magazine.transform*Vector3(-.046,-.044,.034))<.015,
		"the actual support glove stays on the magazine")
	expect(bolt.transform.is_equal_approx(original_bolt) and actor.camera.global_transform.is_equal_approx(camera_before),
		"checking the magazine neither cycles the bolt nor changes aim")
	expect(arsenal.magazines==initial_rounds and arsenal._temporary_rifle_mag==initial_charge and arsenal._reload_remaining==0.0,
		"check does not reload, add ammo, or consume a round")
	if enhanced:
		arsenal.input_suspended = true
	else:
		arsenal._process(Inspect.duration(3,enhanced))
	expect(not arsenal.is_inspecting() and magazine.transform.is_equal_approx(original) and (not is_instance_valid(label) or not label.visible) and (not is_instance_valid(window) or not window.visible),
		"elapsed or interrupted check returns the exact carried magazine and clears the readout")
	arsenal.input_suspended = false
