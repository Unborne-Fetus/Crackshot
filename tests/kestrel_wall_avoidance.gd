extends SceneTree
const Fauna := preload("res://scripts/basin_fauna_actor.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT KESTREL WALL FAIL: ",label)

func _right_tip(bird: CharacterBody3D) -> float:
	var wing: MeshInstance3D = bird._limbs[1]
	var far_x := -INF
	for p in wing.mesh.get_faces():
		far_x = maxf(far_x,absf((bird._rig.transform*wing.transform*p).x))
	return far_x

func _run() -> void:
	var wall := StaticBody3D.new()
	wall.position = Vector3(.77,.67,0)
	var box := BoxShape3D.new()
	box.size = Vector3(.28,2.0,12.0)
	var face := CollisionShape3D.new()
	face.shape = box
	wall.add_child(face)
	root.add_child(wall)
	var bird := Fauna.new()
	bird.configure(Fauna.CINDER_KESTREL,Vector3.ZERO,null)
	root.add_child(bird)
	bird.set_physics_process(false)
	await physics_frame
	await physics_frame
	var home := bird.transform
	var hull: Transform3D = bird.get_child(0).transform
	_check(bird.species_name=="CINDER KESTREL" and bird._limbs.size()==2,"red feathered bird uses two articulated wings")
	var flanks: Vector2 = bird._sample_kestrel_flanks()
	_check(flanks.x<.001 and flanks.y>.80,"real near cliff detects only the obstructed wing")
	var incoming := Vector3(1,0,-1).normalized()
	bird._kestrel_flanks = flanks
	var skirting: Vector3 = bird._kestrel_skirt_wall(incoming)
	_check(skirting.x<incoming.x-.14 and skirting.z<incoming.z
		and bird._kestrel_skirt_wall(-incoming).is_equal_approx(-incoming),
		"ambient approach favors the safe tangent and never bends already-safe headings")
	for tick in 30:
		bird._update_rig(1.0/60.0,0.0)
	bird._wing_phase = 0.0
	bird._update_rig(0.0,0.0)
	var tucked := _right_tip(bird)
	_check(bird._limbs[1].rotation.y<-.82 and absf(bird._limbs[0].rotation.y)<.10
		and bird._rig.rotation.z>.11,"near wing folds while the free wing and carapace bank")
	wall.position.x = 8.0
	await physics_frame
	await physics_frame
	bird._kestrel_flanks = bird._sample_kestrel_flanks()
	for tick in 45:
		bird._update_rig(1.0/60.0,0.0)
	bird._wing_phase = 0.0
	bird._update_rig(0.0,0.0)
	var spread := _right_tip(bird)
	_check(tucked<.64 and spread-tucked>.45 and bird._kestrel_fold.length()<.015,
		"wing tip envelope shrinks at the cliff then extends again after clearance")
	_check(home.is_equal_approx(bird.transform) and hull.is_equal_approx(bird.get_child(0).transform),
		"visual tuck doesn't resize or move combat collision")
	bird.free()
	wall.free()
	if failures==0:
		print("CRACKSHOT KESTREL WALL PASS: real side ray, safe ambient tangent, wing extent %.2f to %.2f m, unchanged collision" % [spread,tucked])
	quit(1 if failures else 0)
