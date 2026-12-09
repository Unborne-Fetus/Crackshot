extends SceneTree

const Fauna := preload("res://scripts/basin_fauna_actor.gd")
const Terrain := preload("res://scripts/open_world.gd")
var failures := 0

class Fixture extends CharacterBody3D:
	var active := true
	var health := 100.0
	var hits := 0
	var is_crouched := false
	func take_damage(amount: float) -> void:
		hits += 1
		health -= amount

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT FAUNA ACTION FAIL: ",label)

func _shape(at: Vector3,size: Vector3) -> CollisionShape3D:
	var fit := CollisionShape3D.new()
	fit.position = at
	var box := BoxShape3D.new()
	box.size = size
	fit.shape = box
	return fit

func _run() -> void:
	var ground := StaticBody3D.new()
	ground.add_child(_shape(Vector3(0,-.5,0),Vector3(100,1,100)))
	root.add_child(ground)
	var target := Fixture.new()
	target.position = Vector3(0,.03,-1.7)
	target.add_child(_shape(Vector3(0,.90,0),Vector3(.55,1.80,.55)))
	root.add_child(target)
	var bird := Fauna.new()
	bird.configure(Fauna.CINDER_KESTREL,Vector3(0,.03,0),target)
	root.add_child(bird)
	bird.react_to_disturbance(target.global_position,true)
	var first_hit_frame := -1
	var start_windup := -1
	var gather := 0.0
	var dive := 0.0
	var after := 0.0
	for i in 62:
		await physics_frame
		if start_windup<0 and bird.behavior_state==Fauna.State.WINDUP:
			start_windup = i
		if first_hit_frame<0 and target.hits>0:
			first_hit_frame = i
		gather = maxf(gather,bird._kestrel_strike_pose.x)
		dive = minf(dive,bird._kestrel_strike_pose.x)
		if first_hit_frame>=0 and i==first_hit_frame+2:
			after = bird._kestrel_strike_pose.x
	_check(start_windup>=0 and first_hit_frame-start_windup in [32,33,34] and target.hits==1
		and is_equal_approx(target.health,92.0),"real provoked Kestrel follows its original attack timer and damage")
	_check(gather>.078 and dive<-.17 and after<-.10 and absf(bird._kestrel_strike_pose.x)<.012,
		"actual windup gathers, dives and recovers without snapping back on the hit")
	bird.free()

	target.active = false
	target.position = Vector3(12,.03,-20)
	var dredger := Fauna.new()
	dredger.configure(Fauna.RUST_DREDGER,Vector3(12,.03,0),target)
	root.add_child(dredger)
	for i in 35:
		await physics_frame
	var walking_y: float = dredger._rig.position.y
	var walk_leg := dredger._skeleton.get_bone_pose_rotation(4)
	_check(dredger.behavior_state==Fauna.State.ROAM and dredger._dredger_run_mix<.04 and dredger._moving_mix>.65,
		"unprovoked Rust Dredger is really moving but remains in its heavy walk")
	target.position = dredger.position + Vector3(0,0,-11)
	target.active = true
	dredger._sense_at = 0.0
	for i in 65:
		await physics_frame
	var run_leg := dredger._skeleton.get_bone_pose_rotation(4)
	_check(dredger.behavior_state==Fauna.State.CHASE and dredger._dredger_run_mix>.9
		and walking_y-dredger._rig.position.y>.045 and not walk_leg.is_equal_approx(run_leg),
		"real pursuit crouches the torso and switches the actual leg pose")
	var slow_peak := 0
	var fast_peak := 0
	for i in 80:
		var slow := 0
		var fast := 0
		for leg in 6:
			var w := Fauna._dredger_step(leg,float(i)/80.0,0.0)
			var r := Fauna._dredger_step(leg,float(i)/80.0,1.0)
			slow += int(w.x>w.y)
			fast += int(r.x>r.y)
		slow_peak = maxi(slow_peak,slow)
		fast_peak = maxi(fast_peak,fast)
	_check(slow_peak==2 and fast_peak==3,"walk and charge use different foot support schedules")
	await _check_grounded_tells()
	await _check_landing_load()
	ground.free()
	target.free()
	dredger.free()
	await _check_dredger_habitats()
	if failures==0:
		print("CRACKSHOT FAUNA ACTION PASS: real airborne and grounded tells, crawl release, weighted ground contact and native habitat footwork")
	quit(1 if failures else 0)

