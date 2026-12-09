extends SceneTree

const Game:=preload("res://main.tscn")
const Arena:=preload("res://scripts/arena.gd")
var failures:=0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok:bool, label:String) -> void:
	if not ok:
		printerr("MERIDIAN CLEANROOM INTEGRATION FAIL: ",label)
		failures+=1

func _run() -> void:
	var game:=Game.instantiate()
	var stub:="user://qa_cleanroom-%d" % Time.get_ticks_usec()
	game.campaign_save_path=stub+".run"
	game.reward_save_path=stub+".rewards"
	game.graphics_settings_path=stub+".graphics"
	root.add_child(game)
	for i in 24:
		await process_frame
	var arena:Node3D=game.arena
	var world:Node3D=arena.open_world
	var carrier:Node3D=world.base
	var hub:Node3D=carrier.get_node_or_null("MeridianTwinKeels")
	if not is_instance_valid(hub):
		printerr("MERIDIAN CLEANROOM INTEGRATION FAIL: actual boot never loaded the new station")
		game.queue_free()
		await process_frame
		quit(1)
		return
	_expect(carrier.find_child("CarrierSkin",true,false)==null and carrier.find_child("MeridianLayoutLinks",true,false)==null,
		"legacy geometry and collision are not present or hidden")
	_expect(arena.find_child("*StealthTraining*",true,false)==null,"actual game does not instantiate the stealth room")
	_expect(not game.has_method(&"_update_stealth_hud"),"actual game has no dedicated stealth HUD")
	_expect(arena.zone_at(world.spawn_at_base())==Arena.RangeId.ATRIUM,"spawn is on the new starboard hub deck")
	var sample_road:Vector3=carrier.to_global(carrier.RAMP_FOOT)
	_expect(hub.to_global(hub.dry_ramp_foot()).distance_to(sample_road)<.03,"actual arrival road joins existing Basin datum")
	# Match the actual screenshot location: stand at the foot and survey
	# the old sand gap along the center and on both sides of the lane.
	world.update_view(sample_road,false)
	await physics_frame
	await physics_frame
	var promenade := world.find_child("MeridianPromenadeRoad",true,false) as MeshInstance3D
	_expect(is_instance_valid(promenade),"arrival tile streams the actual paved promenade")
	if is_instance_valid(promenade):
		var asphalt := promenade.to_local(sample_road)
		var edge := promenade.mesh.get_aabb()
		_expect(asphalt.z > edge.position.z and asphalt.z < edge.position.z+.10,
			"the rendered pavement extends 5 cm underneath the foot")
	for lateral:float in [-4.8,0.,4.8]:
		for setback:float in [.08,.5,1.,1.75,2.25]:
			var p:=sample_road+carrier.global_basis*Vector3(lateral,0,setback)
			var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.36,p-Vector3.UP*.18,1)
			var hit:=carrier.get_world_3d().direct_space_state.intersect_ray(ray)
			var body:=hit.get("collider") as StaticBody3D
			_expect(is_instance_valid(body) and body.name==&"MeridianPromenadeCollision"
				and absf(hit.position.y-sample_road.y)<.04 and hit.normal.y>.99,
				"continuous level pavement before ramp at lateral %.1f, setback %.2f" %[lateral,setback])
	for spec:Array in [[&"TrainingTutorial",Arena.RangeId.TUTORIAL],[&"TrainingPlates",Arena.RangeId.PLATES],
			[&"TrainingFoundry",Arena.RangeId.ROBOTS],[&"TrackAccess",Arena.RangeId.RACETRACK]]:
		_expect(arena.zone_at(hub.service_anchor(spec[0]))==spec[1],"new game anchor "+str(spec[0]))
	_expect(not arena.zone_targets(Arena.RangeId.PLATES).is_empty(),"pressure hall retains actual usable targets")
	_expect(not arena.zone_enemies(Arena.RangeId.ROBOTS).is_empty(),"foundry retains actual practice enemies")
	var bridge:Vector3=hub.to_global(Vector3(0,11.05,0))
	_expect(arena.zone_at(bridge)==Arena.RangeId.ATRIUM,"under-track bridge remains part of the hub")
	var old_stealth:Vector3=carrier.to_global(Vector3(0,9,-54))
	_expect(arena.recover_meridian_room_checkpoint(old_stealth).distance_to(world.spawn_at_base())<.05,
		"an old stealth save recovers onto the new hub")
	var world_marker:Vector3=carrier.to_global(Vector3(230,4.2,230))
	_expect(arena.recover_meridian_room_checkpoint(world_marker)==world_marker,"Basin positions are not migrated")
	var workshop_lift: Node3D = game._workshop_top_lift
	_expect(is_instance_valid(workshop_lift),"the rebuilt Meridian contains the Workshop elevator")
	if is_instance_valid(workshop_lift):
		var landing: Vector3 = workshop_lift.exit_point()
		_expect(arena.zone_at(landing)==Arena.RangeId.ATRIUM,"the Workshop elevator opens into the actual Atrium")
		_expect(landing.distance_to(workshop_lift.board_point())>2.0,"the arrival point is on the public side of the elevator")
	game.queue_free()
	await process_frame
	if failures==0:
		print("MERIDIAN CLEANROOM INTEGRATION PASS: exact game scene, dock, services, zones and checkpoint routing")
	quit(int(failures>0))
