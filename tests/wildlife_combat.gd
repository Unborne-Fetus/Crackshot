extends SceneTree

const Guns = preload("res://scripts/arsenal.gd")
const Habitat = preload("res://scripts/basin_wildlife.gd")
const Roof = preload("res://scripts/fortress_district.gd")
var failures := 0

class WildlifeHitbox extends StaticBody3D:
	var health := 900.0
	func take_damage(amount: float) -> void:
		health -= amount

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("WILDLIFE COMBAT FAIL: ",label)

func box(body: StaticBody3D,at: Vector3,size: Vector3,layer: int) -> void:
	body.position = at
	body.collision_layer = layer
	var coll := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	coll.shape = shape
	body.add_child(coll)
	root.add_child(body)

func _run() -> void:
	var actor := CharacterBody3D.new()
	root.add_child(actor)
	var cam := Camera3D.new()
	actor.add_child(cam)
	var gun := Guns.new()
	root.add_child(gun)
	gun.setup(actor,cam)
	gun.active = false
	var target := WildlifeHitbox.new()
	target.add_to_group(&"basin_fauna")
	box(target,Vector3(0,1,-7),Vector3(0.8,0.8,0.8),32)
	box(StaticBody3D.new(),Vector3(0,1,-3),Vector3(6,3,0.2),Roof.ROOF_GUARD_MASK)
	for i in 3:
		await physics_frame
	var start := Vector3(0,1,0)
	gun._damage_ray(start,Vector3.FORWARD,15.0,25.0,1,Color.WHITE,-1.0,1.0,-1,{},2)
	check(is_equal_approx(target.health,875.0),"wildlife is damageable through the NPC-only roof boundary, which is not cover")
	gun._explode(Vector3(0,1,-4.9))
	check(target.health<875.0,"physical grenade affects nearby wildlife")
	check(not target.is_in_group(&"arena_enemy"),"wildlife is not a garrison or finisher target")
	var actual_wall := StaticBody3D.new()
	box(actual_wall,Vector3(0,1,-5.8),Vector3(6,3,0.2),1)
	for i in 3:
		await physics_frame
	var health := target.health
	gun._damage_ray(start,Vector3.FORWARD,15.0,25.0,1,Color.WHITE,-1.0,1.0,-1,{},2)
	gun._explode(Vector3(0,1,-4.9))
	check(is_equal_approx(target.health,health),"actual solid walls still protect wildlife against either hit")
	var habitat := Habitat.new()
	root.add_child(habitat)
	habitat.setup(null,actor,null)
	var first := &"fauna_08_08_00"
	var member := &"fauna_08_08_01"
	var unrelated := &"fauna_08_08_06"
	var passive := &"fauna_08_08_07"
	box(StaticBody3D.new(),Vector3(30,-.3,0),Vector3(22,.6,25),1)
	actor.position=Vector3(26,0,5)
	habitat._spawn({"id":first,"species":1},Vector3(26,.02,0))
	habitat._spawn({"id":member,"species":1},Vector3(29,.02,-1))
	habitat._spawn({"id":unrelated,"species":1},Vector3(32,.02,-1))
	habitat._spawn({"id":passive,"species":2},Vector3(30,.02,4))
	for i in 3:
		await physics_frame
	var scout = habitat._live[first]
	var herd = habitat._live[member]
	var passer = habitat._live[unrelated]
	var timid = habitat._live[passive]
	var origin: Vector3 = scout.aim_point()+Vector3(0,0,3)
	gun._damage_ray(origin,Vector3.FORWARD,10.0,12.0,1,Color.WHITE,-1.0,1.0,-1,{},2)
	check(scout.health<scout.max_health and scout._provoked>0.0 and scout._alert_time>0.0,
		"a surviving wildlife hit produces a reaction even from the suppressed pistol")
	check(herd._provoked>0.0 and passer._provoked==0.0,
		"a hurt Glasshorn alerts its own nearby herd but does not aggro a different herd")
	var by_timid: Vector3 = timid.aim_point()+Vector3(1.2,0,0)
	habitat.report_projectile_pass(by_timid+Vector3.BACK*5.0,by_timid+Vector3.FORWARD*4.0)
	check(timid._flee>0.0 and timid._provoked==0.0,"a loud near miss startles passive wildlife without making it hostile")
	timid._flee=0.0
	box(StaticBody3D.new(),by_timid-Vector3(.59,0,0),Vector3(.12,2.6,4.0),1)
	for i in 3:
		await physics_frame
	habitat.report_projectile_pass(by_timid+Vector3.BACK*2.0,by_timid+Vector3.FORWARD*2.0)
	check(timid._flee==0.0,"a solid wall blocks the near-miss cue")
	if failures==0:
		print("CRACKSHOT WILDLIFE COMBAT PASS: shots and blast hit fauna, guard-only boundaries don't block projectiles")
	quit(0 if failures==0 else 1)
