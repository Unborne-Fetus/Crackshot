extends SceneTree

const World := preload("res://scripts/open_world.gd")
const MARK := Vector3(103.36,16.05,-5775.85)
const CAMERA_AHEAD := Vector2(.672,-.741)
var failures := 0

class RecordedGrove extends "res://scripts/open_world.gd":
	var ribbon_batches := {}
	func _batch(holder: Node3D,label: String,mesh: Mesh,instances: Array,colors: Array=[]) -> void:
		super._batch(holder,label,mesh,instances,colors)
		if label=="RibbonwoodGroves" and not instances.is_empty():
			ribbon_batches[holder] = instances.duplicate()

class OriginalGrove extends RecordedGrove:
	func _report_grove_height_scale(_q: Vector2,_h: float,_form: int) -> float:
		return 1.0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT RAVINE GROVE FAIL: ",label)

func _tiles(w: Node3D) -> Array[Vector2i]:
	var k: Vector2i = w._cell(w._map(MARK))
	var result: Array[Vector2i] = [k,k+Vector2i(1,0),k+Vector2i(0,-1),
		w._cell(Vector2(59.5,5780.0)),w._cell(World.HUB_MAP)]
	return result

func _run() -> void:
	var original := OriginalGrove.new()
	original.expansion_mode = 1
	root.add_child(original)
	var before := {}
	var coverage := {}
	for k in _tiles(original):
		original._ensure_chunk(k)
		var old: Node3D = original.chunks[k]
		before[k] = old.get_meta(&"growth_collision",[])
		coverage[k] = Vector2i(old.get_meta(&"flora_canopy_count",0),old.get_meta(&"flora_understory_count",0))
	original.free()

	var changed_world := RecordedGrove.new()
	changed_world.expansion_mode = 1
	root.add_child(changed_world)
	var mark_on_map: Vector2 = changed_world._map(MARK)
	var unchanged := 0
	var taller := 0
	var immediate := 0
	var comparable := 0
	var base_sum := 0.0
	var rise_sum := 0.0
	for k in _tiles(changed_world):
		changed_world._ensure_chunk(k)
		var holder: Node3D = changed_world.chunks[k]
		var next: Array = holder.get_meta(&"growth_collision",[])
		var old: Array = before[k]
		var new_count := Vector2i(holder.get_meta(&"flora_canopy_count",0),holder.get_meta(&"flora_understory_count",0))
		_check(next.size()==old.size() and new_count==coverage[k],"tile kept every canopy, understory and collider slot")
		var ribbons := holder.get_node_or_null("RibbonwoodGroves") as MultiMeshInstance3D
		if ribbons:
			_check(ribbons.extra_cull_margin>=1.47,"player leaf-contact cull bounds remain widened")
		var ribbon_i := 0
		for i in mini(next.size(),old.size()):
			var current: Array = next[i]
			var previous: Array = old[i]
			var dims: Vector3 = current[2]
			var original_dims: Vector3 = previous[2]
			var pose: Transform3D = current[1]
			var old_pose: Transform3D = previous[1]
			_check(current[0]==previous[0] and pose.is_equal_approx(old_pose)
				and is_equal_approx(dims.x,original_dims.x) and is_equal_approx(dims.z,original_dims.z),
				"stable species and footprint, including root height")
			if current[0]!=9:
				_check(is_equal_approx(dims.y,original_dims.y),"other species and rock scales are unchanged")
				unchanged += 1
				continue
			var visible: Transform3D = changed_world.ribbon_batches[holder][ribbon_i]
			ribbon_i += 1
			_check(visible.origin.is_equal_approx(pose.origin) and visible.basis.get_scale().is_equal_approx(dims),
				"rendered tree and exact solid trunk share their scaled transform")
			if is_equal_approx(dims.y,original_dims.y):
				unchanged += 1
				continue
			taller += 1
			var planted: Vector2 = changed_world._map(holder.to_global(pose.origin))
			_check(changed_world._growth_clearance(planted,28.0) and planted.y<5746.,
				"taller crowns retain road, structure and ravine escape clearance")
			var faces: PackedVector3Array = changed_world._growth_collision_faces([current])
			_check(faces.size()==changed_world._flora_species.trunks[3].size()
				and faces[24].is_equal_approx(visible*changed_world._flora_species.trunks[3][24]),
				"actual collision bake agrees with the visible tree transform")
			var from_mark := planted-mark_on_map
			if from_mark.length()<45.0 and from_mark.normalized().dot(CAMERA_AHEAD)>.65:
				immediate += int(dims.y/original_dims.y>=1.30)
				comparable += 1
				var crown_y: float = ribbons.multimesh.mesh.get_aabb().end.y
				base_sum += original_dims.y*crown_y
				rise_sum += dims.y*crown_y
	_check(taller>20 and unchanged>20 and immediate>=4,
		"several strongly taller trees in the report's view, but no global scaling")
	_check(comparable>0 and rise_sum>base_sum*1.32,"visible pocket is materially taller on average")
	_check(is_equal_approx(changed_world._report_grove_height_scale(Vector2(59.5,5780.0),1.0,9),1.0),
		"the exact earlier ravine escape route is unaffected")
	changed_world.free()
	if failures==0:
		print("CRACKSHOT RAVINE GROVE PASS: %d raised, %d unchanged, %d forward-view specimens avg %.1f to %.1f m, matching trunk collision" %
			[taller,unchanged,comparable,base_sum/comparable,rise_sum/comparable])
	quit(1 if failures else 0)
