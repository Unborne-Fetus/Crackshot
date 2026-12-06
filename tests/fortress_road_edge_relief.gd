extends SceneTree
## Verify isolated bevels on real generated fort terrain without changing a
## single original through-road triangle or touching physics generation.
const World := preload("res://scripts/open_world.gd")
const District := preload("res://scripts/fortress_district.gd")
const Road := preload("res://scripts/frontier_road.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("FORTRESS ROAD EDGE FAIL: ",why)

func _run() -> void:
	var world := World.new()
	world.expansion_mode=1
	root.add_child(world)
	var raised := 0
	var protected := 0
	var built := 0
	var follow := 0
	var core_triangles := 0
	var gate_triangles := 0
	var alley_triangles := 0
	var district := District.new()
	for id: int in [World.FORT_IDS[0],World.FORT_IDS[1],World.FORT_IDS[-1]]:
		var center: Vector2 = world.site_map(id)
		var keys := {}
		for dir: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			for distance: float in [65.,132.,198.,World.FORT_HALF-3.]:
				keys[world._cell(center+dir*distance)] = true
		keys[world._cell(center)] = true
		for cell: Vector2i in keys:
			var origin: Vector2 = world._origin(cell)
			var tile := Rect2(origin,world._cell_extent(cell))
			var area := District.build_bounds(origin,tile.size,center)
			district._origin=origin
			district._terrain=Callable(world,&"_rendered_height")
			var original := district._through_roads(tile,center,false)
			var delivered := district._through_roads(tile,center,true)
			if not is_instance_valid(original):
				_check(not is_instance_valid(delivered),"edge is never a standalone road")
				continue
			_check(delivered.mesh.get_surface_count()==1,"one unchanged arterial draw surface")
			var before: PackedVector3Array = original.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var after: PackedVector3Array = delivered.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			built+=1
			var baseline := 0
			for i in range(0,after.size(),3):
				var a := after[i]
				var b := after[i+1]
				var c := after[i+2]
				if baseline+2<before.size() and a==before[baseline] and b==before[baseline+1] and c==before[baseline+2]:
					# Independently witness real, unchanged road triangles at
					# the authored gates, crossings, and alley mouths. A whole
					# tile can contain both a protected join and an exposed leg.
					var local_mid := (a+b+c)/3.0
					var map_mid := origin+Vector2(local_mid.x,-local_mid.z)
					var delta := map_mid-center
					var station := maxf(absf(delta.x),absf(delta.y))
					var along_x := absf(delta.x)>absf(delta.y)
					var cell_alley := area.get_center()
					core_triangles += int(station<11.49)
					gate_triangles += int(station>World.FORT_HALF-11.99)
					if area.size.x>=16.0 and area.size.y>=16.0:
						var cross_distance := absf(map_mid.x-cell_alley.x) if along_x else absf(map_mid.y-cell_alley.y)
						alley_triangles += int(cross_distance<3.69 and station>11.51 and station<World.FORT_HALF-12.1)
					baseline+=3
					continue
				var pa := origin+Vector2(a.x,-a.z)
				var pb := origin+Vector2(b.x,-b.z)
				var pc := origin+Vector2(c.x,-c.z)
				var mid := (pa+pb+pc)/3.0-center
				var along_x := absf(mid.x)>absf(mid.y)
				var low := pa.min(pb).min(pc)
				var high := pa.max(pb).max(pc)
				_check(District._arterial_edge_clear(low,high,center,area,along_x),
					"every bevel triangle stays outside the actual protected gate and alley joins")
				var perpendicular := absf(mid.y if along_x else mid.x)
				_check(perpendicular<=Road.HALF_WIDTH+.002 and perpendicular>=Road.HALF_WIDTH-.25,
					"bevel remains inside original asphalt shoulder")
				var n := (c-a).cross(b-a).normalized()
				if absf(n.x)>.98 or absf(n.z)>.98:
					follow+=1
			_check(baseline==before.size(),"every original surface triangle survives in the same order")
			_check(after.size()<=before.size()*5,"local guard against runaway bevel geometry")
			raised+=int(after.size()>before.size())
			protected+=int(after.size()==before.size())
			original.free()
			delivered.free()
	_check(built>=12 and raised>=3 and follow>0,
		"real districts include actual raised skirts and outward side faces")
	_check(core_triangles>0 and gate_triangles>0 and alley_triangles>0,
		"real protected core, gate and flush alley witnesses all retain original triangles")
	print("FORTRESS ROAD EDGE: %d real tiles, %d raised, %d wholly unchanged, %d vertical faces; original protected triangles: core %d, gate %d, alley %d"%
		[built,raised,protected,follow,core_triangles,gate_triangles,alley_triangles])
	world.free()
	quit(int(failures>0))
