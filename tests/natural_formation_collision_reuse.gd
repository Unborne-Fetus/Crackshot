extends SceneTree
## Follow the same creation and eviction path as ordinary streamed scenery.
const World := preload("res://scripts/open_world.gd")
const Nature := preload("res://scripts/basin_natural_formations.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := World.new()
	world.expansion_mode=0
	root.add_child(world)
	var direct := {}
	var triangles := 0
	for i in Nature.ROWS.size():
		var reference := Nature.mesh(i).create_trimesh_shape()
		reference.backface_collision=true
		direct[i]=reference.get_faces()
		triangles+=int(float(direct[i].size())/3.0)
	var shapes := {}
	var times := PackedInt64Array()
	var rebuilds := 0
	var origin := Vector2(1300,1800)
	for round_index in 9:
		var tile := Node3D.new()
		world.add_child(tile)
		var start := Time.get_ticks_usec()
		for kind in Nature.ROWS.size():
			world._add_natural_formation(tile,origin,origin+Vector2(kind,kind%5)*13.0,round_index,kind)
		times.append(Time.get_ticks_usec()-start)
		for kind in Nature.ROWS.size():
			var rock := tile.get_child(kind) as StaticBody3D
			var collider := _collider(rock)
			_check(rock.collision_layer==1 and collider.backface_collision and collider.get_faces()==direct[kind],
				"actual collision faces, collision layer and two-sided seating unchanged")
			_check((rock.get_child(0) as MeshInstance3D).mesh==Nature.mesh(kind),"same cached render mesh")
			if shapes.has(kind) and shapes[kind]!=collider:
				rebuilds+=1
			shapes[kind]=collider
		tile.free()
	var world_repeat := await _visit(world)
	if "--allow-rebuild" not in OS.get_cmdline_user_args():
		_check(rebuilds==0 and shapes.size()==19 and world_repeat,"exactly nineteen shapes reused through real terrain eviction too")
	times.sort()
	print("NATURAL FORMATION COLLISION: types=",shapes.size()," source triangles=",triangles,
		" repeated 19 mesh attachments median ms=",times[4]*.001," repeated bakes=",rebuilds,
		" real stream resource identity=",world_repeat)
	world.free()
	if failures==0: print("CRACKSHOT NATURAL FORMATION COLLISION PASS")
	quit(mini(1,failures))

func _collider(rock: StaticBody3D) -> ConcavePolygonShape3D:
	return (rock.get_child(1) as CollisionShape3D).shape as ConcavePolygonShape3D

func _visit(world: Node) -> bool:
	var base: Vector2i = world._cell(Vector2(1090,2430))
	for i in 24:
		var key := base+Vector2i(i%6,floori(float(i)/6.0))
		world._ensure_chunk(key)
		var trial: Node3D = world.chunks[key]
		var selected := trial.find_child("NaturalFormation*",false,false) as StaticBody3D
		if selected==null:
			world._forget_chunk(key)
			await process_frame
			continue
		var label := selected.name
		var transform := selected.global_transform
		var shape := _collider(selected)
		var mesh := (selected.get_child(0) as MeshInstance3D).mesh
		world._forget_chunk(key)
		await process_frame
		world._ensure_chunk(key)
		var next := world.chunks[key].get_node_or_null(NodePath(label)) as StaticBody3D
		_check(next!=null,"real authored rock returns after unloading the tile")
		if next==null: return false
		_check(next.global_transform==transform and (next.get_child(0) as MeshInstance3D).mesh==mesh,
			"same formation draw and world transform after tile recreation")
		_check(_collider(next).get_faces()==shape.get_faces(),"same collision after terrain re-entry")
		print("ACTUAL NATURAL FORMATION STREAM tile=",key," obstacle=",label)
		return _collider(next)==shape
	_check(false,"expected a real natural terrain formation in test area")
	return false

func _check(ok: bool,what: String) -> void:
	if not ok:
		failures+=1
		printerr("NATURAL FORMATION COLLISION FAIL: ",what)
