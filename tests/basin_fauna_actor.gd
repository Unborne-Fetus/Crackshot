extends SceneTree
const Fauna = preload("res://scripts/basin_fauna_actor.gd")
const Foley = preload("res://scripts/field_audio.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
var failures := 0
var deaths := 0

class Actor extends CharacterBody3D:
	var active := true
	var health := 1000.0
	var is_crouched := false
	var hits := 0
	var damage_source := Vector3.INF
	func take_damage_from(amount: float, origin: Vector3) -> void:
		damage_source = origin
		take_damage(amount)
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

func check_gait(animal: Node3D,limbs: int) -> void:
	var rig: Node3D = animal._rig
	var skeleton: Skeleton3D = animal._skeleton
	var leg_mesh: MeshInstance3D = animal._limbs[0]
	expect(skeleton.get_bone_count()==limbs*2 and leg_mesh.skin.get_bind_count()==limbs*2
		and leg_mesh.get_node(leg_mesh.skeleton)==skeleton, "each hip and knee drives one skinned mesh, not many draw calls")
	var arrays := leg_mesh.mesh.surface_get_arrays(0)
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	expect(Array(weights).any(func(w: float) -> bool: return w>.40 and w<.57),"joint seam has blended weights rather than a split")
	var raised := PackedFloat32Array()
	raised.resize(limbs)
	var asymmetry := 0.0
	var contact_error := 0.0
	var lower_twist := 0.0
	var low_roll := 1.0
	var high_roll := -1.0
	var source_phase: float = animal._phase
	for frame in 160:
		animal._update_rig(1.0/60.0,2.3)
		low_roll = minf(low_roll,rig.rotation.z)
		high_roll = maxf(high_roll,rig.rotation.z)
		var heights := []
		for j in limbs:
			var chain: Array = animal._leg_chains[j]
			var tip := rig.transform * (skeleton.get_bone_global_pose(j*2+1) * (Vector3(chain[2])-Vector3(chain[1])))
			var delta_y := tip.y-Vector3(chain[2]).y
			heights.append(delta_y)
			raised[j]=maxf(raised[j],delta_y)
			contact_error=maxf(contact_error,-delta_y)
			lower_twist=maxf(lower_twist,absf(skeleton.get_bone_pose_rotation(j*2+1).get_angle()))
		asymmetry=maxf(asymmetry,absf(float(heights[0])-float(heights[1])))
	expect(asymmetry>.13 and contact_error<.072 and lower_twist>.18,
		"feet have alternating swing and a planted lower envelope with genuine knee bend %f %f %f"%[asymmetry,contact_error,lower_twist])
	for lift: float in raised:
		expect(lift>.17,"every individual foot lifts clearly during a stride")
	expect(high_roll-low_roll>.075,"walking transfers visible mass side to side")
	var eventual: float = animal._stride_phase
	for frame in 140:
		animal._update_rig(1.0/60.0,0.0)
	expect(animal._moving_mix<.005 and is_equal_approx(eventual,animal._stride_phase) and animal._phase>source_phase,
		"stopping a body blends to breathing idle without walking in place")

func check_ember_follow_through(animal: Node3D) -> void:
	var rig: Node3D = animal._rig
	var was_state: int = animal.behavior_state
	var was_windup: float = animal._windup
	var was: Vector3 = animal.position
	var step := 1.0/120.0
	animal.behavior_state = Fauna.State.WINDUP
	# Follow the actual visual windup, including its last zero-timer tick.
	for i in 52:
		animal._windup = maxf(0.0,.42-float(i)*step)
		animal._update_rig(step,0.0)
	var peak := rig.position.z
	var peak_pitch := rig.rotation.x
	animal.behavior_state = Fauna.State.CHASE
	animal._update_rig(step,0.0)
	var frame_delta := absf(rig.position.z-peak)
	var pitch_delta := absf(rig.rotation.x-peak_pitch)
	expect(peak < -.24 and frame_delta<.021 and pitch_delta<.029,
		"Emberback retains a strong lunge then releases smoothly, %.3f m and %.3f rad change"%[frame_delta,pitch_delta])
	for i in 50:
		animal._update_rig(step,0.0)
	expect(absf(rig.position.z)<.002 and animal.position.is_equal_approx(was),
		"follow-through settles fully and never moves the collision body")
	animal.behavior_state=was_state
	animal._windup=was_windup

func check_ember_stride_under_noisy_travel(animal: Node3D) -> void:
	var rig: Node3D = animal._rig
	var skeleton: Skeleton3D = animal._skeleton
	animal.behavior_state=Fauna.State.ROAM
	for i in 35:
		animal._update_rig(1.0/120.0,4.1)
	var peak := 0.0
	for frame in 240:
		var before := PackedVector3Array()
		for i in animal._leg_chains.size():
			before.append(_toe(animal,rig,skeleton,i))
		animal._update_rig(1.0/120.0,5.8 if frame%2==0 else 2.2)
		for i in animal._leg_chains.size():
			peak = maxf(peak,_toe(animal,rig,skeleton,i).distance_to(before[i]))
	expect(peak<.17,"terrain speed impulses must not snap an Emberback toe %.3f m in a single 120 Hz pose"%peak)

func _toe(animal: Node3D, rig: Node3D, skeleton: Skeleton3D, i: int) -> Vector3:
	var chain: Array = animal._leg_chains[i]
	return rig.transform*(skeleton.get_bone_global_pose(i*2+1)*(Vector3(chain[2])-Vector3(chain[1])))

func check_wings(animal: Node3D) -> void:
	var minimum := 2.0
	var maximum := -2.0
	var glided := false
	var flapped := false
	for frame in 420:
		animal._update_rig(1.0/60.0,5.6)
		var rotation: float = animal._limbs[0].rotation.z
		minimum=minf(minimum,rotation)
		maximum=maxf(maximum,rotation)
		glided = glided or animal._glide>.85
		flapped = flapped or animal._glide<.15
	expect(maximum-minimum>1.15 and glided and flapped and animal._rig.position.y>.31,
		"Lumawing alternates obvious wingbeats and glides above its collider")

func check_stationary_idle_clock() -> void:
	var animal := spawn(7,Vector3(-180,.08,-130),null)
	animal._roam_at = 60.0
	await frames(35)
	var phase: float = animal._phase
	var origin: Vector3 = animal.global_position
	var stride: float = animal._stride_phase
	expect(animal.is_processing() and animal.is_on_floor(),"stationary wildlife presents its idle on the render clock")
	for frame in 8:
		await process_frame
	expect(animal._phase>phase and origin.is_equal_approx(animal.global_position) and is_equal_approx(stride,animal._stride_phase),
		"render idle advances breathing without walking or moving the collision body")
	animal.set_habitat_paused(true)
	phase = animal._phase
	await frames(6)
	expect(not animal.is_processing() and phase==animal._phase,"habitat pause freezes the render clock")
	animal.set_habitat_paused(false)
	await frames(4)
	expect(animal.is_processing() and animal._phase>phase,"unpausing restores the idle clock")
	animal.react_to_disturbance(animal.global_position+Vector3.RIGHT*2.0,false)
	await frames(3)
	expect(not animal.is_processing(),"alert animation retains its existing physics clock")
	animal.set_simulating(false)
	await frames(3)
	expect(not animal.is_processing(),"disabled simulation cannot idle in the distance")
	animal.free()

# Run with Compatibility and --fixed-fps 120 to witness the original 60 Hz
# duplicate-pose bug on actual frames, not just in a manual clock test.
func check_desktop_idle_render() -> void:
	block(Vector3(0,-.5,0),Vector3(60,1,60))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#304354")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#d7ecfb")
	env.environment.ambient_light_energy = .51
	root.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-43.,-26.,0.)
	root.add_child(light)
	var eye := Camera3D.new()
	eye.position = Vector3(3.3,1.5,-2.8)
	eye.fov = 37.0
	root.add_child(eye)
	eye.look_at(Vector3(0.,.58,0.))
	eye.current = true
	var animal := spawn(7,Vector3.ZERO,null)
	animal._roam_at = 60.0
	await frames(35)
	var origin: Vector3 = animal.global_position
	var retained: Transform3D = animal._rig.transform
	var before := root.get_texture().get_image().get_data()
	var held := 0
	var repeated := 0
	var travel := 0.0
	for i in 96:
		await RenderingServer.frame_post_draw
		var sample: Transform3D = animal._rig.transform
		travel += retained.origin.distance_to(sample.origin)
		held += int(sample.is_equal_approx(retained))
		retained = sample
		var pixels := root.get_texture().get_image().get_data()
		repeated += int(pixels==before)
		before = pixels
	print("BASIN IDLE RENDER: 96 draws, ",held," frozen poses, ",repeated," duplicate frames; ",travel," m authored excursion")
	expect(animal.is_on_floor() and origin.is_equal_approx(animal.global_position),"native idle does not move the physics body")
	expect(held<=2 and repeated<=6 and travel>.04 and travel<.10,"display-rate idle remains continuous over two frames per physics tick")

