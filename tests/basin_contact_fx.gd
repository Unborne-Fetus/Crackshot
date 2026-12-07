extends SceneTree

const Contact := preload("res://scripts/basin_contact_fx.gd")
const Fauna := preload("res://scripts/basin_fauna_actor.gd")
const Guard := preload("res://scripts/enemy.gd")
const Commander := preload("res://scripts/commander.gd")
const Player := preload("res://scripts/player.gd")
const Prop := preload("res://scripts/arena_prop.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		printerr("BASIN CONTACT FX FAIL: ",note)

func effect_for(actor: Node3D) -> Array[Node]:
	var out: Array[Node] = []
	for effect in get_nodes_in_group(Contact.GROUP):
		if int(effect.get_meta(Contact.OWNER_KEY,0))==actor.get_instance_id():
			out.append(effect)
	return out

func _run() -> void:
	var land := StaticBody3D.new()
	land.position = Vector3(0,-.3,0)
	var slab := BoxShape3D.new()
	slab.size = Vector3(100,.6,100)
	var collider := CollisionShape3D.new()
	collider.shape = slab
	land.add_child(collider)
	root.add_child(land)
	var enclave := Node3D.new()
	root.add_child(enclave)
	var player := Player.new()
	player.position = Vector3(0,.02,18)
	enclave.add_child(player)
	player.set_physics_process(false)
	var animal := Fauna.new()
	animal.configure(0,Vector3(0,.02,-3),player)
	enclave.add_child(animal)
	animal.set_simulating(false)
	var remnant := Guard.new()
	remnant.exterior_creature = true
	remnant.position = Vector3(0,.02,-8)
	enclave.add_child(remnant)
	remnant.active = false
	var boss := Commander.new()
	boss.configure_commander(0)
	boss.position = Vector3(0,.02,-14)
	enclave.add_child(boss)
	boss.active = false
	var mannequin := Guard.new()
	mannequin.position = Vector3(0,.02,3)
	enclave.add_child(mannequin)
	mannequin.active = false
	var scenery := Prop.new()
	scenery.position = Vector3(0,1.25,8)
	enclave.add_child(scenery)
	scenery.setup(Vector3(.7,.7,.07),StandardMaterial3D.new(),Color.WHITE,false,100.0)
	await physics_frame
	await physics_frame
	player.take_damage(10.0)
	mannequin.take_damage(10.0)
	scenery.take_damage(10.0)
	check(get_node_count_in_group(Contact.GROUP)==0,"player damage, practice hardware and scenery never emit the effect")
	check(player.health<100.0 and mannequin.health<mannequin.max_health and scenery.health<scenery.capacity,
		"excluded targets still encountered actual damage paths")
	animal.take_damage(10.0)
	animal.take_damage(11.0)
	check(animal.health==animal.max_health-21.0 and effect_for(animal).size()==1,"surviving wildlife damage emits exactly one rate-limited effect without changing damage")
	remnant.take_damage(10.0)
	boss.take_damage(10.0)
	check(effect_for(remnant).size()==1 and effect_for(boss).size()==1,"Remnants and commanders use the real inherited damage hook")
	var wildlife_fx := effect_for(animal)
	if wildlife_fx.size()!=1:
		quit(1)
		return
	var impact = wildlife_fx[0]
	var spray := impact.get_node_or_null("ContactSpray") as MultiMeshInstance3D
	var pool := impact.get_node_or_null("ContactPool") as MeshInstance3D
	check(is_instance_valid(spray) and is_instance_valid(pool),"surviving wildlife receives both geometric droplets and a ground mark")
	if not is_instance_valid(spray) or not is_instance_valid(pool):
		quit(1)
		return
	check((impact as Node3D).global_position.is_equal_approx(animal.aim_point()) and spray.multimesh.instance_count==Contact.DROPLETS,
		"spray begins on character, with a bounded number of instanced droplets")
	check(absf(pool.global_position.y-.013)<.002 and pool.get_parent().find_children("*","CollisionShape3D").is_empty(),
		"pool is projected onto a real floor without adding any collision")
	var small := pool.scale.x
	impact._process(.5)
	check(pool.scale.x>small*2.0 and float((pool.material_override as ShaderMaterial).get_shader_parameter(&"opacity"))>.7,
		"pool grows in and holds distinct from fast spray")
	animal.take_damage(1_000.0)
	check(not animal.enabled and effect_for(animal).size()==2 and bool(effect_for(animal)[1]._fatal),
		"defeat always emits its fuller effect even on the same frame as a surviving hit")
	animal.hide()
	check((effect_for(animal)[1] as Node3D).is_visible_in_tree(),"the stain stays on the floor after the actor disappears")
	remnant.reset_enemy()
	check(effect_for(remnant).is_empty(),"encounter reset clears its old marks immediately")
	var over_edge := Vector3(200.0,4.0,200.0)
	Contact.hit(boss,over_edge,true,1.0)
	var air: Node = effect_for(boss).back()
	check(air.get_node_or_null("ContactPool")==null,"a miss below the character never paints a floating mark")
	air._process(.7)
	check(air.is_queued_for_deletion(),"unsupported spray expires immediately after its visual beat")
	for i in Contact.MAX_EFFECTS*4:
		Contact.hit(boss,boss.aim_point(),true,1.0)
	check(get_node_count_in_group(Contact.GROUP)==Contact.MAX_EFFECTS,"crowded damage caps retained effects and sheds oldest")
	for effect in get_nodes_in_group(Contact.GROUP):
		effect._process(Contact.POOL_LIFE+1.0)
	check(get_node_count_in_group(Contact.GROUP)==0,"decay clears all active effects without accumulating stale visuals")
	await process_frame
	await process_frame
	if failures==0:
		print("CRACKSHOT BASIN CONTACT FX PASS: real wildlife, Remnant and commander damage; no player or scenery marks; projection, fade and cap")
	quit(int(failures>0))
