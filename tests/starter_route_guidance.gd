extends SceneTree

const Route := preload("res://scripts/starter_route_guidance.gd")
const Road := preload("res://scripts/frontier_road.gd")
const World := preload("res://scripts/open_world.gd")
const Tower := preload("res://scripts/waypoint_towers.gd")
const Game := preload("res://main.tscn")
const MARKED_PROMENADE := Vector3(4.93,87.96,-5403.54)
const MARKED_ROAD := Vector3(-1.37,96.45,-5590.79)
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("STARTER ROUTE FAIL: ",label)

func _feet(world: Node3D,p: Vector2) -> Vector3:
	return world._world(p,world._rendered_height(p))

func _route_checks(world: Node3D,towers: Node3D,expanded: bool) -> void:
	var goal: Vector2 = world._map(towers._access_point(towers._items[Route.RELAY_ID]))
	check(goal.y>6550.0 and goal.y<6700.0,"guidance is for actual relay apron, not the relocated fortress")
	var path := Route._foot_path(expanded,goal)
	path.insert(0,Route._turnoff(expanded))
	for i in range(1,path.size()):
		var leg_count := ceili(path[i-1].distance_to(path[i])/6.0)
		var h := float(world._rendered_height(path[i-1]))
		for j in range(1,leg_count+1):
			var at := path[i-1].lerp(path[i],float(j)/leg_count)
			var next_h := float(world._rendered_height(at))
			check(next_h>World.WATER_LEVEL+.65 and world.fort_index_at(at)<0 and not world._in_tunnel(at,9.0)
				and absf(next_h-h)<1.70,"surveyed approach is dry, gentle, and outside fort and tunnel")
			h=next_h
	if expanded:
		var seam_at := Vector2(0,World.GHOSTLIGHT_PAVEMENT_END)
		var strips: Array = world._road_strips(world._cell(seam_at))
		var witness: Dictionary = {}
		for strip: Dictionary in strips:
			if absf(float(strip.line[1].y)-seam_at.y)<.01 and absf(float(strip.line[1].x))<.01:
				witness = strip
				break
		check(not witness.is_empty(),"visible road ends at the actual mapped trail handoff")
		if not witness.is_empty():
			check(absf(Vector2(witness.line[3]).length()-.18)<.01
				and Vector2(witness.line[2]).length()>.55,"last paved strip tapers before it meets the path")
			check(witness.has("terminal_y"),"only the real final paving is flagged as a rounded terminal")
			var terminal_surface := SurfaceTool.new()
			terminal_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			var cap_triangle := PackedVector2Array([seam_at+Vector2(-12,-12),
				seam_at+Vector2(-12,5),seam_at+Vector2(45,5)])
			var cap_count := Road.emit_triangle(terminal_surface,witness,cap_triangle,Vector3(88,88,88),seam_at)
			check(cap_count>3,"real rounded road submits its curved silhouette")
			if cap_count>3:
				var cap_verts: PackedVector3Array = terminal_surface.commit().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var cap_tip := 0
				for v: Vector3 in cap_verts:
					check(v.z>=-.002,"road never extends beyond the end station")
					if absf(v.z)<.005:
						check(absf(v.x)<.05 and absf(v.y-88.025)<.003,"cap tip is central and nearly flush")
						cap_tip+=1
				check(cap_tip>0,"visible final cap keeps its authored end station")
		check(world._relay_footpath_tone(seam_at+Vector2(0,20))>.8
			and world._relay_footpath_tone(seam_at+Vector2(10,20))==0.0
			and world._relay_footpath_tone(seam_at+Vector2(0,86))==0.0,"a compacted foot trail starts at the pavement and falls away naturally")
	var helper := Route.new()
	var road := helper.sample(world,towers,MARKED_ROAD,Vector3.FORWARD)
	check(road.get("hint","").begins_with("FOLLOW ROAD") and (road.get("bearing",Vector2.ZERO) as Vector2).y>18.0,
		"map route uses original northbound road rather than the moved Windows fortress")
	check(helper._path[-1][-1].distance_to(Route.ROAD_END)<.5,"road guidance ends at actual old road terminus")
	var turn := helper.sample(world,towers,_feet(world,path[0]),Vector3.FORWARD)
	check(turn.get("hint","").begins_with("ON FOOT") and (turn.get("bearing",Vector2.ZERO) as Vector2).dot(path[1]-path[0])>0.0,
		"foot-path cue takes over only at real road turnoff")
	for i in range(1,path.size()-1):
		var bend := helper.sample(world,towers,_feet(world,path[i]),Vector3.FORWARD)
		check((bend.get("bearing",Vector2.ZERO) as Vector2).dot(path[i+1]-path[i])>0.0,
			"compact route turns around the wall rather than cutting through it")
	check(helper.sample(world,towers,_feet(world,goal),Vector3.FORWARD).is_empty(),"native tower guidance takes over at apron")
	towers.set_unlocked([Route.RELAY_ID])
	check(helper.sample(world,towers,MARKED_ROAD,Vector3.FORWARD).is_empty(),"unlocked relay ends the first outing")