func check_grazer_foley() -> void:
	Foley.allow_headless_preview = true
	var deck := block(Vector3(300,7.5,0),Vector3(28,1,24))
	deck.name = "TerrainGrazerTest"
	var listener := Actor.new()
	listener.position = Vector3(300,8,5)
	root.add_child(listener)
	var grazer := spawn(18,Vector3(300,8.12,0),listener)
	var shelter := grazer.get_parent()
	grazer._roam_at=100.0
	grazer._roam_target=Vector3(308,8,0)
	var heard: Dictionary = {}
	for tick in 113:
		await physics_frame
		for voice in get_nodes_in_group(&"basin_grazer_foley"):
			if voice.get_parent()!=grazer:
				continue
			expect(voice.bus==&"SFX" and voice.max_distance==14.0 and voice.unit_size==2.5
				and voice.stream==Foley.sample(&"grit") and voice.volume_db<=-25.0,
				"native grazer emits a quiet bounded grit cue through SFX")
			expect(grazer.is_on_floor() and absf(voice.global_position.y-8.0)<.18,
				"first footfall voice originates beside the grounded hoof")
			heard[voice.get_instance_id()]=true
	expect(heard.size()>=2 and grazer.global_position.x>302.0,
		"multiple hoof contacts follow real grazer motion")
	listener.position = Vector3(300,8,64)
	grazer._roam_target=Vector3(297,8,0)
	await frames(60)
	expect(get_node_count_in_group(&"basin_grazer_foley")==0,
		"out-of-range listener receives no lingering grazer voices")
	listener.position = Vector3(300,8,5)
	grazer._roam_target=grazer.global_position
	await frames(55)
	expect(get_node_count_in_group(&"basin_grazer_foley")==0,
		"a settled grazer stays silent even with a nearby listener")
	var screen := block(Vector3(300,9.5,3.55),Vector3(27,3,.30))
	var behind_start: Vector3 = grazer.global_position
	grazer._roam_target=Vector3(312,8,0)
	var screened_voices := 0
	for quiet_tick in 85:
		await physics_frame
		screened_voices += get_node_count_in_group(&"basin_grazer_foley")
	expect(grazer.global_position.distance_to(behind_start)>.60 and screened_voices==0,
		"solid cover silences hoof contacts while the grazer continues walking")
	screen.queue_free()
	await physics_frame
	grazer._roam_target=Vector3(303,8,0)
	var recovered := false
	for open_tick in 85:
		await physics_frame
		if get_node_count_in_group(&"basin_grazer_foley")>0:
			recovered=true
	expect(recovered,"hoof contacts return when the path to the listener is clear")
	var sail := spawn(6,Vector3(300,8.12,2),listener)
	var tortoise := spawn(15,Vector3(300,8.12,-2),listener)
	for animal: CharacterBody3D in [grazer,sail,tortoise]:
		animal._roam_at=100.0
		animal._roam_target=Vector3(310,8,animal.global_position.z)
	var pitches: Dictionary = {}
	var peak := 0
	for tick in 170:
		await physics_frame
		var voices := get_nodes_in_group(&"basin_grazer_foley")
		peak=maxi(peak,voices.size())
		for voice in voices:
			pitches[voice.get_parent().species]=voice.pitch_scale
	expect(peak<=2 and pitches.size()==3 and float(pitches.get(15,1.0))<float(pitches.get(6,0.0))
		and float(pitches.get(6,1.0))<float(pitches.get(18,0.0)),
		"three species are distinguishable without exceeding the two-voice herd cap")
	print("BASIN GRAZER FOLEY: %d distinct initial contacts, %d species, %d concurrent voices"%[heard.size(),pitches.size(),peak])
	sail.get_parent().queue_free()
	tortoise.get_parent().queue_free()
	shelter.queue_free()
	listener.queue_free()
	deck.queue_free()
	Foley.allow_headless_preview = false
	await process_frame

