extends SceneTree
## Targeted regression for two hard contacts reproduced by the full route audit.
const World := preload("res://scripts/open_world.gd")
const Road := preload("res://scripts/frontier_road.gd")
var faults := 0
var world: World

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		faults += 1
		printerr("ROAD FIXED CLEARANCE FAIL: ",label)

func _cast(a: Vector3,b: Vector3) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))

func _run() -> void:
	world=World.new()
	root.add_child(world)
	var choked := Vector2(-879.17,1081.65)
	world.update_view(world._world(choked,world.height_at(choked)),false,true)
	await physics_frame
	await physics_frame
	for p: Vector2 in [Vector2(-879.17,1081.65),Vector2(-911.90,1080.94)]:
		var h := world._rendered_height(p)
		var a := world._world(p,h+1.2)
		var hit := _cast(a-Vector3.RIGHT*2.0,a+Vector3.RIGHT*2.0)
		check(hit.is_empty(),"former arch contact around %s physically clears the lane"%p)
	var arch_loc: Vector2 = World.EROSION_LANDMARKS[1][0]
	var arch: StaticBody3D = world.chunks[world._cell(arch_loc)].get_node("ErosionArch01")
	var rock := arch.get_child(0) as MeshInstance3D
	var footprint := rock.mesh.get_aabb()
	var shoulder_h := minf(footprint.size.y*.17,22.0)
	var start := arch.to_global(Vector3(footprint.position.x-2.0,shoulder_h,0))
	var stop := arch.to_global(Vector3(-9,shoulder_h,0))
	var shoulder := _cast(start,stop)
	check(not shoulder.is_empty() and shoulder.collider==arch,"real arch shoulder remains solid")
	var kiosk := Vector2(557.55,4901.13)
	world.update_view(world._world(kiosk,world.height_at(kiosk)),false,true)
	await physics_frame
	await physics_frame
	var kiosk_ray_at := world._world(kiosk,world._rendered_height(kiosk)+.66)
	var kiosk_ray := _cast(kiosk_ray_at-Vector3.RIGHT*.80,kiosk_ray_at+Vector3.RIGHT*.80)
	check(kiosk_ray.is_empty(),"former Cinder-to-Red Perch junction pole clears the through-lane")
	var perch := Vector2(3450,6394)
	world.update_view(world._world(perch,world.height_at(perch)),false,true)
	await physics_frame
	await physics_frame
	var y := world._rendered_height(perch)
	var cut := _cast(world._world(perch-Vector2.DOWN*2,y+1.2),world._world(perch+Vector2.DOWN*2,y+1.2))
	check(cut.is_empty(),"former Red Perch centerline pole is gone from physical bike lane")
	var site_key := world._cell(World.POIS[14][1])
	var landmark: Node3D = world.chunks[site_key].get_node("THE_RED_PERCH")
	var solid_signs := 0
	for board: Node3D in landmark.get_children():
		if absf(board.position.z)<20.0 or board.get_child_count()!=1 or not board.get_child(0) is Label3D:
			continue
		var loc := board.global_position+Vector3.UP
		var ray := _cast(loc-Vector3.RIGHT*.30,loc+Vector3.RIGHT*.30)
		if not ray.is_empty() and ray.collider.name==&"SettlementCollision":
			solid_signs+=1
		check(minf(absf(board.position.x),absf(board.position.z))>Road.HALF_WIDTH,
			"Red Perch wayfinding stays out of both through-lane axes")
	check(solid_signs>0,"relocated roadside wayfinding retains solid poles")
	var twin := Vector2(952.93,6261.24)
	world.update_view(world._world(twin,world.height_at(twin)),false,true)
	await physics_frame
	await physics_frame
	var through_gate := world._world(twin,world._rendered_height(twin)+.81)
	var twin_hit := _cast(through_gate-Vector3.BACK*1.2,through_gate+Vector3.BACK*1.2)
	check(twin_hit.is_empty(),"Twin Vesicles southwest approach leaves a real opening")
	var fence := Vector2(964.0,6262.0)
	var fence_ground := world._world(fence,world._rendered_height(fence)+.83)
	var fence_hit := _cast(fence_ground-Vector3.BACK*1.2,fence_ground+Vector3.BACK*1.2)
	check(not fence_hit.is_empty() and fence_hit.collider.name==&"FrontierCollision","adjacent Twin Vesicles wall stays physically solid")
	if faults==0:
		print("CRACKSHOT ROAD FIXED CLEARANCE PASS: arch shoulder and roadside poles remain solid; former impacts clear")
	quit(int(faults>0))