func _check_grounded_tells() -> void:
	var profiles := {}
	# A low roller, a heavy shell, a narrow crawler and a high-stalking
	# defensive animal exercise distinct real combat timings and visibly
	# different body motion without changing the underlying hit.
	for kind: int in [4,Fauna.RUST_DREDGER,16,3]:
		var target := Fixture.new()
		root.add_child(target)
		target.position = Vector3(-12,.03,-1.58)
		target.add_child(_shape(Vector3(0,.9,0),Vector3(.55,1.80,.55)))
		var animal := Fauna.new()
		animal.configure(kind,Vector3(-12,.03,0),target)
		root.add_child(animal)
		animal.react_to_disturbance(target.position,true)
		var begin := -1
		var contact := -1
		var load := 0.0
		var drive := 0.0
		var follow := 0.0
		var discontinuity := 0.0
		var old := 0.0
		var pitch := 0.0
		for i in 71:
			await physics_frame
			if begin<0 and animal.behavior_state==Fauna.State.WINDUP:
				begin=i
			if contact<0 and target.hits>0:
				contact=i
			var moved: float = animal._rig.position.z
			load=maxf(load,moved)
			drive=maxf(drive,-moved)
			pitch=maxf(pitch,absf(animal._rig.rotation.x))
			discontinuity=maxf(discontinuity,absf(moved-old))
			old=moved
			if contact>=0 and i==contact+2:
				follow=-moved
		var expected_ticks := [32,33,34] if kind==3 else [24,25,26]
		_check(begin>=0 and contact-begin in expected_ticks and target.hits==1
			and is_equal_approx(target.health,92.0 if kind==3 else 88.0),
			"%s retains its live strike frame and amount (%d/%d)"%[animal.species_name,begin,contact])
		_check(load>.039 and drive>.070 and follow>.051 and discontinuity<.066
			and absf(float(animal._rig.position.z))<.012,
			"%s loads and follows through without a frame snap (%.3f %.3f %.3f %.3f)"%
			[animal.species_name,load,drive,follow,discontinuity])
		profiles[Vector2(drive,pitch).snapped(Vector2.ONE*.020)]=true
		animal.free()
		target.free()
	_check(profiles.size()==4,"the four live species do not share one generic pose")

func _check_landing_load() -> void:
	var animal := Fauna.new()
	animal.configure(Fauna.RUST_DREDGER,Vector3(-20,.03,0),null)
	root.add_child(animal)
	animal._roam_at=999.0
	for i in 24:
		await physics_frame
	animal.position.y+=2.1
	var first_touch := -1
	var peak := 0.0
	var settled_load := 0.0
	for i in 100:
		await physics_frame
		if first_touch<0 and i>1 and animal.is_on_floor():
			first_touch=i
		settled_load=float(animal.get(&"_ground_landing")) if &"_ground_landing" in animal else 0.0
		if first_touch<0 and i>1:
			_check(settled_load<.005,"shell stays unloaded before actual floor contact")
		peak=maxf(peak,settled_load)
	_check(first_touch in range(20,40) and peak>.65 and settled_load<.005
		and animal.is_on_floor() and absf(animal.position.y-.03)<.045,
		"drop loads the visual shell only on real contact and settles on the unchanged collider: %d %.3f"%[first_touch,peak])
	animal.free()

func _depth(a: CharacterBody3D,p:Vector3) -> float:
	var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.2,p-Vector3.UP*2,1)
	q.exclude=[a.get_rid()]
	var hit:=a.get_world_3d().direct_space_state.intersect_ray(q)
	return p.y-Vector3(hit.position).y if hit.has("position") else INF

func _check_dredger_habitats() -> void:
	var world:=Terrain.new()
	world.defer_initialization=true
	root.add_child(world)
	world.initialize()
	world.set_process(false)
	world.set_physics_process(false)
	# Two locations selected by the production wildlife spawn planner.
	for row in [[Vector2i(19,1),Vector2(-2594.923,162.796)],[Vector2i(29,1),Vector2(-1281.448,230.948)]]:
		await _route(world,row[0],row[1])
	world.queue_free()