func check_wing_foley() -> void:
	Foley.allow_headless_preview = true
	var floor_panel := block(Vector3(420,7.5,0),Vector3(34,1,28))
	var listener := Actor.new()
	listener.position = Vector3(420,8,8.5)
	root.add_child(listener)
	var heard: Dictionary = {}
	var heard_species: Array[int] = []
	var followed_species: Array[int] = []
	for kind: int in [2,12,10]:
		var animal := spawn(kind,Vector3(420,8.10,0),listener)
		animal._roam_at=100.0
		animal._roam_target=Vector3(427,8,0)
		var first_voice := false
		for i in 102:
			await physics_frame
			var wing_voices := get_nodes_in_group(&"basin_wing_foley")
			expect(wing_voices.size()<=1,"wing rustles share one incidental voice")
			for voice: AudioStreamPlayer3D in wing_voices:
				if voice.get_parent()!=animal:
					continue
				var id := voice.get_instance_id()
				if heard.has(id):
					var first: Array = heard[id]
					var traveled: Vector3 = animal.global_position-first[0]
					if traveled.length()>.075 and not followed_species.has(kind):
						var source_travel: Vector3 = voice.global_position-first[1]
						expect(source_travel.distance_to(traveled)<.06,
							"wing sound moves with the body after the downstroke, not its old world position")
						followed_species.append(kind)
					continue
				heard[id]=[animal.global_position,voice.global_position]
				first_voice = true
				var phase := fposmod(float(animal._wing_phase),TAU)
				expect(phase>=PI and phase<PI+(.47 if kind==10 else .26) and animal._glide<.58,
					"an audible stroke is locked to the moving outer wings, not a separate timer")
				expect(voice.bus==&"SFX" and voice.max_distance==12.0 and is_equal_approx(voice.unit_size,2.3 if kind==10 else 3.3)
					and voice.stream==Foley.sample(&"wing_rustle") and voice.volume_db<=-25.0 and voice.global_position.distance_to(animal._rig.global_position)<.23,
					"the quiet source is localized to the actual animal")
				if kind==10:
					expect(voice.volume_db<=-32.0 and voice.pitch_scale>1.25,"Lantern Moth has a lighter flutter than larger flyers")
		if first_voice:
			heard_species.append(kind)
		expect(first_voice,"a nearby moving winged species produces an audible stroke: %d"%kind)
		animal._roam_target=animal.global_position
		await frames(80)
		expect(get_node_count_in_group(&"basin_wing_foley")==0,"stationary wing poses do not repeatedly emit")
		var behind_wall := block(Vector3(420,10,4.25),Vector3(32,6,.5))
		animal._roam_target=Vector3(416,8,0)
		var moved_from: Vector3 = animal.global_position
		for quiet_tick in 60:
			await physics_frame
			expect(get_node_count_in_group(&"basin_wing_foley")==0,"solid cover screens a moving wing source")
		expect(animal.global_position.distance_to(moved_from)>.5,"occluded species still moves")
		behind_wall.queue_free()
		listener.position.z=35.0
		animal._roam_target=Vector3(426,8,0)
		await frames(60)
		expect(get_node_count_in_group(&"basin_wing_foley")==0,"no stroke is created beyond hearing range")
		animal.get_parent().queue_free()
		listener.position.z=8.5
		await process_frame
	expect(followed_species.size()==3,"all three flyers travel while a wing sound is still playing")
	print("BASIN WING FOLLOW: tracked moving audio sources on species %s"%[followed_species])
	print("BASIN WING FOLEY: %d distinct phase-locked strokes; observed species %s"%[heard.size(),heard_species])
	listener.queue_free()
	floor_panel.queue_free()
	Foley.allow_headless_preview = false
	await process_frame

