extends SceneTree

const Guard := preload("res://scripts/enemy.gd")
class Target extends CharacterBody3D:
	var active := true
	var health := 100.0

func _initialize() -> void:
	call_deferred("_run")

func _box(at: Vector3,size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)
	root.add_child(body)

func _run() -> void:
	_box(Vector3(0,-.5,0),Vector3(55,1,55))
	# The narrow fork admits the old center ray, but not a .56 m agent.
	for side: float in [-1.0,1.0]:
		_box(Vector3(side*.29,1.5,-1.7),Vector3(.19,3,1.3))
	var observer := Target.new()
	observer.position=Vector3(0,0,105)
	observer.add_to_group(&"player")
	root.add_child(observer)
	var guard := Guard.new()
	guard.exterior_creature=true
	guard.position=Vector3(0,.05,0)
	root.add_child(guard)
	guard.active=true
	guard._roam_wait=12.0
	guard._roam_goal=Vector3(0,.05,-10)
	for n in 300:
		await physics_frame
		if guard.position.z<-3.2:
			break
	var cleared := guard.position.z<-3.2 and absf(guard.position.x)<3.0 and not guard.is_pursuing()
	print("CRACKSHOT REMNANT OBSTACLE ESCAPE ", "PASS" if cleared else "FAIL"," / actual wander feet=",guard.position)
	quit(int(not cleared))
