extends SceneTree

const Guns = preload("res://scripts/arsenal.gd")
const Prop = preload("res://scripts/arena_prop.gd")
const Guard = preload("res://scripts/enemy.gd")
var fails := 0
var actor: CharacterBody3D
var cam: Camera3D
var guns

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		fails += 1
		printerr("BREACH COMBAT FAIL: ",label)

func ticks(n: int) -> void:
	for _i in n:
		await physics_frame

func panel(at: Vector3, thick: float = 0.19) -> StaticBody3D:
	var wall := Prop.new()
	wall.position = at
	root.add_child(wall)
	wall.setup(Vector3(2.7,1.8,thick),StandardMaterial3D.new(),Color.WHITE,true,46.0)
	return wall

func hard(at: Vector3,extent: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.position = at
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = extent
	shape.shape = slab
	wall.add_child(shape)
	root.add_child(wall)
	return wall

func guard(x: float) -> CharacterBody3D:
	var unit := Guard.new()
	unit.position = Vector3(x,0.02,-6.0)
	unit.max_health = 600.0
	unit.notice_radius = 0.0
	root.add_child(unit)
	unit.active = false
	return unit

func _run() -> void:
	hard(Vector3(10,-0.5,-4),Vector3(50,1,40))
	actor = CharacterBody3D.new()
	root.add_child(actor)
	cam = Camera3D.new()
	actor.add_child(cam)
	cam.position.y = 1.0
	guns = Guns.new()
	root.add_child(guns)
	guns.setup(actor,cam)
	var punched := panel(Vector3(0,1.05,-1.5))
	var normal_medium := panel(Vector3(-5,1.05,-1.5))
	var soft := panel(Vector3(4,1.0,-3.0))
	var victim := guard(4.0)
	var wall := hard(Vector3(8,1.0,-3.0),Vector3(2.7,2.0,0.19))
	var safe := guard(8.0)
	var thick := panel(Vector3(12,1.0,-3.0),0.8)
	var safe_thick := guard(12.0)
	var stacked_a := panel(Vector3(16,1.0,-3.0))
	var stacked_b := panel(Vector3(16,1.0,-3.6))
	var safe_stacked := guard(16.0)
	await ticks(3)
	check(guns.melee_attack() and punched.broken_cell_count>1,"normal F fallback opens a local breach without a nearby enemy")
	normal_medium.damage_at(80.0,Vector3(-5,1.0,-1.405),0.40,1)
	check(punched.broken_cell_count==normal_medium.broken_cell_count and punched.broken_cell_count<12,"punch uses exactly the ordinary medium fracture tier")
	check(not guns._try_melee_breach(),"breach swing has its own short lockout")
	var ray_y: float = victim._head_collision.global_position.y
	guns._damage_ray(Vector3(4,ray_y,0),Vector3.FORWARD,20.0,100.0,2,Color.WHITE,-1.0,1.0,2,{},3)
	check(is_equal_approx(victim.health,535.0) and victim.enabled and soft.broken_cell_count>0,"rifle passes through one soft panel with reduced damage and no clean-headshot bonus")
	ray_y = safe._head_collision.global_position.y
	guns._damage_ray(Vector3(8,ray_y,0),Vector3.FORWARD,20.0,100.0,2,Color.WHITE,-1.0,1.0,2,{},3)
	check(safe.health==600.0,"same thickness ordinary structural wall is hard cover")
	ray_y = safe_thick._head_collision.global_position.y
	guns._damage_ray(Vector3(12,ray_y,0),Vector3.FORWARD,20.0,100.0,2,Color.WHITE,-1.0,1.0,2,{},3)
	check(safe_thick.health==600.0,"too-thick soft panel stops this shot")
	ray_y = safe_stacked._head_collision.global_position.y
	guns._damage_ray(Vector3(16,ray_y,0),Vector3.FORWARD,20.0,100.0,3,Color.WHITE,-1.0,1.0,2,{},3)
	check(safe_stacked.health==600.0,"a second soft panel stops even a multi-hit rifle round")
	for node in [soft,wall,thick,stacked_a,stacked_b]:
		check(is_instance_valid(node),"defensive cover remains an actual scene body")
	if fails==0:
		print("CRACKSHOT BREACH COMBAT PASS: physical punch tier, soft cover attenuation, hard/thick/stacked cover")
	quit(0 if fails==0 else 1)
