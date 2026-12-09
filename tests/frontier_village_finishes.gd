extends SceneTree
## Stream the actual village scenes and compare their new paint to the former
## uniform shell/panel/service mix, at the same camera and lighting.
const Arena := preload("res://scripts/arena.gd")
const Outpost := preload("res://scripts/frontier_outposts.gd")
const EXPECTED := {
	1: ["VESPER_HIVE",Color("#6a5879")],
	3: ["BRINE_VAULT",Color("#537972")],
	5: ["UMBER_HARVEST",Color("#8d704c")],
	11: ["CINDER_NEST",Color("#815044")],
	7: ["VERMILLION_CHAPEL",Color("#9d4d43")],
	34: ["TWIN_VESICLES",Color("#6a435e")],
}
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, why: String) -> void:
	if not ok:
		printerr("VILLAGE FINISH FAIL: ",why)
		failures += 1

func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	var graphical := DisplayServer.get_name()!="headless"
	var evidence := OS.get_environment("FRONTIER_VILLAGE_CAPTURES")
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_physics_process(false)
	level.set_outdoor_view(true)
	level.set_environment_motion_active(false)
	var world: Node3D = level.open_world
	var camera := Camera3D.new()
	camera.fov = 56.0
	camera.far = 800.0
	root.add_child(camera)
	camera.make_current()
	var shared_deck: Mesh
	var varied := 0
	for index: int in EXPECTED:
		var entry: Array = EXPECTED[index]
		var at: Vector2 = world.site_map(index)
		var cell: Vector2i = world._cell(at)
		world._ensure_chunk(cell)
		var tile: Node3D = world.chunks[cell]
		var place := tile.get_node_or_null(entry[0]) as Node3D
		_check(place!=null,"actual streamed village "+String(entry[0]))
		if place==null:
			continue
		var paint: Dictionary = {}
		for batch in place.get_children():
			if not batch is MultiMeshInstance3D:
				continue
			var group := String(batch.name)
			if not (group.begins_with("Cladding") or group.begins_with("Equipment")):
				continue
			var category := int(group.right(2))
			var slot := [Outpost.SHELL,Outpost.PANEL,Outpost.SERVICE].find(category)
			var mesh: Mesh = batch.multimesh.mesh
			var material := mesh.surface_get_material(0) as StandardMaterial3D
			if slot>=0 and index not in [7,34]:
				var baseline: StandardMaterial3D = material.duplicate()
				baseline.albedo_color = Outpost.BASE_FINISH[category]
				paint[batch] = baseline
			if group=="Cladding01" and material !=null:
				_check(material.albedo_color.is_equal_approx(entry[1]),"real cladding uses correct paint at "+String(place.name))
			if group=="Cladding02":
				if shared_deck==null:
					shared_deck=mesh
				_check(shared_deck==mesh,"road/deck finish is unchanged and shared")
		_check(place.get_node("FrontierCollision").get_child_count()==place.get_meta("frontier_collider_count"),"unchanged authored collision follows its visible parts")
		if graphical and index in [3,5]:
			_check(not paint.is_empty(),"has actual painted instances")
			var pad := at+Vector2(-43,-37)
			camera.position = world._world(pad,world._rendered_height(pad)+1.75)
			var look := at+Vector2(-20,-9)
			camera.look_at(world._world(look,world._rendered_height(look)+2.70))
			var patched := await _frame()
			for item: MultiMeshInstance3D in paint:
				item.material_override=paint[item]
			var original := await _frame()
			for item: MultiMeshInstance3D in paint:
				item.material_override=null
			var control := await _frame()
			var changed := _pixels(patched,original,control)
			var drift := _pixels(patched,control)
			_check(changed>800 and changed<patched.get_width()*patched.get_height()/2 and drift<patched.get_width()*patched.get_height()*.008,
				"large but confined visible paint A/B at %s: %d changed, %d control drift" % [place.name,changed,drift])
			print("VILLAGE FINISH ",place.name," changed pixels=",changed," control drift=",drift)
			if evidence!="":
				original.save_png(evidence.path_join(String(place.name)+"-before.png"))
				patched.save_png(evidence.path_join(String(place.name)+"-after.png"))
			varied += 1
		world._forget_chunk(cell)
		await process_frame
	_check(not graphical or varied==2,"ran both camera comparisons")
	if failures==0:
		print("CRACKSHOT FRONTIER VILLAGE FINISH PASS")
	quit(mini(1,failures))

func _pixels(a: Image,b: Image,control: Image=null) -> int:
	var changed := 0
	for y in a.get_height():
		for x in a.get_width():
			var delta := a.get_pixel(x,y)-b.get_pixel(x,y)
			var drift := a.get_pixel(x,y)-control.get_pixel(x,y) if control!=null else Color(0,0,0)
			var limit := maxf(.050,2.0*(absf(drift.r)+absf(drift.g)+absf(drift.b))+.005)
			changed += int(absf(delta.r)+absf(delta.g)+absf(delta.b)>limit)
	return changed
