extends SceneTree
## Real PhysicsServer contacts on a flat training pad.
const Rider := preload("res://scripts/player.gd")
const BikeArt := preload("res://scripts/motorcycle_presentation.gd")
var failures := 0

class Blocker extends StaticBody3D:
	var enabled := true
	var health := 50.0
	var wall_hits := 0
	func take_damage(amount: float) -> void:
		health -= amount
		enabled = health > 0.0
	func motorcycle_breach(_at: Vector3, _direction: Vector3, _height: float) -> bool:
		wall_hits += 1
		return true

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("MOTORCYCLE REVERSE FAIL: ",label)

func _block(at: Vector3, size: Vector3, target := false) -> Blocker:
	var body := Blocker.new()
	var fit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	fit.shape = box
	body.add_child(fit)
	body.position = at
	if target:
		body.collision_layer = 2
		body.add_to_group(&"arena_enemy")
		body.add_to_group(&"arena_breach")
	root.add_child(body)
	return body

func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame

func _signed_speed(rider: Rider) -> float:
	return rider.velocity.dot(-rider.global_basis.z)

func _wheel_step(bike: BikeArt, rider: Rider) -> Vector2:
	var angles := Vector2(bike._front_angle,bike._back_angle)
	bike.update_ride(1.0/60.0,rider.motorcycle_speed()/Rider.MOTORCYCLE_SPEED,0.0,0.0,false)
	return (Vector2(bike._front_angle,bike._back_angle)-angles+Vector2.ONE*PI).posmod(TAU)-Vector2.ONE*PI

func _run() -> void:
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	_block(Vector3(0,-0.5,0),Vector3(400,1,400))
	var rider := Rider.new()
	root.add_child(rider)
	rider.active = true
	await _ticks(5)
	rider._set_motorcycle_active(true)
	var bike := BikeArt.new()
	rider.add_child(bike)
	bike.set_mounted(true,false)
	Input.action_press(&"move_forward")
	await _ticks(50)
	_check(_signed_speed(rider)>10.0 and rider.position.z<-3.0,"W moves forward")
	var forward_wheels := _wheel_step(bike,rider)
	_check(forward_wheels.x>.1 and forward_wheels.y>.1,"the actual mounted wheels roll forward with the chassis")
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	await _ticks(1)
	_check(_signed_speed(rider)>0.0,"S brakes before direction changes")
	var braking_wheels := _wheel_step(bike,rider)
	_check(braking_wheels.x>0.0 and braking_wheels.y>0.0,"the backward input does not reverse the rolling wheels while braking")
	var stopped := false
	var reversed := false
	for tick in 135:
		await physics_frame
		var speed := _signed_speed(rider)
		stopped = stopped or absf(speed)<.001
		reversed = reversed or speed<-.10
		if speed<-.10:
			_check(stopped,"momentum crossed a complete stop before reverse")
			break
	_check(reversed,"continued S eventually reverses")
	var before := rider.position.z
	await _ticks(80)
	_check(rider.position.z>before+3.0 and absf(_signed_speed(rider)+Rider.MOTORCYCLE_REVERSE_SPEED)<.10,"reverse moves away at its slow speed cap")
	var reverse_wheels := _wheel_step(bike,rider)
	_check(reverse_wheels.x<-.04 and reverse_wheels.y<-.04,"both wheel rigs reverse only after the chassis actually moves backward")
	_check(float((bike.find_child("SpeedReadout",true,false) as Label3D).text)>0.0,"reverse keeps a positive speed readout")
	var yaw := rider.rotation.y
	Input.action_press(&"move_right")
	await _ticks(14)
	Input.action_release(&"move_right")
	_check(rider.rotation.y>yaw+.15,"rearward steering turns the frame the opposite way")
	Input.action_release(&"move_back")
	Input.action_press(&"move_forward")
	await _ticks(1)
	_check(_signed_speed(rider)<0.0,"W brakes reverse momentum first")
	stopped = false
	for tick in 65:
		await physics_frame
		var speed := _signed_speed(rider)
		stopped = stopped or absf(speed)<.001
		if speed>.10:
			_check(stopped,"W reaches zero before driving forward")
			break
	_check(_signed_speed(rider)>.10,"held W drives forward after a stop")
	Input.action_release(&"move_forward")
	rider.relocate_player(Vector3(30,0,0))
	rider.rotation.y = 0.0
	await _ticks(6)
	rider._set_motorcycle_active(true)
	var obstacle := _block(Vector3(30,1,2.8),Vector3(1.5,2,1),true)
	Input.action_press(&"move_back")
	await _ticks(115)
	Input.action_release(&"move_back")
	_check(rider.position.z>1.2 and rider.position.z<2.5,"a solid target blocks the back of the bike")
	_check(obstacle.health==50.0 and obstacle.wall_hits==0,"backing into a target cannot kill or breach")
	# An intentional fast brake-and-steer input keeps some lateral motion;
	# resuming ordinary throttle should then bring the bike back in line.
	rider.relocate_player(Vector3(-22,0,0))
	rider.rotation.y = 0.0
	await _ticks(6)
	rider._set_motorcycle_active(true)
	rider.velocity = Vector3(0,0,-53.0)
	Input.action_press(&"move_back")
	Input.action_press(&"move_right")
	await _ticks(16)
	_check(absf(rider.velocity.dot(rider.global_basis.x))>3.0 and _signed_speed(rider)>0.0 and _signed_speed(rider)<53.0,
		"deliberate fast brake and steer causes a real lateral drift while slowing")
	Input.action_release(&"move_back")
	Input.action_release(&"move_right")
	Input.action_press(&"move_forward")
	await _ticks(22)
	Input.action_release(&"move_forward")
	_check(absf(rider.velocity.dot(rider.global_basis.x))<.15 and rider.motorcycle_active and rider.is_on_floor(),
		"normal throttle straightens the bike without dismounting or losing footing")
	if failures==0:
		print("CRACKSHOT MOTORCYCLE REVERSE PASS: braking through zero, cap, steering, forward recovery, and solid rear impacts")
	quit(1 if failures else 0)