func _run() -> void:
	if "--idle-render" in OS.get_cmdline_user_args():
		if DisplayServer.get_name()=="headless":
			printerr("BASIN IDLE RENDER requires a native desktop renderer")
			quit(1)
			return
		await check_desktop_idle_render()
		quit(1 if failures else 0)
		return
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
	var belly_vertices: PackedVector3Array = ember_body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var belly_count := 0
	for vertex: Vector3 in belly_vertices:
		if vertex.y<.50 and absf(vertex.x)<.39 and vertex.z>-.16 and vertex.z<.86:
			belly_count+=1
	expect(belly_count>80,"ventral abdomen has individually sculpted plate and rib geometry")
	var grazer_body_arrays := grazer_body.mesh.surface_get_arrays(0)
	var grazer_solid := grazer.get_child(0) as CollisionShape3D
	expect(grazer_body_arrays[Mesh.ARRAY_INDEX].size()<=6200 and grazer_solid.shape is CapsuleShape3D
		and is_equal_approx(grazer_solid.shape.height,Fauna.HEIGHTS[Fauna.DEFENSIVE])
		and is_equal_approx(grazer_solid.shape.radius,Fauna.RADII[Fauna.DEFENSIVE]),
		"Glasshorn's new face fits a smaller body budget without changing its movement hull")
	expect(ember_body.mesh.get_aabb().size.z>1.9 and grazer_body.mesh.get_aabb().size.z>2.5 and wing_body.mesh.get_aabb().size.x<.55,"sculpted bodies read as a lanky arachnid, heavy grazer and narrow flying insect")
	for mesh in [ember_body,grazer_body,wing_body]:
		expect(mesh.material_override is ShaderMaterial and mesh.mesh.get_surface_count()==1 and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"all bodies use one textured adaptive-detail surface and one grounding shadow")
		var arrays: Array = mesh.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		expect(vertices.size()*2<indices.size() and normals.size()==vertices.size(),
			"sculpts reuse continuous normals and pigment at ring edges instead of per-face stripes")
		var referenced := PackedByteArray()
		referenced.resize(vertices.size())
		var valid_indices := true
		for idx: int in indices:
			if idx<0 or idx>=vertices.size():
				valid_indices = false
			else:
				referenced[idx] = 1
		expect(valid_indices and referenced.count(0)==0,"every body vertex participates in the rendered surface")
		var valid := true
		for n: Vector3 in normals:
			valid = valid and n.is_finite() and n.length_squared()>0.98
		expect(valid,"capped lofts resolve finite unit shading normals")
	for animal: CharacterBody3D in [ember,grazer,wing]:
		var faces := 0
		for component in animal.get_node("FaunaSilhouette").get_children():
			if component is MeshInstance3D:
				faces += component.mesh.get_faces().size() / 3
		expect(faces>1000 and faces<4350,"articulated sculpt stays within its capped triangle budget")
	check_ember_follow_through(ember)
	check_ember_stride_under_noisy_travel(ember)
	check_gait(ember,8)
	check_gait(grazer,4)
	check_wings(wing)
	await frames(3)
	var snout: Vector3 = grazer.to_global(Vector3(0,.67,-.96))
	var right: Vector3 = grazer.global_basis.x
	var muzzle := PhysicsRayQueryParameters3D.create(snout+right*3.0,snout-right*3.0,2)
	expect(grazer.get_world_3d().direct_space_state.intersect_ray(muzzle).get("collider")==grazer,"projecting grazer face has a real hit shape outside the movement core")
	await frames(98)
	expect(ember.behavior_state!=Fauna.State.CHASE and ember.behavior_state!=Fauna.State.WINDUP and actor.hits==0,"terrain occludes the territorial animal")
	blocker.queue_free()
	var advanced := false
	var matching_stride := false
	var start: Vector3 = ember.global_position
	var last_phase: float = ember._stride_phase
	for i in 125:
		await physics_frame
		var moved := ember.global_position.distance_to(start)>.32
		advanced = advanced or moved
		matching_stride = matching_stride or (moved and ember._moving_mix>.77 and not is_equal_approx(last_phase,ember._stride_phase))
		last_phase = ember._stride_phase
	expect(advanced and matching_stride,"actual movement through physics advances the visible gait")
	expect(actor.hits>0 and actor.damage_source.is_finite(),"real Emberback attack reports its damage origin")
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
	# The ledge encounter has its own nearby listener. Remove it before
	# enabling the shared audio bus for the dedicated, single-listener fixture.
	edge.get_parent().queue_free()
	await process_frame
	await check_stationary_idle_clock()
	await check_grazer_foley()
	await check_wing_foley()
	if failures==0:
		print("CRACKSHOT FAUNA ACTOR PASS: three distinct silhouettes, hostile LOS, defensive provocation, passive flight, and safe footing")
	quit(1 if failures else 0)