func _run() -> void:
	var world := World.new()
	world.expansion_mode = 1
	root.add_child(world)
	world.update_view(MARKED_PROMENADE,false)
	var towers := Tower.new()
	root.add_child(towers)
	towers.setup(world)
	var helper := Route.new()
	check(helper.sample(world,towers,world.spawn_at_base(),Vector3.FORWARD).is_empty(),"do not replace indoor guidance under the same map coordinate")
	var approach := helper.sample(world,towers,MARKED_PROMENADE,Vector3.FORWARD)
	check(approach.get("title","").contains("GHOSTLIGHT STOOP RELAY") and approach.get("hint","").begins_with("PROMENADE"),
		"marked promenade tells the first-time player where the outing leads")
	var road := helper.sample(world,towers,MARKED_ROAD,Vector3.FORWARD)
	check(road.get("hint","").begins_with("FOLLOW ROAD") and (road.get("bearing",Vector2.ZERO) as Vector2).length()>18.0,
		"exact lost-player report location receives a road-based next turn")
	check(helper.sample(world,towers,MARKED_ROAD+Vector3.UP*35.0,Vector3.FORWARD).is_empty(),
		"route advice cannot point at the road from a roof or ridge far above it")
	var nearby_other := 0
	for label: Label3D in world.find_children("DirectionCaption*","Label3D",true,false):
		var d := label.global_position.distance_to(MARKED_PROMENADE)
		check(not (label.text.begins_with("GHOSTLIGHT STOOP") and d<15.0),"both faces of exact reported roadside sign absent")
		if label.text.begins_with("TWIN VESICLES") and d<110.0:
			nearby_other+=1
	check(nearby_other==0,"retired outdoor sign stays removed; live map links remain")
	check(world._sign_links[World.HUB_SITE].has(World.GHOSTLIGHT_SITE),"outpost relationship remains available to map and road network")
	# The newly marked early road asks for optional world-space cues.
	# Stream the exact fork vicinity rather than granting an automatic pin.
	var points := world.relay_road_wayfinding_points()
	check(points.size()==8,"two retained road cairns and two trail markers follow the original relay road")
	var removed_cairn := Vector3(21.86023,26.29712,-6022.512)
	for index in range(0,points.size(),2):
		check(points[index].distance_to(world._map(removed_cairn))>30.0,"exact split-rock pair is gone without moving neighbors")
	world.update_view(removed_cairn,false)
	for board: Node3D in world.find_children("RelayTrailCairn*","Node3D",true,false):
		check(board.global_position.distance_to(removed_cairn)>30.0,"marked shoulder no longer streams the pair")
	for i in range(0,points.size(),2):
		var spot: Vector2 = points[i]
		check(world._road_sign_clear(spot) and points[i+1].y>.95,"each board is off the drivable strip and faces outbound travelers")
		var here := _feet(world,spot)
		world.update_view(here,false)
		var board := world.find_child("RelayTrailCairn%d"%i,true,false) as Node3D
		check(board!=null and board.global_position.distance_to(here)<.05
			and board.find_children("*","MultiMeshInstance3D",true,false).size()>=1
			and board.find_children("*","Label3D",true,false).is_empty()
			and board.find_children("*","Light3D",true,false).is_empty()
			and board.find_children("*","StaticBody3D",true,false).is_empty(),
			"the live route form sits on the shoulder with no text, lighting or obstacle")
	_route_checks(world,towers,true)
	towers.queue_free()
	world.queue_free()
	await process_frame
	var game = Game.instantiate()
	root.add_child(game)
	await process_frame
	game.playing=true
	game.capture_confirmed=true
	game.current_range=game.ARENA.RangeId.WORLD
	game.player.relocate_player(MARKED_ROAD)
	_route_checks(game.arena.open_world,game.waypoint_towers,false)
	game.waypoint_towers.set_unlocked([])
	game._update_atlas()
	check(game.navigation_title.text.contains("FIRST OUTING"),"real HUD shows a suggestion with no player pin")
	check(not game.atlas.navigation_pin.is_finite(),"guide never writes or saves a map pin")
	game.atlas.restore_pin({"map":Vector2(240.0,6000.0),"site":-1,"waypoint":&""})
	var pin: Vector2 = game.atlas.navigation_pin
	game._update_atlas()
	check(game.atlas.navigation_pin==pin and not game.navigation_hint.text.contains("PROMENADE")
		and not game.navigation_title.text.contains("FIRST OUTING"),"personal Atlas pin wins without state mutation")
	game.queue_free()
	await process_frame
	if failures==0:
		print("STARTER ROUTE PASS: report position, real road, same elevation, exact retired signs, functioning route, arrival and personal pin")
	quit(0 if failures==0 else 1)
