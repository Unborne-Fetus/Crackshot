extends SceneTree

const BASE := preload("res://scripts/meridian_base.gd")
const SKYWAY := preload("res://scripts/meridian_racetrack.gd")
const PLAYER := preload("res://scripts/player.gd")
const GUARD := preload("res://scripts/enemy.gd")
var failures := 0

class RemnantProbe extends Node3D:
	var exterior_creature := true
	var enabled := true
	var damage := 0.0
	func aim_point() -> Vector3:
		return global_position+Vector3.UP*1.25
	func take_damage(value: float) -> void:
		damage += value

func _initialize() -> void:
	call_deferred(&"_run")

func expect(ok: bool, info: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT MERIDIAN FAIL: ",info)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _box(at: Vector3,size: Vector3) -> StaticBody3D:
	var floor := StaticBody3D.new()
	floor.position = at
	var shape := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	shape.shape = block
	floor.add_child(shape)
	root.add_child(floor)
	return floor

func _ray(base: Node3D,start: Vector3,end: Vector3) -> Dictionary:
	return base.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,1))

func _run() -> void:
	var base := BASE.new()
	root.add_child(base)
	var clear := GUARD.new()
	clear.exterior_creature = true
	clear.position = Vector3(10,0.05,58)
	root.add_child(clear)
	clear.active = false
	var shielded := RemnantProbe.new()
	shielded.position = Vector3(0,0.05,65.5)
	root.add_child(shielded)
	var dummy := RemnantProbe.new()
	dummy.position = Vector3(-9,0.01,44)
	dummy.exterior_creature = false
	root.add_child(dummy)
	var distant := RemnantProbe.new()
	distant.position = Vector3(7,0.01,82)
	root.add_child(distant)
	_box(Vector3(0,-1,23),Vector3(180,2,180))
	var cover := _box(Vector3(0,3,62.5),Vector3(20,6,0.50))
	base.build(func(): return [clear,shielded,dummy,distant])
	base.add_wing_lift()
	base.add_wing_lift()
	await _ticks(3)
	# The atrium art pass is a layered ceiling, not a new obstacle.
	var nav_faces := 0
	for name in ["NavigationCanopyFrame","NavigationCanopyBevel","NavigationCanopyDiffuser","NavigationCanopyGuide"]:
		var layer := base.get_node_or_null(name) as MeshInstance3D
		expect(layer!=null and layer.mesh.get_surface_count()==1 and layer.mesh.get_aabb().position.y>16.0
			and layer.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"one high, non-shadowing canopy batch for "+name)
		if layer:
			nav_faces += int(layer.mesh.surface_get_array_len(0)/3.0)
	expect(nav_faces>=1500 and nav_faces<=1600,"the recessed canopy stays within 1,600 triangles and four visual draws")
	expect(_ray(base,Vector3(0,10.0,-17),Vector3(0,10.0,20.15)).is_empty(),
		"canopy work leaves the main aisle open")
	expect(_ray(base,Vector3(0,11.0,0),Vector3(0,17.8,0)).is_empty(),
		"the new baffles and navigation ring add no collision")
	var lift_axis := SKYWAY.LOWER
	expect(_ray(base,Vector3(lift_axis.x,17,lift_axis.z),Vector3(lift_axis.x,21,lift_axis.z)).is_empty(),
		"the actual recessed elevator shaft remains clear above the atrium")
	expect(not _ray(base,Vector3(14,17,-12),Vector3(14,21,-12)).is_empty(),
		"the retired elevator opening is now sealed by the restored atrium roof")
	var engines := base.get_node("WingLiftExhaust/WingThrusterPlumes") as MultiMeshInstance3D
	var mirrored := true
	var nozzles: Array = engines.get_parent().get_meta(&"lift_world_offsets")
	for pose: Transform3D in nozzles:
		var counterpart := false
		for other: Transform3D in nozzles:
			counterpart = counterpart or (is_equal_approx(pose.origin.x,-other.origin.x)
				and is_equal_approx(pose.origin.y,other.origin.y) and is_equal_approx(pose.origin.z,other.origin.z)
				and pose.basis == other.basis)
		mirrored = mirrored and counterpart and absf(pose.origin.x)>=50.0 and pose.basis.get_scale().x>=4.2
	expect(engines.multimesh.instance_count==4 and nozzles.size()==4 and mirrored,
		"four large active thrusters form exact port/starboard pairs outside the docking lane")
	for part in 3:
		var bell := engines.get_parent().get_node("EngineBells%d"%part) as MultiMeshInstance3D
		expect(bell.multimesh.instance_count==4,"one draw for each shared set of four engine bell parts")

	var sentinel := base.get_node("RampSentinelRight") as Node3D
	var hit_emitter := _ray(base,sentinel.to_global(Vector3(0,.08,-1.83)),sentinel.to_global(Vector3(0,.08,-1.18)))
	expect(sentinel.has_node("PulseReceiver") and sentinel.has_node("LuminousEmitter") and hit_emitter.get("collider")==sentinel.get_node("SentinelEmitterHousing"),"friendly pulse turret has a distinct receiver and a fitted colliding emitter")
	expect(not _ray(base,Vector3(18.2,11.09,-18.98),Vector3(18.2,11.09,-20.52)).is_empty(),
		"adjacent retained window pane blocks the actual visible opening")
	var threshold := _ray(base,Vector3(lift_axis.x,10.5,-18.98),Vector3(lift_axis.x,10.5,lift_axis.z))
	expect(threshold.is_empty(),"the parked lower lift has an open entrance through the former window bay")
	# Check the user-reported south façade edges next to the intentional
	# stealth doorway. Each segment must remain solid at standing/jump height.
	for side: float in [-1.0,1.0]:
		for x: float in [8.0,9.15,10.2,26.4]:
			for y: float in [9.7,11.0,13.10,15.2,16.7,17.4]:
				var at := Vector3(side*x,y,-19.95)
				expect(not _ray(base,at+Vector3.BACK,at+Vector3.FORWARD).is_empty(),
					"south façade stays sealed beside gap/corner at x %.2f y %.2f" % [side*x,y])
	expect(_ray(base,Vector3(0,10.0,-18.8),Vector3(0,10.0,-21.0)).is_empty(),
		"south stealth doorway center is deliberately open")
	var underneath := _ray(base,Vector3(0,5.25,1),Vector3(0,0.1,1))
	expect(underneath.is_empty(),"station underside is visibly and physically suspended")
	for z: float in [12.0,21.0,31.0,43.0,52.7,55.0]:
		var floor_hit := _ray(base,Vector3(0,9.5,z),Vector3(0,-1.0,z))
		var expected := clampf((54.0-z)/34.0,0,1)*9.0
		expect(not floor_hit.is_empty() and absf(floor_hit["position"].y-expected)<0.2,"walkable ramp matches terrain at z %.1f" % z)
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var player := PLAYER.new()
	player.position = BASE.SPAWN_OFFSET
	root.add_child(player)
	await _ticks(8)
	Input.action_press(&"move_back")
	await _ticks(565)
	Input.action_release(&"move_back")
	expect(player.position.z>54.0 and absf(player.position.y)<0.20, "a real player can walk from spawn to the ground without teleporting")
	await _ticks(72)
	expect(is_equal_approx(clear.health,clear.max_health),"paused defense produces no pulse")
	base.set_defense_active(true)
	await _ticks(96)
	expect(clear.health<clear.max_health,"ramp defense damages a clear exterior Remnant")
	expect(is_zero_approx(shielded.damage),"solid cover blocks both defenders")
	expect(is_zero_approx(dummy.damage) and is_zero_approx(distant.damage),"training targets and non-ramp targets ignored")
	cover.queue_free()
	await _ticks(6)
	clear.enabled = false
	await _ticks(135)
	expect(shielded.damage > 0,"removing cover allows a newly clear enemy to be hit")
	base.set_defense_active(false)
	var d := shielded.damage
	await _ticks(75)
	expect(shielded.damage == d,"stopping defense suspends further damage")
	if failures == 0:
		print("CRACKSHOT MERIDIAN PASS: suspended platform, solid window, real ramp walk, filtered and blocked defense")
	quit(0 if failures==0 else 1)
