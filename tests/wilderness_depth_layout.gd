extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Fortress := preload("res://scripts/main_objective_fortress.gd")
const Scree := preload("res://scripts/wilderness_scree.gd")
const Fronds := preload("res://scripts/wilderness_fronds.gd")
const ShortGrass := preload("res://scripts/wilderness_short_grass.gd")
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		printerr("WILDERNESS DEPTH FAIL: ",label)

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	var w := World.new()
	root.add_child(w)
	var keep := Fortress.layout(w.map_bounds())
	w.set_wilderness_ground_exclusion(keep)
	var checked := 0
	var total := 0
	var plants := 0
	var climates := {}
	var floor_stain := 0
	var native_shadows := 0
	var turf := 0
	for y in [300.,1430.,2930.,4850.,7260.,9100.]:
		for x in [-3350.,-2650.,3020.]:
			var q := Vector2(x,y)
			var key := w._cell(q)
			w._ensure_chunk(key)
			var tile: Node3D=w.chunks[key]
			var points: Array=tile.get_meta(&"wilderness_scree_sites",[])
			var ferns: Array=tile.get_meta(&"wilderness_frond_sites",[])
			var rocks := tile.get_node_or_null("WildernessScree") as MeshInstance3D
			var leaves := tile.get_node_or_null("WildernessFronds") as MeshInstance3D
			var grass := tile.get_node_or_null("WildernessShortGrass") as MeshInstance3D
			if grass!=null:
				var count: int=grass.get_meta(&"short_grass_patches",0)
				_check(count>0 and count<=ShortGrass.CAP and grass.mesh.get_faces().size()==count*ShortGrass.FACES_PER_PATCH*3
					and grass.get_child_count()==0 and grass.mesh.get_surface_count()==1,"bounded single turf draw")
				_check(not w._wilderness_exclusion.intersects(Rect2(w._origin(key),w._cell_extent(key))),
					"short blades outside Crown footprint")
				turf+=count

			_check(points.size()<=Scree.MAX_SITES,"rock group budget")
			if rocks!=null:
				_check(rocks.get_child_count()==0 and rocks.mesh.get_surface_count()==1
					and rocks.mesh.get_faces().size()<=Scree.MAX_TRIANGLES*3,"rock draw / geometry budget")
			if leaves!=null:
				_check(leaves.get_child_count()==0 and leaves.mesh.get_surface_count()==1
					and leaves.mesh.get_faces().size()==ferns.size()*Fronds.TRIANGLES_PER_PATCH*3,"fern budget")
			for point: Vector2 in points+ferns:
				_check(not w._wilderness_exclusion.has_point(point),"outside protected Crown grounds")
				_check(w._growth_clearance_in_cell(point,21.0,key),"clear roads and occupied works")
				_check(w._rendered_height(point)>w.WATER_LEVEL+.33,"land rooted")
				climates[w.biome_at(point)]=true
			var terrain := tile.get_node("Terrain") as MeshInstance3D
			var uv: PackedVector2Array=tile.get_meta(&"wilderness_ground_imprint",PackedVector2Array())
			if not uv.is_empty():
				var terrain_uv: PackedVector2Array=terrain.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
				_check(terrain_uv==uv,"terrain received the contact stain channel")
				var edge := w.SUBDIVISIONS
				for j in edge+1:
					_check(uv[j].x==0.0 and uv[edge*(edge+1)+j].x==0.0
						and uv[j*(edge+1)].x==0.0 and uv[j*(edge+1)+edge].x==0.0,"no contact-stain step at a tile edge")
				floor_stain+=1
			for batch in tile.get_children():
				if batch is MultiMeshInstance3D and batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
					_check(not w._wilderness_exclusion.intersects(Rect2(w._origin(key),w._cell_extent(key))),
						"native canopy caster outside Crown mask")
					native_shadows+=1
			var before: Array=tile.get_meta(&"growth_collision",[]).duplicate(true)
			w._forget_chunk(key)
			w._ensure_chunk(key)
			tile=w.chunks[key]
			_check(points==tile.get_meta(&"wilderness_scree_sites",[]) and ferns==tile.get_meta(&"wilderness_frond_sites",[]),"deterministic after chunk reload")
			_check(before==tile.get_meta(&"growth_collision",[]),"deterministic original collision after chunk reload")
			checked+=1
			total+=points.size()
			plants+=ferns.size()
	_check(total>50 and plants>15 and climates.size()>=5,"broad habitat coverage")
	_check(turf>500,"short grass spans actual streamed tiles")
	print("WILDERNESS TURF: ",turf," seeded grass candidates, filtered by the shared render mask")
	_check(floor_stain>6 and native_shadows>6,"terrain contact shading and woodland shadows span streamed tiles")
	print("WILDERNESS DEPTH: ",floor_stain," imprinted terrain tiles, ",native_shadows," native canopy batches")
	print("WILDERNESS DEPTH: ",checked," streamed tiles, ",climates.size()," habitats; ",total," stone groups and ",plants," fern patches")
	if failures==0: print("CRACKSHOT WILDERNESS DEPTH LAYOUT PASS")
	quit(0 if failures==0 else 1)
