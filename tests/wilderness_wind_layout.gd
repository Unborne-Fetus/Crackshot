extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Fortress := preload("res://scripts/main_objective_fortress.gd")
const Wind := preload("res://scripts/wilderness_wind.gd")
var failures:=0

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	var world:=World.new()
	root.add_child(world)
	world.set_wilderness_ground_exclusion(Fortress.layout(world.map_bounds()))
	var shrubs:=0
	var previous_ferns:=0
	var rollers:=0
	var wisps:=0
	var leaves:=0
	var count:=0
	for y in [300.,1430.,2930.,4850.,7260.,9100.]:
		for x in [-3350.,-2650.,3020.]:
			var k:=world._cell(Vector2(x,y))
			world._ensure_chunk(k)
			var tile:Node3D=world.chunks[k]
			var brush:Array=tile.get_meta(&"wilderness_brush_sites",[])
			var fern:Array=tile.get_meta(&"wilderness_frond_sites",[])
			var weeds:Array=tile.get_meta(&"wilderness_tumbleweed_sites",[])
			var dunes:Array=tile.get_meta(&"wilderness_sand_wind_sites",[])
			var paths:Array=tile.get_meta(&"wilderness_tumbleweed_paths",[])
			_check(paths.size()==weeds.size(),"every rolling weed has a reserved ground route")
			for path:PackedVector2Array in paths:
				_check(path.size()==2 and path[0].distance_to(path[1])>=14.0
					and world._growth_clearance_in_cell(path[1],18.0,k),"safe visual rolling route")
				for rock:Vector2 in tile.get_meta(&"wilderness_scree_sites",[]):
					_check(Wind._segment_distance(rock,path[0],path[1])>=1.68,"roll paths avoid exposed rocks")

			_check(brush.size()<=world.WILD_BRUSH_CAP and weeds.size()<=Wind.WEED_CAP and dunes.size()<=Wind.SAND_CAP,"per-tile visual budgets")
			for point:Vector2 in brush+weeds+dunes:
				_check(not world._wilderness_exclusion.has_point(point),"outside Crown and protected ground")
				_check(world._growth_clearance_in_cell(point,17.5,k),"clear authored roads and structures")
			var total_brush:=0
			for n in 12:
				var mesh:=tile.get_node_or_null("WildernessBrush"+str(n)) as MultiMeshInstance3D
				if mesh!=null:
					_check(mesh.get_child_count()==0 and mesh.multimesh.mesh.get_surface_count()==1,"shared brush draw, no bodies")
					total_brush+=mesh.multimesh.instance_count
			_check(total_brush==brush.size(),"all new brush instances are visible-only draws")
			for n:String in ["WildernessTumbleweeds","WildernessWindSand","WildernessDriftingLeaves"]:
				var fx:=tile.get_node_or_null(n) as MultiMeshInstance3D
				if fx!=null:
					_check(fx.get_child_count()==0 and fx.multimesh.use_custom_data and
						fx.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"wind has per-instance animation but no physics")
					if n=="WildernessDriftingLeaves": leaves+=fx.multimesh.instance_count
			var original_collision:Array=tile.get_meta(&"growth_collision",[]).duplicate(true)
			world._forget_chunk(k)
			world._ensure_chunk(k)
			tile=world.chunks[k]
			_check(brush==tile.get_meta(&"wilderness_brush_sites",[]) and weeds==tile.get_meta(&"wilderness_tumbleweed_sites",[]) and
				dunes==tile.get_meta(&"wilderness_sand_wind_sites",[]),"deterministic after a tile unload and reload")
			_check(original_collision==tile.get_meta(&"growth_collision",[]),"existing collision stayed identical")
			previous_ferns+=fern.size()
			shrubs+=brush.size()
			rollers+=weeds.size()
			wisps+=dunes.size()
			count+=1
	_check(shrubs>previous_ferns*2 and rollers>9 and wisps>4 and leaves>12,"new underbrush is abundant and wind spawns in real tiles")
	print("WILDERNESS WIND LAYOUT: ",count," tiles, ",shrubs," additional brush compared with ",previous_ferns,
		" earlier fern patches, ",rollers," tumbleweeds, ",wisps," sand emitters, ",leaves," drifting leaves")
	if failures==0: print("CRACKSHOT WILDERNESS WIND LAYOUT PASS")
	quit(0 if failures==0 else 1)

func _check(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		printerr("WILDERNESS WIND FAIL: ",label)
