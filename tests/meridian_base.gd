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
	# At the broadened arrival, an exterior actor on the lane shoulder is
	# reached by the adjacent sentinel without shooting through the railing.
	shielded.position = BASE.RAMP_FOOT+Vector3(-6.35,.05,.5)
	root.add_child(shielded)
	var dummy := RemnantProbe.new()
	dummy.position = Vector3(-9,0.01,44)
	dummy.exterior_creature = false
	root.add_child(dummy)
	var distant := RemnantProbe.new()
	distant.position = Vector3(7,0.01,82)
	root.add_child(distant)
	_box(Vector3(0,BASE.RAMP_FOOT.y-1,23),Vector3(180,2,180))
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
	expect(_ray(base,Vector3(0,10.0,-17),Vector3(0,10.0,19.65)).is_empty(),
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
	var trunnion := sentinel.get_node("PitchTrunnion") as Node3D
	var port := base.get_node("RampSentinelLeft") as Node3D
	var mounted := trunnion.get_node("MountedGridline/PersistentChassis")
	var hit_emitter := _ray(base,trunnion.to_global(Vector3(0,.10,-1.83)),trunnion.to_global(Vector3(0,.10,-1.18)))
	expect(sentinel.has_node("LoadBearingSwingArm/AzimuthTurntable")
		and mounted.has_node("RepeaterBridge") and mounted.has_node("DetachableMagazine")
		and trunnion.has_node("LuminousEmitter") and hit_emitter.get("collider")==trunnion.get_node("SentinelEmitterHousing"),
		"friendly swivel turret mounts real Gridline cosmetic parts with a fitted colliding housing")
	expect(trunnion.position.y>1.5 and is_equal_approx(sentinel.position.x,-port.position.x)
		and port.has_node("PitchTrunnion/MountedGridline") and not trunnion.has_node("MountedGridline/FiringGlove"),
		"the two raised swing-arm mounts mirror the ramp without player-only view hands")
	expect(not _ray(base,Vector3(18.2,11.09,-18.98),Vector3(18.2,11.09,-20.52)).is_empty(),
		"adjacent retained window pane blocks the actual visible opening")
	var threshold := _ray(base,Vector3(lift_axis.x,10.5,-18.98),Vector3(lift_axis.x,10.5,lift_axis.z))
	expect(threshold.is_empty(),"the parked lower lift has an open entrance through the former window bay")
	# v225 replaced two solid façade bays with walk-through museums.
	# Preserve all former probes; only the eight intentional openings
	# change expectation. Also check the newly exposed jambs and lintels.
	for side: float in [-1.0,1.0]:
		for x: float in [8.0,9.15,10.2,26.4]:
			for y: float in [9.7,11.0,13.10,15.2,16.7,17.4]:
				var at := Vector3(side*x,y,-19.95)
				var open := x<9.8 and y<12.18
				expect(_ray(base,at+Vector3.BACK,at+Vector3.FORWARD).is_empty()==open,
					"south façade has correct opening/solid state at x %.2f y %.2f" % [side*x,y])
		for x: float in [6.75,7.0,9.95,10.35]:
			for y: float in [9.7,11.0,13.1]:
				var jamb := Vector3(side*x,y,-19.95)
				expect(not _ray(base,jamb+Vector3.BACK,jamb+Vector3.FORWARD).is_empty(),
					"museum jamb and adjoining wall remain sealed at x %.2f y %.2f" % [side*x,y])
		for y: float in [9.7,11.0,12.02,12.34,13.1]:
			var center := Vector3(side*8.46,y,-19.95)
			expect(_ray(base,center+Vector3.BACK,center+Vector3.FORWARD).is_empty()==(y<12.18),
				"museum arch and lintel meet the authored clear height at %.2f" % y)
	expect(_ray(base,Vector3(0,10.0,-18.8),Vector3(0,10.0,-21.0)).is_empty(),
		"south stealth doorway center is deliberately open")
	# Both visible North doorway pilasters match their actual side faces.
	# Neither creates an invisible lip inside the 8.8 m ramp entrance.
	for side: float in [-1.0,1.0]:
		for z: float in [20.37,20.79]:
			var y := 10.15
			var hit := _ray(base,Vector3(side*4.40,y,z),Vector3(side*5.55,y,z))
			var left_edge := 4.57 if z<20.5 else 4.79
			expect(not hit.is_empty() and absf(absf(hit.position.x)-left_edge)<.012,
				"north jamb collision fits the visible face on side %.0f at %.2f" %[side,z])
	for x: float in [-4.0,0.0,4.0]:
		expect(_ray(base,Vector3(x,10.3,19.25),Vector3(x,10.3,21.15)).is_empty(),
			"north jamb does not clip the playable ramp opening")
	# The marked pillar faces inward from the South pressure connector.
	# Its siblings use the same physical core, outside each open portal.
	for sign_z: float in [-1.0,1.0]:
		var post_z := sign_z*18.875
		for sign_x: float in [-1.0,1.0]:
			var post := _ray(base,Vector3(sign_x*4.42,10.65,post_z),Vector3(sign_x*5.61,10.65,post_z))
			expect(post.get("collider")==base._body and absf(absf(post.position.x)-4.825)<.010,
				"inner portal post stops a side ray at the visible core face")
		for lane_x: float in [-4.25,0.0,4.25]:
			expect(_ray(base,Vector3(lane_x,10.65,post_z-.95),Vector3(lane_x,10.65,post_z+.95)).is_empty(),
				"inboard lanes stay open around the fitted posts")
	var traveler := CharacterBody3D.new()
	traveler.collision_mask = 1
	var traveler_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius=.32
	capsule.height=1.78
	traveler_shape.shape=capsule
	traveler_shape.position.y=.89
	traveler.add_child(traveler_shape)
	root.add_child(traveler)
	var start := Transform3D(Basis.IDENTITY,Vector3(4.15,9.045,-18.875))
	var touch := KinematicCollision3D.new()
	expect(traveler.test_move(start,Vector3.RIGHT*1.42,touch) and touch.get_collider()==base._body
		and touch.get_normal().x<-.9,"a standing capsule cannot pass through the marked post")
	traveler.free()
	var underneath := _ray(base,Vector3(0,5.25,1),Vector3(0,0.1,1))
	expect(underneath.is_empty(),"station underside is visibly and physically suspended")
	var portal: Vector3 = BASE.NORTH_RAMP_ENTRY
	expect(is_equal_approx(BASE.DECK_TOP-portal.y,3.0) and portal.x>20.0,"right-hull threshold is half a level below the atrium")
	for z: float in [12.0,20.1,21.0,31.0,33.0,43.0,52.7,62.0,65.4,68.5]:
		var lane := BASE.north_ramp_at(z)
		for x: float in [-3.42,0,3.42]:
			var spot := lane+Vector3(x,0,0)
			var hit := _ray(base,spot+Vector3.UP*.45,spot-Vector3.UP*.45)
			expect(not hit.is_empty() and absf(hit["position"].y-lane.y)<0.1,"walkable ramp across width at (%.1f, %.1f)" % [x,z])
	var old_pos := BASE.RAMP_TOP.lerp(BASE.RAMP_FOOT,.42)
	var recovered := base.recover_north_ramp_checkpoint(old_pos)
	expect(recovered.distance_to(BASE.north_ramp_at(old_pos.z))<.1,"old ramp saves moved onto the curving drive surface")
	expect(base.recover_north_ramp_checkpoint(recovered).is_equal_approx(recovered),"migration leaves the new ramp position intact")
	expect(base.recover_north_ramp_checkpoint(BASE.SPAWN_OFFSET).is_equal_approx(BASE.SPAWN_OFFSET),"the atrium spawn is not migrated")
	var ramp_traveler := CharacterBody3D.new()
	ramp_traveler.collision_mask=1
	ramp_traveler.floor_snap_length=.45
	ramp_traveler.position=BASE.north_ramp_at(68.0)+Vector3.UP*1.0
	var feet := CollisionShape3D.new()
	var ramp_capsule := CapsuleShape3D.new()
	ramp_capsule.radius=.39
	ramp_capsule.height=1.82
	feet.shape=ramp_capsule
	ramp_traveler.add_child(feet)
	root.add_child(ramp_traveler)
	await _ticks(3)
	for stop: float in [18.0,68.2]:
		for tick in 650:
			await physics_frame
			var remaining := stop-ramp_traveler.position.z
			if absf(remaining)<.27:
				break
			var next := BASE.north_ramp_at(ramp_traveler.position.z+signf(remaining)*1.3)
			var heading := Vector3(next.x-ramp_traveler.position.x,0.0,next.z-ramp_traveler.position.z).normalized()
			ramp_traveler.velocity.x=heading.x*10.0
			ramp_traveler.velocity.z=heading.z*10.0
			ramp_traveler.velocity.y-=.42
			ramp_traveler.move_and_slide()
		var expected_y := BASE.north_ramp_at(stop).y+.91
		expect(absf(ramp_traveler.position.z-stop)<.28 and absf(ramp_traveler.position.y-expected_y)<.2,
			"continuous bidirectional travel to z %.1f at the correct height" % stop)
	ramp_traveler.queue_free()
	var cover := _box(Vector3(0,BASE.RAMP_FOOT.y+4,BASE.RAMP_FOOT.z-2.5),Vector3(20,8,0.50))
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
	var pulses: int = base._turrets[0]["pulses"]
	var anchor := sentinel.position
	shielded.position = Vector3(14.0,1.05,53.0)
	base.set_defense_active(true)
	await _ticks(8)
	var slope := trunnion.rotation.x
	expect(slope<-.08 and absf(sentinel.rotation.x)<.001 and sentinel.position.is_equal_approx(anchor),
		"fast traverse and separate mechanical pitch track downhill while the swivel stays attached")
	var swept_hit := _ray(base,trunnion.to_global(Vector3(0,.10,-1.85)),trunnion.to_global(Vector3(0,.10,-1.26)))
	expect(swept_hit.get("collider")==trunnion.get_node("SentinelEmitterHousing"),
		"the fitted housing follows both mechanical joints while tracking")
	await _ticks(105)
	expect(int(base._turrets[0]["pulses"])-pulses>=3 and shielded.damage>d,
		"clear moving targets receive several pulses at the faster cadence")
	expect(BASE.SENTRY_PULSE_DAMAGE/BASE.SENTRY_PULSE_SECONDS<31.0,
		"faster pulses do not substantially inflate sustained damage")
	base.set_defense_active(false)
	d = shielded.damage
	await _ticks(75)
	expect(shielded.damage == d,"stopping defense suspends further damage")
	if failures == 0:
		print("CRACKSHOT MERIDIAN PASS: suspended platform, solid window, real ramp walk, filtered and blocked defense")
	quit(0 if failures==0 else 1)
