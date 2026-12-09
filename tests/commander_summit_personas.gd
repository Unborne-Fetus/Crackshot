extends SceneTree

const BOSS := preload("res://scripts/commander.gd")
const ARENA := preload("res://scripts/commander_arena.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,reason: String) -> void:
	if not ok:
		failures += 1
		printerr("SUMMIT PERSONA FAIL: ",reason)

func _bounds(node: Node3D,anchor: Node3D) -> AABB:
	var result := AABB()
	var initialized := false
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree():
			continue
		var projected := (anchor.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb()
		result = result.merge(projected) if initialized else projected
		initialized = true
	return result

func _run() -> void:
	var env := WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#313a4a")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#d5deee")
	env.environment.ambient_light_energy=.83
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,42,0)
	sun.light_energy=1.27
	root.add_child(sun)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current=true
	camera.fov=44.
	var expected := {
		2:["EbonyKeywayTower","KeywayColumn","EbonySlidingApron",2],
		3:["DriftingSpurCrosswind","CrosswindVane","CrosswindTaperGreave",2],
		5:["PrismFurnaceCrucible","CrucibleFacet","FurnaceClinkerSkirt",6],
		7:["PaperVolcanoFoldedFolio","PaperFold","FolioFoldGreave",3],
		8:["GlassCrescentOrrery","CrescentOptic","OrrerySuspensionApron",7],
		9:["CrimsonMetronomeLyre","LyreFork","LyreWeightedGreave",2],
		10:["LastHorizonSurveyArch","SurveyArchPier","SurveySplitGreave",2],
	}
	var silhouettes := {}
	for profile: int in expected:
		var row: Array = expected[profile]
		var room := ARENA.new()
		root.add_child(room)
		room.build(String(BOSS.PROFILES[profile][0]),BOSS.PROFILES[profile][2],true,profile,true)
		var boss := BOSS.new()
		boss.position=ARENA.BOSS
		boss.rotation.y=PI
		boss.configure_commander(profile)
		room.add_child(boss)
		boss.set_arena_combat(room.global_position.y,room.global_position)
		boss.set_physics_process(false)
		await physics_frame
		await physics_frame
		var form := boss.find_child(row[0],true,false) as Node3D
		_check(form!=null and form.get_parent()==boss._finisher_torso,"new geometry mounts to the existing animated torso")
		if form==null:
			room.free()
			continue
		var shapes := form.find_children(String(row[1])+"*","Node3D",false,false)
		_check(shapes.size()==int(row[3]),"actual repeated elements have the right count")
		_check(form.find_children("*","CollisionObject3D",true,false).is_empty(),"new shells add no bodies or targets")
		var helmet := boss._head.get_node_or_null("CommanderCrown") as Node3D
		_check(helmet!=null and _bounds(helmet,boss._head).size.x>.20,"custom crown contains true fitted geometry")
		for pivot: Node3D in [boss.leg_left,boss.leg_right]:
			var lower := pivot.get_node_or_null("PersonaLowerShell") as Node3D
			_check(lower!=null and _bounds(lower,pivot).size.y>.36,"both cosmetic lower panels stay on gait pivots")
		var old := form.global_transform
		boss._finisher_torso.rotate_y(.2)
		_check(not form.global_transform.is_equal_approx(old),"custom geometry follows the normal torso transform")
		boss._finisher_torso.rotate_y(-.2)
		var contour := _bounds(form,boss._finisher_torso)
		silhouettes[profile]=contour.size
		if profile==3:
			_check(contour.size.x>1.10 and contour.get_center().x<-.18 and contour.size.y<.90,
				"Drifting Spur has a low, oversized left sweep instead of a crown or arch")
			_check(form.find_children("*","MeshInstance3D",true,false).size()<=10,
				"crosswind mesh stages remain batched within a small render budget")
		elif profile==7:
			_check(contour.size.x>.85 and contour.size.z>.53,
				"folded folio reads wide and deep")
		elif profile==9:
			_check(contour.size.y>contour.size.x and absf(contour.get_center().x)<.04,
				"the twin lyre forks form a high centered silhouette")
		elif profile==8:
			_check(contour.get_center().x<-.12,"crescent silhouette is weighted conspicuously to one side")
		elif profile==10:
			_check(absf(contour.get_center().x)<.05 and contour.size.x>.82,"survey arch spans the centered shell")
		var head := boss._head_collision.global_position
		var hit := room.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(head+Vector3.RIGHT*2.,head,2))
		_check(hit.get("collider")==boss and boss.is_head_hit(int(hit.get("shape",-1))),"ordinary elevated collider is unchanged")
		if not OS.get_environment("CRACKSHOT_PERSONA_CAPTURE").is_empty() and DisplayServer.get_name()!="headless":
			for angle in 2:
				camera.position=boss.global_position+[Vector3(2.2,2.3,5.9),Vector3(-4.4,2.8,-4.0)][angle]
				camera.look_at(boss.global_position+Vector3.UP*1.75)
				for i in 5: await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(OS.get_environment("CRACKSHOT_PERSONA_CAPTURE")+"/persona-%d-%d.png"%[profile,angle])
		room.free()
	_check(silhouettes.has(2) and silhouettes.has(5) and silhouettes[2].y>silhouettes[5].y*1.15
		and silhouettes[5].z>silhouettes[2].z*1.22,"tall open keyway differs from broad deep crucible in actual mesh bounds")
	if failures==0:
		print("CRACKSHOT SUMMIT PERSONA PASS: seven distinct animated rooftop forms and stable collision")
	quit(1 if failures else 0)
