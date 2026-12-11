extends SceneTree

const RESIDUE := preload("res://scripts/combat_residue.gd")
const ARSENAL := preload("res://scripts/arsenal.gd")

class Fixture extends Node3D:
	var health := 8.0
	var species := 0
	func take_damage(amount: float) -> void:
		health = maxf(0.0,health-amount)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var level := Node3D.new()
	root.add_child(level)
	var effects := RESIDUE.new()
	level.add_child(effects)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(16,.18,16)
	shape.shape = box
	floor.position.y=-.09
	floor.add_child(shape)
	level.add_child(floor)
	var robot := Fixture.new()
	robot.add_to_group("arena_enemy")
	level.add_child(robot)
	var animal := Fixture.new()
	animal.add_to_group("basin_fauna")
	level.add_child(animal)
	var other := Fixture.new()
	other.species=5
	other.add_to_group("basin_fauna")
	level.add_child(other)
	var training := Fixture.new()
	level.add_child(training)
	var a := ARSENAL.new()
	level.add_child(a)
	a.set_process(false)
	a.set_physics_process(false)
	a._combat_residue=effects
	for i in 4:
		await physics_frame
	assert(RESIDUE.color_for(animal)==RESIDUE.ORGANIC_RED)
	assert(RESIDUE.color_for(robot)!=RESIDUE.color_for(animal) and RESIDUE.color_for(other)!=RESIDUE.color_for(animal))
	var at := Vector3(0,.8,0)
	a._damage_player_target(training,9,at)
	assert(effects._bursts.is_empty(),"stationary range targets do not emit residue")
	a._damage_player_target(animal,1,at)
	assert(animal.health==7 and effects._bursts.size()==1 and effects._pools.is_empty())
	assert(effects._bursts[0].amount==17 and effects._bursts[0].one_shot)
	a._damage_player_target(animal,1,at)
	assert(animal.health==6 and effects._bursts.size()==1,"simultaneous small impacts share one burst")
	a._damage_player_target(animal,9,at)
	assert(animal.health==0 and effects._bursts.size()==2 and effects._pools.size()==1)
	var pool: MeshInstance3D = effects._pools[0]
	var mat: StandardMaterial3D = pool.material_override
	assert(mat.albedo_color.r>mat.albedo_color.g and mat.roughness<.3 and mat.clearcoat_enabled)
	assert(is_equal_approx(pool.global_position.y,.013) and is_equal_approx(pool.global_basis.y.dot(Vector3.UP),1))
	assert(is_equal_approx(pool.scale.x,RESIDUE.POOL_START),"larger patch reads on the first frame")
	effects._physics_process(RESIDUE.POOL_GROW_SECONDS)
	assert(pool.scale.x>=2.1,"the flat pool footprint spreads substantially")
	effects._physics_process(28.0)
	assert(pool.visible and is_equal_approx(pool.scale.x,RESIDUE.POOL_FULL),"aftermath is still full-size beyond the old timeout")
	a._damage_player_target(animal,9,at)
	assert(effects._pools.size()==1,"already-defeated actors cannot create another pool")
	for i in 40:
		effects._spawn_burst(at,Vector3.RIGHT,RESIDUE.OIL,false)
		effects._add_pool(Vector3(i,0,0),Vector3.UP,RESIDUE.OIL)
	assert(effects._bursts.size()==RESIDUE.MAX_SPRAYS and effects._pools.size()==RESIDUE.MAX_POOLS)
	effects._physics_process(RESIDUE.POOL_SECONDS+.02)
	assert(effects._pools.is_empty(),"residue expires and is never persisted")
	effects.clear()
	assert(effects._bursts.is_empty())
	level.queue_free()
	await process_frame
	print("CRACKSHOT COMBAT RESIDUE PASS: contextual flecks, distinct palettes, grounded gloss, and bounded effects")
	quit()
