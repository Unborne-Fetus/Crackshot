extends SceneTree

const Basin := preload("res://scripts/open_world.gd")
const Awareness := preload("res://scripts/combat_awareness.gd")
const ORIGIN := Vector3(-2.05,13.92,-6283.97)
var failures := 0

class Target extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false
	var impacts: Array[int] = []
	var damage: Array[float] = []
	func take_damage_from(amount: float,_source: Vector3) -> void:
		impacts.append(Engine.get_physics_frames())
		damage.append(amount)

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("FRONTIER SMALL SKIRMISH FAIL: ",label)

func _duel(world: Basin,count: int,legacy: bool) -> Dictionary:
	var target := Target.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = .33
	var hit_box := CollisionShape3D.new()
	hit_box.shape=capsule
	hit_box.position.y=.9
	target.position = ORIGIN
	target.add_to_group(&"player")
	target.add_child(hit_box)
	root.add_child(target)
	var guards: Array[CharacterBody3D] = []
	for i in count:
		var at := ORIGIN+Vector3(float(i)*5.0-float(count-1)*2.5,.04,18.5)
		var guard := world._spawn_guard(world,20001,i,world._map(at),Vector2.ZERO,guards,ORIGIN.y)
		guard.rotation.y = 0.0
		guard.active = true
		if legacy:
			guard.small_skirmish_pressure = false
	var started := Engine.get_physics_frames()
	var max_tells := 0
	for frame in 645:
		await physics_frame
		var shows := 0
		for guard in guards:
			shows += int(guard.warning>0.0)
		max_tells=maxi(max_tells,shows)
	var result := {"times":[],"damage":target.damage.duplicate(),"tells":max_tells}
	for frame: int in target.impacts:
		result.times.append(frame-started)
	for guard in guards:
		guard.active = false
		guard.queue_free()
	target.queue_free()
	await physics_frame
	return result

func _run() -> void:
	var world := Basin.new()
	world.defer_initialization = true
	root.add_child(world)
	var floor := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var plane := BoxShape3D.new()
	plane.size = Vector3(90,1,90)
	collider.shape = plane
	floor.position = ORIGIN-Vector3.UP*.5
	floor.add_child(collider)
	root.add_child(floor)
	for n in [1,2,4]:
		var old := await _duel(world,n,true)
		var current := await _duel(world,n,false)
		print("FRONTIER SMALL SKIRMISH ",n," legacy=",old," revised=",current)
		_expect(old.times.size()>=3 and current.times.size()>=3 and absi(current.times[0]-old.times[0])<=1,"first impact timing stays within one physics tick")
		_expect(current.tells<=Awareness.MAX_FIRE_TELLS,"no more simultaneous warning lanes")
		if n==1:
			_expect(current.times.size()>old.times.size(),"solo delivers more sustained pressure in the same window")
		elif n==2:
			_expect(current.times[2]<old.times[2],"pair completes its initial limited volley sooner")
		else:
			_expect(current.times==old.times and current.damage==old.damage,"large group fire schedule and damage are unchanged")
		for index in range(1,current.times.size()):
			_expect(current.times[index]-current.times[index-1]>=ceili(Awareness.FIRE_SPACING_SECONDS*60.0),
				"successive hits preserve shared spacing")
		if n>1:
			_expect(current.times.size()>=4 and current.times[3]-current.times[2]>=ceili(Awareness.FIRE_WAVE_BREAK*60.0),
				"two or more attackers still give the full recovery break")
	if failures==0:
		print("CRACKSHOT FRONTIER SMALL SKIRMISH PASS: live exposed solo/pair cadence, unchanged gank and first tells")
	quit(int(failures>0))
