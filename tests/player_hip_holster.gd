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
	arsenal._equip_remaining=.035
	arsenal._process(.016)
	var late_offset: float = arsenal._hip_draw_last_offset.length()
	check(late_offset<.23,"draw settles as the existing equip phase completes")
	arsenal._equip_remaining=0.0
	arsenal._process(.016)
	check(arsenal._hip_draw_last_offset.is_zero_approx() and not grip.visible,"ready pose has no added displacement")
	arsenal.select_weapon(0)
	arsenal._process(.016)
	check(grip.visible and arsenal.magazines==magazines,"switching away restores the stowed handle without changing ammo")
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
		print("PLAYER HOLSTER PASS: imported art, right hip, posture, draw and stow, unchanged equip and ammo, full model")
	game.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
