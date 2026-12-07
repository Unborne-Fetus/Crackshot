extends SceneTree

const Game := preload("res://main.tscn")
const Marshal := preload("res://scripts/bronze_marshal.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(what: bool, detail: String) -> void:
	if not what:
		failures += 1
		printerr("PLAYER HOLSTER FAIL: ",detail)

func _run() -> void:
	var game = Game.instantiate()
	root.add_child(game)
	await process_frame
	var actor = game.player
	var arsenal = game.arsenal
	actor.active = true
	arsenal.active = true
	var suit = actor.first_person_rig()
	var holster = suit.get_node("BoldSealRightHip")
	var grip = holster.get_node("RestingSidearmHandle")
	suit.pose(actor.global_transform,Vector3.ZERO,0.0,true,false,false,false,0.0)
	var stand := (holster as Node3D).position
	check(holster.visible and stand.x>.19 and stand.x<.3,"holster is attached to the right pelvis")
	check(holster.get_node("BoldSealLeather").find_children("*","MeshInstance3D",true,false).size()>10,"actual selected Bold Seal mesh is imported")
	check(holster.find_children("*","CollisionObject3D",true,false).is_empty(),"cosmetic only")
	arsenal.select_weapon(1)
	arsenal._equip_remaining=0.0
	arsenal._process(.016)
	check(grip.visible,"stowed sidearm handle is present while another slot is selected")
	var magazines: Array = arsenal.magazines.duplicate()
	arsenal.select_weapon(2)
	arsenal._process(.016)
	check(not grip.visible and arsenal._hip_draw_last_offset.length()>.1,"draw starts low and the holster handle disappears")
	check(is_equal_approx(arsenal._equip_remaining,.13),"existing equip duration stays unchanged")
	arsenal._equip_remaining=0.0
	for _i in 8:
		arsenal._process(.016)
	check(arsenal._hip_draw_last_offset.length()>.10 and not grip.visible,
		"readable draw visibly continues past ordinary equip readiness")
	for _i in 16:
		arsenal._process(.016)
	check(arsenal._hip_draw_last_offset.is_zero_approx() and not grip.visible,"draw settles fully")
	var pistol: Node3D = arsenal._models[2]
	var incoming: Node3D = arsenal._models[0]
	arsenal.select_weapon(0)
	check(arsenal.slot==0 and is_equal_approx(arsenal._equip_remaining,.13),"logical selection stays immediate")
	arsenal._process(.02)
	var start := (arsenal._view.transform*pistol.transform as Transform3D).origin
	check(pistol.visible and not incoming.visible and not grip.visible,"only outgoing sidearm appears at start of put-back")
	for _i in 8:
		arsenal._process(.02)
	var low := (arsenal._view.transform*pistol.transform as Transform3D).origin
	check(pistol.visible and low.y<start.y-.15 and not grip.visible,"visible outgoing rig moves down toward the holster")
	for _i in 4:
		arsenal._process(.02)
	var before_seat: float = grip.position.y
	check(not pistol.visible and incoming.visible and grip.visible,"one handoff to the visible settling hip handle")
	for _i in 5:
		arsenal._process(.02)
	check(grip.position.y < before_seat-.02 and pistol.transform==Transform3D.IDENTITY and arsenal.magazines==magazines,
		"grip lands at rest with the outgoing transform restored and no ammo change")
	arsenal.select_weapon(2)
	arsenal._process(.04)
	arsenal.aiming = true
	arsenal._process(.016)
	check(arsenal._hip_draw_last_offset.is_zero_approx() and not grip.visible,"aiming cancels draw presentation without an input lock")
	arsenal.aiming = false
	arsenal.select_weapon(0)
	arsenal._process(.03)
	arsenal._shot_pose = 1.0
	arsenal._process(.016)
	check(not pistol.visible and incoming.visible and grip.visible,"a shot interrupts stow and shows the already-selected weapon")
	for i in 20:
		suit.pose(actor.global_transform,Vector3.ZERO,0.0,true,true,false,false,.016)
	check(holster.position.y<stand.y-.27 and holster.position.x>.19,"hip stays attached as the suit crouches")
	suit.hide_for_action()
	check(not holster.visible,"hidden on-foot suit leaves no floating holster")
	var bike = game.bike_view
	bike.set_mounted(true,false)
	var mounted = bike.find_child("BoldSealRightHip",true,false)
	check(is_instance_valid(mounted) and mounted.position.x>.20 and mounted.get_node("RestingSidearmHandle").visible,
		"seated model also carries a stowed sidearm on the right")
	bike.set_mounted(false,false)
	var imported := Marshal.build(false)
	check(is_instance_valid(imported) and imported.find_child("BoldSealRightHip",true,false)!=null,"full model preview has matching visible prop")
	if is_instance_valid(imported):
		imported.free()
	if failures==0:
		print("PLAYER HOLSTER PASS: imported art, right hip, posture, staged draw and animated put-back, immediate input, unchanged equip and ammo, full model")
	game.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