func _route(world:Node3D,key:Vector2i,p:Vector2) -> void:
	world._ensure_chunk(key)
	world._set_collision(key,true)
	var at:Vector3=world._world(p,world._rendered_height(p))
	var target:=Fixture.new()
	var hit:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.75,1.8,.75)
	hit.position.y=.9
	hit.shape=shape
	target.add_child(hit)
	root.add_child(target)
	target.position=at+Vector3(100,0,100)
	var a:=Fauna.new()
	a.configure(Fauna.RUST_DREDGER,at+Vector3.UP*.18,target)
	root.add_child(a)
	a._roam_at=999.
	var body:=a._rig.get_node("Body") as MeshInstance3D
	var points:PackedVector3Array=body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var broad:=PackedVector3Array()
	for anchor:Vector3 in [Vector3(.62,.16,-1.11),Vector3(-.62,.16,-1.11),Vector3(.62,.16,1.11),Vector3(-.62,.16,1.11),Vector3(1.,.18,0.),Vector3(-1.,.18,0.)]:
		var best:=Vector3.INF
		for pt in points:
			if pt.distance_squared_to(anchor)<best.distance_squared_to(anchor):
				best=pt
		broad.append(best)
	# Actual actor physics: rest, uphill roam, reverse, chase, settle.
	for m:int in 5:
		var dir: Vector3 = [Vector3.ZERO,Vector3.RIGHT,Vector3(-1,0,.5),Vector3.RIGHT,Vector3.ZERO][m]
		var goal:=at+dir*12.
		goal.y=world._rendered_height(world._map(goal))
		a._roam_target=goal
		a._provoked=16. if m==3 else 0.
		target.position=Vector3(goal.x,goal.y+.01,goal.z) if m==3 else at+Vector3(100,0,100)
		if m==4:
			a._roam_target=a.position
		var worst_shell:=INF
		var first_contact:=INF
		var worst_float:=-INF
		var num_ground:=0
		var modes:Dictionary={}
		var normals:Dictionary={}
		var speed:=0.0
		var last:=a._rig.basis.get_rotation_quaternion()
		var turn:=0.0
		for i in 100:
			await physics_frame
			var pose:=a._rig.basis.get_rotation_quaternion()
			turn=maxf(turn,last.angle_to(pose))
			last=pose
			if not a.is_on_floor() or i%2!=0:
				continue
			num_ground+=1
			var shell:=INF
			for q in broad:
				shell=minf(shell,_depth(a,body.global_transform*q))
			if m==0 and i<20:
				first_contact=minf(first_contact,shell)
			else:
				worst_shell=minf(worst_shell,shell)
			var leg_min:=INF
			for j in a._leg_chains.size():
				var c:Array=a._leg_chains[j]
				var tip:=a._skeleton.get_bone_global_pose(j*2+1)*(Vector3(c[2])-Vector3(c[1]))
				leg_min=minf(leg_min,_depth(a,a._rig.global_transform*tip))
			if is_finite(leg_min):worst_float=maxf(worst_float,leg_min)
			modes[a.behavior_state]=true
			normals[a.get_floor_normal().snapped(Vector3.ONE*.01)]=true
			speed=maxf(speed,Vector2(a.get_real_velocity().x,a.get_real_velocity().z).length())
		_check(num_ground>=40 and is_finite(worst_shell) and worst_shell>-.055,
			"native habitat shell stays out of the ground at %s phase %d: %.3fm"%[key,m,worst_shell])
		if m==0:
			_check(is_finite(first_contact) and first_contact>-.10,"initial slope contact blends without a large dip")
		_check(is_finite(worst_float) and worst_float<.15 and turn<.19,
			"pose retains planted toes and continuous movement at %s phase %d"%[key,m])
		if m==0:
			_check(speed<.01 and modes.has(Fauna.State.ROAM),"habitat rest remains stationary")
		elif m in [1,2]:
			_check(speed>1.65 and speed<2.15 and normals.size()>=2,"habitual walk crosses real changes in grade")
		elif m==3:
			_check(speed>3.0 and modes.has(Fauna.State.CHASE),"native test exercises a real pursuit")
		else:
			_check(Vector2(a.get_real_velocity().x,a.get_real_velocity().z).length()<.08,
				"removing a pursuit target still settles to a stop")
	a.queue_free()
	target.queue_free()
	await physics_frame
