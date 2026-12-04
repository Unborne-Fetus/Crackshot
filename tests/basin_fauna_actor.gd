extends SceneTree
const Fauna = preload("res://scripts/basin_fauna_actor.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
var failures := 0
var deaths := 0

class Actor extends CharacterBody3D:
	var active := true
	var health := 1000.0
	var is_crouched := false
	var hits := 0
	func take_damage(amount: float) -> void:
		health -= amount
		hits += 1

func _initialize() -> void:
	call_deferred("_run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func expect(value: bool,what: String) -> void:
	if not value:
		failures += 1
		printerr("CRACKSHOT FAUNA FAIL: ",what)

func block(at: Vector3,size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	body.add_child(hit)
	body.position = at
	root.add_child(body)
	return body

func spawn(kind: int,at: Vector3,actor: Node3D) -> CharacterBody3D:
	var tile := Node3D.new()
	tile.position = at+Vector3(20,3,-10)
	root.add_child(tile)
	var result := Fauna.new()
	result.configure(kind,at,actor)
	tile.add_child(result)
	return result

func _run() -> void:
	block(Vector3(0,-.5,0),Vector3(520,1,410))
	var actor := Actor.new()
	var fit := CollisionShape3D.new()
	var hull := CapsuleShape3D.new()
	hull.radius = .32
	hull.height = 1.8
	fit.shape = hull
	fit.position.y = .9
	actor.add_child(fit)
	actor.add_to_group(&"player")
	actor.position = Vector3(0,0,5.2)
	root.add_child(actor)
	var camera := Camera3D.new()
	actor.add_child(camera)
	var guns := Arsenal.new()
	root.add_child(guns)
	guns.setup(actor,camera)
	guns.active = false
	var blocker := block(Vector3(0,2.1,2.15),Vector3(28,4.2,.35))
	var ember := spawn(Fauna.TERRITORIAL,Vector3(0,.08,0),actor)
	var grazer := spawn(Fauna.DEFENSIVE,Vector3(80,.08,0),actor)
	var wing := spawn(Fauna.PASSIVE,Vector3(165,.08,0),actor)
	grazer.set_simulating(false)
	wing.set_simulating(false)
	# Behaviors use physical character bodies, including global placement in
	# streamed non-origin tiles, and share no enemy/target/finisher hooks.
	expect(ember.global_position.distance_to(Vector3(0,.08,0))<.001 and wing.global_position.distance_to(Vector3(165,.08,0))<.001,"configure places species in world-space, not the translated chunk")
	var mesh_sizes := {}
	for animal: CharacterBody3D in [ember,grazer,wing]:
		var rig := animal.get_node("FaunaSilhouette")
		var mesh := (rig.get_node("Body") as MeshInstance3D).mesh
		mesh_sizes[mesh.get_aabb().size] = true
		expect(animal.is_in_group(&"basin_fauna") and not animal.is_in_group(&"arena_enemy") and not animal.is_in_group(&"crackshot_target") and rig.get_child_count()<=6,"fauna is gun-damageable, low cost and not an enemy reward/lock")
	expect(mesh_sizes.size()==3,"all three species have distinct body silhouette geometry")
	var ember_body := ember.get_node("FaunaSilhouette/Body") as MeshInstance3D
	var grazer_body := grazer.get_node("FaunaSilhouette/Body") as MeshInstance3D
	var wing_body := wing.get_node("FaunaSilhouette/Body") as MeshInstance3D
	expect(ember_body.mesh.get_aabb().size.z>1.9 and grazer_body.mesh.get_aabb().size.z>2.5 and wing_body.mesh.get_aabb().size.x<.55,"sculpted bodies read as a lanky arachnid, heavy grazer and narrow flying insect")
	for mesh in [ember_body,grazer_body,wing_body]:
		expect(mesh.material_override is ShaderMaterial and mesh.mesh.get_surface_count()==1 and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"all bodies use one textured adaptive-detail surface and one grounding shadow")
		var arrays: Array = mesh.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		expect(vertices.size()*2<indices.size() and normals.size()==vertices.size(),
			"sculpts reuse continuous normals and pigment at ring edges instead of per-face stripes")
		var valid := true
		for n: Vector3 in normals:
			valid = valid and n.is_finite() and n.length_squared()>0.98
		expect(valid,"capped lofts resolve finite unit shading normals")
	for animal: CharacterBody3D in [ember,grazer,wing]:
		var faces := 0
		for component: MeshInstance3D in animal.get_node("FaunaSilhouette").get_children():
			faces += component.mesh.get_faces().size() / 3
		expect(faces>1000 and faces<4350,"articulated sculpt stays within its capped triangle budget")
	await frames(3)
	var snout: Vector3 = grazer.to_global(Vector3(0,.67,-.96))
	var right: Vector3 = grazer.global_basis.x
	var muzzle := PhysicsRayQueryParameters3D.create(snout+right*3.0,snout-right*3.0,2)
	expect(grazer.get_world_3d().direct_space_state.intersect_ray(muzzle).get("collider")==grazer,"projecting grazer face has a real hit shape outside the movement core")
	await frames(98)
	expect(ember.behavior_state!=Fauna.State.CHASE and ember.behavior_state!=Fauna.State.WINDUP and actor.hits==0,"terrain occludes the territorial animal")
	blocker.queue_free()
	await frames(125)
	expect(actor.hits>0,"Emberback approaches and attacks an exposed target through real physics")
	ember.set_simulating(false)
	actor.position = Vector3(80,0,2.1)
	var counter := actor.hits
	grazer.set_simulating(true)
	await frames(120)
	expect(actor.hits==counter and grazer.behavior_state!=Fauna.State.CHASE and grazer.behavior_state!=Fauna.State.WINDUP,"nearby unprovoked Glasshorn does not attack")
	var point: Vector3 = grazer.aim_point()
	guns._damage_ray(point+Vector3.RIGHT*5,Vector3.LEFT,5.5,7.0,1,Color.WHITE)
	expect(grazer.health<grazer.max_health and grazer._provoked>0.0,"a real weapon ray wounds and provokes the defensive species")
	await frames(115)
	expect(actor.hits>counter,"provoked defensive species fights back on clear sight")
	grazer.set_simulating(false)
	counter = actor.hits
	actor.position = Vector3(165,0,2.3)
	wing.set_simulating(true)
	var previous: Vector3 = wing.global_position
	await frames(85)
	expect(wing.global_position.distance_to(actor.global_position)>previous.distance_to(actor.global_position)+4.0 and actor.hits==counter,"a passive Lumawing flees proximity instead of attacking")
	actor.position = wing.global_position+Vector3(0,0,16)
	var trace: Vector3 = wing.aim_point()
	guns._damage_ray(trace+Vector3.RIGHT*5,Vector3.LEFT,5.5,6.0,1,Color.WHITE)
	expect(wing._flee>0.0 and wing.health<wing.max_health,"surviving passive wildlife flees additional damage")
	wing.defeated.connect(func(): deaths += 1)
	wing.take_damage(200.0)
	wing.take_damage(200.0)
	expect(deaths==1 and not wing.enabled and wing.collision_layer==0 and wing.behavior_state==Fauna.State.DOWN,"death signals exactly once and releases its hitbox")
	# This quarter of the fixture has no floor past z=240. Wildlife should
	# not step into the drop while fleeing toward the edge.
	block(Vector3(0,-.5,232),Vector3(22,1,16))
	actor.position = Vector3(0,0,233)
	var edge := spawn(Fauna.PASSIVE,Vector3(0,.08,237),actor)
	await frames(180)
	expect(edge.global_position.y>-.15 and edge.global_position.z<240.1,"floor probes steer a fleeing animal away from an actual ledge")
	if failures==0:
		print("CRACKSHOT FAUNA ACTOR PASS: three distinct silhouettes, hostile LOS, defensive provocation, passive flight, and safe footing")
	quit(1 if failures else 0)
