extends SceneTree
const Models = preload("res://scripts/arsenal_models.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
const Player = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("HAND SILHOUETTE FAIL: ",label)

func fingerprints(hand: Node3D,dir: float,label: String) -> void:
	var padded := hand.get_node("PaddedGlove")
	var palm := padded.get_node("PaddedPalm") as MeshInstance3D
	var box := palm.mesh.get_aabb()
	check(box.size.x>.076 and box.size.x<.099 and box.size.y<.067,"adult palm proportions: "+label)
	var surface := palm.mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var indexed: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	check(normals.size()>60 and indexed.size()>200,"curved padded palm uses varied smooth normals: "+label)
	check(not palm.material_override.emission_enabled,"gloves don't use emissive geometry: "+label)
	var middle := padded.get_node("Finger1") as Node3D
	var pinky := padded.get_node("Finger3") as Node3D
	var thumb := padded.get_node("OpposedThumb") as Node3D
	var middle_mesh := middle.get_child(0) as MeshInstance3D
	var pinky_mesh := pinky.get_child(0) as MeshInstance3D
	var digits := Vector2((middle_mesh.mesh.get_aabb().size as Vector3).z,(pinky_mesh.mesh.get_aabb().size as Vector3).z)
	check(digits.x>digits.y+.007,"separate finger lengths, not four matching blocks: "+label)
	check(thumb.position.x*dir>0.0,"thumb opposes on the correct hand: "+label)
	check(padded.has_node("Finger0") and padded.has_node("Finger2"),"all four finger paths are present: "+label)

func _project_mesh(node: Node3D,camera: Camera3D,points: PackedVector2Array) -> void:
	if not node.is_visible_in_tree():
		return
	if node is MeshInstance3D and node.mesh!=null:
		for vertex: Vector3 in node.mesh.get_faces():
			points.append(camera.unproject_position(node.to_global(vertex)))
	for child in node.get_children():
		if child is Node3D:
			_project_mesh(child,camera,points)

func _frame(node: Node3D,camera: Camera3D) -> Rect2:
	var points := PackedVector2Array()
	_project_mesh(node,camera,points)
	if points.is_empty():
		return Rect2()
	var result := Rect2(points[0],Vector2.ZERO)
	for point: Vector2 in points:
		result = result.expand(point)
	return result

func _check_pistol_framing() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var armory := Arsenal.new()
	root.add_child(armory)
	armory.setup(actor,actor.camera)
	var args := OS.get_cmdline_user_args()
	check(armory._held_art_large_sidearm==args.has(Arsenal.HELD_ART_SIDEARM_ARG)
		and armory._held_art_large_sniper==args.has(Arsenal.HELD_ART_SNIPER_ARG),
		"both large art modes are independently opt-in through user arguments")
	armory._held_art_large_sidearm=false
	armory._held_art_large_sniper=false
	armory.set_physics_process(false)
	armory.set_process(false)
	armory.select_weapon(2)
	armory.tick_timers(.24)
	armory._process(.50)
	var view: Node3D = armory._view
	var rig: Dictionary = armory._viewmodel_rigs[2]
	var model: Node3D = rig.model
	var camera: Camera3D = actor.camera
	var current := view.position
	var slim := _frame(model,camera)
	view.position = Vector3(current.x,Arsenal.REST_POSE.y+.019,Arsenal.REST_POSE.z-.076)
	var prior := _frame(model,camera)
	view.position = current
	print("Pistol projected dimensions old=",prior.size," revised=",slim.size)
	check(slim.size.x<prior.size.x*.93 and slim.size.y<prior.size.y*.93,
		"hip pistol and attached hands occupy less of the frame than the old hold")
	check(slim.get_center().distance_to(prior.get_center())<prior.size.y*.10,
		"smaller hip view retains its vertical position at the new centered placement")
	check(rig.firing.visible and not rig.offhand.visible and rig.chassis.has_node("ColtNavyExterior"),
		"smaller framing preserves the fitted firing hand and one-hand sidearm stance")
	var baseline := Models.new().build(2,"Full-size display sidearm",Color.CORAL)
	armory._held_art.add_child(baseline.model)
	var artist: RefCounted = armory._model_artist
	for amount: float in [0.0,1.0]:
		artist.apply_pose(rig,0.0,false,0.0)
		artist.apply_form(rig,amount,0.0)
		artist.apply_pose(baseline,0.0,false,0.0)
		artist.apply_form(baseline,amount,0.0)
		var actual := _frame(rig.chassis,camera)
		var original := _frame(baseline.chassis,camera)
		var ratio := actual.size / original.size
		print("Sidearm screen-size ratio, dual=",amount>0.0,": ",ratio)
		check(ratio.x<(.98 if amount>0.0 else .93) and ratio.y<.93 and ratio.x>.78 and ratio.y>.77,
			"smaller chassis is still recognizable in each pistol form")
		check(rig.firing.basis.get_scale().is_equal_approx(Vector3.ONE)
			and rig.offhand.basis.get_scale().is_equal_approx(Vector3.ONE),
			"both gloves retain their authored pose scale under common draw framing")
		var muzzle: Vector3 = artist.apply_form(rig,amount,0.0)
		check(armory._held_art.to_global(muzzle).distance_to(_barrel_tip(rig.chassis))<.0001,
			"primary tracer starts on the compact Colt Navy bore")
		if amount>0.0:
			var off_ratio := _frame(rig.secondary,camera).size / _frame(baseline.secondary,camera).size
			print("Offhand screen-size ratio: ",off_ratio)
			check(off_ratio.x<.93 and off_ratio.y<.93 and off_ratio.x>.78 and off_ratio.y>.77,
				"second pistol has a compact outline without narrowing the natural dual stance")
			check(armory._held_art.to_global(artist.secondary_muzzle(rig)).distance_to(_barrel_tip(rig.secondary))<.0001,
				"offhand tracer starts on its own compact Colt Navy bore")
			check(rig.offhand.position.is_equal_approx(rig.secondary.transform*Vector3(rig.second_grip)),
				"offhand glove follows the deployed pistol")
	baseline.model.queue_free()
	artist.apply_pose(rig,.59,true,0.0)
	artist.apply_form(rig,0.0,0.0)
	var pose_feed := camera.unproject_position(rig.feed.global_position)
	var pose_glove := camera.unproject_position(rig.offhand.global_position)
	check(rig.offhand.is_visible_in_tree() and rig.feed.is_visible_in_tree()
		and pose_glove.y>pose_feed.y and absf(pose_glove.x-pose_feed.x)<camera.get_viewport().get_visible_rect().size.x*.20,
		"reload support glove rises below the exposed piece without covering its silhouette")

	artist.apply_pose(rig,0.0,false,0.0)
	artist.apply_form(rig,0.0,0.0)
	var source := camera.global_transform
	armory.aiming = true
	armory._process(.80)
	check(view.position.is_equal_approx(Vector3(.042,-.163,-.56))
		and camera.global_transform.is_equal_approx(source),
		"the role-specific hip adjustment does not move the real aim or aligned view")
	armory.aiming=false
	armory.select_weapon(3)
	armory.tick_timers(.24)
	armory._process(.65)
	var farline_hip: Vector3 = armory._hip_view_pose()
	check(absf(view.position.z-farline_hip.z-.025)<.002
		and absf(view.position.y-farline_hip.y+.014)<.002,
		"ordinary Farline prop and the fitted hands sit closer to the chest")
	armory.aiming=true
	armory._process(.65)
	check(view.position.is_equal_approx(Vector3(.042,-.080,-.58))
		and camera.global_transform.is_equal_approx(source),
		"Farline chest carry preserves the aligned sight and real camera")
	_check_global_width(armory,camera)
	_check_optional_size(armory,camera)
	var lease := SubViewport.new()
	lease.size = Vector2i(1280,720)
	root.add_child(lease)
	actor.reparent(lease)
	armory.reparent(lease)
	camera.make_current()
	for fixture: Vector2i in [Vector2i(1280,720),Vector2i(1600,680),Vector2i(600,900)]:
		lease.size = fixture
		for role: int in [2,3]:
			armory._held_art_large_sidearm = role==2
			armory._held_art_large_sniper = role==3
			armory.select_weapon(role)
			armory.tick_timers(.24)
			armory._process(.50)
			var projected := _frame(armory._viewmodel_rigs[role].chassis,camera)
			check(Rect2(Vector2.ZERO,Vector2(fixture)).grow(-1.0).encloses(projected),
				"enlarged role %d fits entire %s gameplay view"%[role,fixture])
	lease.queue_free()

func _check_global_width(armory: Node, camera: Camera3D) -> void:
	var holder: Node3D = armory._held_art
	var view: Node3D = armory._view
	var camera_pose := camera.global_transform
	var camera_fov := camera.fov
	var center_ray := camera.project_ray_normal(camera.get_viewport().get_visible_rect().get_center())
	for slot: int in range(4):
		armory.aiming = false
		armory.select_weapon(slot)
		armory.tick_timers(.24)
		armory._process(.50)
		check(holder.scale.is_equal_approx(Vector3(1.25,1.0,1.0)), "ordinary role %d uses 25 percent wider art"%slot)
		var rig: Dictionary = armory._viewmodel_rigs[slot]
		check(rig.model.get_parent()==holder and armory._barrel_end.get_parent()==holder,
			"existing prop, gloves and visual cue share the draw holder")
		var pose := view.transform
		# A centered, camera-aligned display makes the pixel ratio exact.
		# This does not modify the game's existing slot-specific composition.
		view.transform = Transform3D(Basis.IDENTITY, Vector3(0.0,-.15,-.60))
		var wide := _frame(rig.chassis,camera)
		holder.scale = Vector3.ONE
		var original := _frame(rig.chassis,camera)
		holder.scale = Vector3(1.25,1.0,1.0)
		check(original.size.x>0 and absf(wide.size.x-original.size.x*1.25)<.10
			and absf(wide.size.y-original.size.y)<.10,
			"role %d widens only the projected art, not its height"%slot)
		view.transform = pose
	check(camera.global_transform.is_equal_approx(camera_pose) and is_equal_approx(camera.fov,camera_fov)
		and camera.project_ray_normal(camera.get_viewport().get_visible_rect().get_center()).is_equal_approx(center_ray),
		"visual width never changes camera or center projection")



func _check_optional_size(armory: Node, camera: Camera3D) -> void:
	var holder: Node3D = armory._held_art
	var camera_pose := camera.global_transform
	var fov := camera.fov
	for sample:Vector2 in [Vector2(2,2.0),Vector2(3,1.75)]:
		var role := int(sample.x)
		armory.aiming=false
		armory.select_weapon(role)
		armory.tick_timers(.24)
		armory._process(.50)
		var default_scale := holder.scale
		var rig: Dictionary = armory._viewmodel_rigs[role]
		var ordinary := _frame(rig.chassis,camera)
		armory._held_art_large_sidearm=role==2
		armory._held_art_large_sniper=role==3
		armory._process(.01)
		check(holder.scale.y>1.0 and holder.scale.y<sample.y,"larger framing begins without a scale snap")
		armory._process(.50)
		check(holder.scale.is_equal_approx(default_scale*Vector3(sample.y,sample.y,1.0)),
			"opt-in role %d reaches precisely %s times the ordinary held-art scale"%[role,sample.y])
		var enlarged := _frame(rig.chassis,camera)
		print("Large held-art role ",role,": ordinary ",ordinary," preview ",enlarged)
		var screen := camera.get_viewport().get_visible_rect()
		var padding := minf(screen.size.x,screen.size.y)*.02
		check(screen.grow(-padding).encloses(enlarged),
			"role %d enlarged outline remains completely visible inside the viewport"%role)
		check(enlarged.size.x>ordinary.size.x
			and enlarged.get_area()>ordinary.intersection(screen).get_area(),
			"role %d fits more visible art than the ordinary crop"%role)
		armory.aiming=true
		armory._process(.50)
		check(holder.scale.is_equal_approx(default_scale) and holder.position.is_zero_approx(),
			"ordinary sight alignment immediately excludes optional artwork fitting")
		armory.aiming=false
		armory._aim_blend=0.0
		armory._update_held_art_framing(.50,role,true)
		check(holder.scale.is_equal_approx(default_scale) and holder.position.is_zero_approx(),
			"authored reload framing remains available")
		armory._held_art_large_sidearm=false
		armory._held_art_large_sniper=false
	check(camera.global_transform.is_equal_approx(camera_pose) and is_equal_approx(camera.fov,fov),
		"neither option modifies the ordinary camera transform or FOV")


# Measure the opening from the imported barrel vertices, independently of rig markers.
func _barrel_tip(assembly: Node3D) -> Vector3:
	var barrel := assembly.find_child("OctagonalBarrel",true,false) as MeshInstance3D
	if barrel==null:
		check(false,"imported Colt Navy barrel exists")
		return Vector3.INF
	var front := barrel.mesh.get_aabb().position.z
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for surface in barrel.mesh.get_surface_count():
		var vertices: PackedVector3Array = barrel.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			if absf(vertex.z-front)<.00001:
				lo = lo.min(vertex)
				hi = hi.max(vertex)
	return barrel.to_global((lo+hi)*.5)


func _run() -> void:
	var artist := Models.new()
	var stage := Node3D.new()
	root.add_child(stage)
	var shotgun := artist.build(0,"Visual Test Shotgun",Color.CORAL)
	root.add_child(shotgun.model)
	var pistol := artist.build(2,"Visual Test Pistol",Color.CORAL)
	root.add_child(pistol.model)
	fingerprints(shotgun.firing,-1,"shotgun trigger")
	fingerprints(shotgun.offhand,1,"shotgun foregrip")
	check(absf(shotgun.offhand.get_node("PaddedGlove").rotation.z)>.63,"foregrip palm cups the rail")
	var relaxed := shotgun.firing.get_node("PaddedGlove/Finger0").get_child(0) as MeshInstance3D
	var wrapped := shotgun.firing.get_node("PaddedGlove/Finger1").get_child(0) as MeshInstance3D
	check(wrapped.mesh.get_aabb().size.y>relaxed.mesh.get_aabb().size.y+.014,"trigger pose extends index and curls gripping fingers")
	var finisher := artist.build_field_glove(stage,"MeleeBrace",true,true)
	fingerprints(finisher.node,1,"finisher brace")
	check(finisher.fingers.size()==4 and finisher.fingers[0]==finisher.node.get_node("PaddedGlove/Finger0"),"curled finisher animations still steer loaded digits")
	artist.apply_form(pistol,1.0,0.0)
	check(pistol.offhand.visible and pistol.offhand_skin.visible and not pistol.offhand.get_node("PaddedGlove").visible,"paired stance shows the fitted left grip")
	fingerprints(pistol.offhand_skin,1,"offhand trigger")
	artist.apply_pose(pistol,0.0,false,0.0)
	artist.apply_form(pistol,0.0,0.0)
	check(not pistol.offhand.visible and not pistol.offhand_skin.visible,"paired expiry restores the one-hand ready stance")
	var sleeve := artist.build_suit_link(stage,"Forearm",true,false)
	var surface := sleeve.get_child(0) as MeshInstance3D
	var vertices: PackedVector3Array = surface.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(absf(vertices[0].x)>absf(vertices[vertices.size()-15].x)+.004,"sleeve narrows toward a fitted wrist")
	check(sleeve.get_child_count()==1,"forearm silhouette uses continuous cloth, not hard prongs")
	_check_pistol_framing()
	if failures==0:
		print("CRACKSHOT HAND SILHOUETTE PASS: rounded human palms, uneven digits, mirrored thumbs and tapered sleeves")
	quit(1 if failures else 0)
