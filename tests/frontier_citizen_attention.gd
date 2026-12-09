extends SceneTree

const Frontier := preload("res://scripts/friendly_frontier.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FRONTIER CITIZEN ATTENTION FAIL: ", message)

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _run() -> void:
	var plaza := Node3D.new()
	root.add_child(plaza)
	Frontier.new()._citizen(plaza,Vector3.ZERO,"Test caretaker",Color.AQUA,Color("#122753"),"Good morning.")
	var citizen := plaza.get_child(0) as Node3D
	var visor: MeshInstance3D
	var feet: Array[MeshInstance3D] = []
	for part in citizen.find_children("*","MeshInstance3D",true,false):
		if part.mesh is BoxMesh and part.mesh.size.is_equal_approx(Vector3(.26,.063,.06)):
			visor = part
		if part.mesh is CapsuleMesh and is_equal_approx(part.global_position.y,.43):
			feet.append(part)
	_check(visor != null and feet.size()==2, "production resident, visor and two planted legs load")
	if visor == null or feet.size() != 2:
		quit(1)
		return
	var boots := [feet[0].global_transform,feet[1].global_transform]
	var heading := visor.global_basis.z
	var observer := Node3D.new()
	observer.position = Vector3(9,0,7)
	observer.add_to_group(&"player")
	root.add_child(observer)
	await _frames(12)
	_check(heading.angle_to(visor.global_basis.z)<.003,"distant observer does not move the resident")
	var peak_step := 0.0
	var previous := visor.global_basis.z
	observer.position = Vector3(1.9,.0,2.45)
	for i in 34:
		await process_frame
		peak_step = maxf(peak_step,previous.angle_to(visor.global_basis.z))
		previous = visor.global_basis.z
	var engaged := heading.angle_to(visor.global_basis.z)
	_check(previous.x>.45 and engaged>.48 and engaged<.78,"nearby guest receives a visible, bounded helmet turn")
	observer.position = Vector3(-1.9,.0,2.45)
	for i in 46:
		await process_frame
		peak_step = maxf(peak_step,previous.angle_to(visor.global_basis.z))
		previous = visor.global_basis.z
	_check(previous.x < -.45,"head follows an observer crossing the plaza without rotating the body")
	observer.position = Vector3(0,0,-2.40)
	await _frames(65)
	_check(heading.angle_to(visor.global_basis.z)<.016,"guest behind the resident cannot force a reverse yaw wrap")
	observer.position = Vector3(1.9,.0,2.45)
	await _frames(32)
	observer.queue_free()
	await _frames(65)
	_check(heading.angle_to(visor.global_basis.z)<.017,"head returns to rest when the observer unloads")
	_check(peak_step < .22 and feet[0].global_transform.is_equal_approx(boots[0]) and feet[1].global_transform.is_equal_approx(boots[1]),"easing and the original planted feet are preserved")
	_check(citizen.transform.is_equal_approx(Transform3D.IDENTITY) and citizen.has_meta(&"frontier_dialogue") and citizen.is_in_group(&"friendly_frontier_citizen") and not citizen.is_in_group(&"arena_enemy"),"the same stationary non-hostile dialogue object remains")
	print("FRONTIER HELMET MEASUREMENTS: near turn %.1f°, peak frame %.1f°, departure %.2f°" % [rad_to_deg(engaged),rad_to_deg(peak_step),rad_to_deg(heading.angle_to(visor.global_basis.z))])
	if failures == 0:
		print("FRONTIER CITIZEN ATTENTION PASS: genuine resident rig approaches, tracks a crossing guest, releases, and retains pinned boots")
	quit(int(failures > 0))
