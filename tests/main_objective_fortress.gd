extends SceneTree
const WORLD := preload("res://scripts/open_world.gd")
const FORT := preload("res://scripts/main_objective_fortress.gd")
const SAVE := preload("res://scripts/campaign_save.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, description: String) -> void:
	if not ok:
		push_error("CINDER CROWN: "+description)
		failures += 1

func _run() -> void:
	OS.unset_environment("CRACKSHOT_LEGACY_FRONTIER_FIXTURE")
	for expanded in [0,1]:
		var world := WORLD.new()
		world.expansion_mode = expanded
		world.defer_initialization = true
		root.add_child(world)
		world.initialize()
		var fortress := FORT.new()
		world.add_child(fortress)
		fortress.setup(world)
		await physics_frame
		await physics_frame
		var bounds := world.map_bounds()
		check(bounds.encloses(fortress.footprint) and is_equal_approx(fortress.footprint.get_area()/bounds.get_area(),.05),"5 percent of actual map area in layout %d" % expanded)
		check(fortress.rooms.size()==7 and fortress.rooms[-1].y-fortress.entry.y>300.,"seven rooms and more than 300 m of rise")
		for stage in 7:
			var roof := fortress.get_node_or_null("AbbeyRoof%d"%stage) as MeshInstance3D
			check(roof!=null and roof.mesh.get_aabb().size.y>5.0,"pitched outline above actual route building")
		var spire := fortress.get_node_or_null("CrownSpire") as MeshInstance3D
		check(spire!=null and spire.mesh.get_aabb().end.y+fortress.entry.y>fortress.rooms[-1].y+86.,
			"highest tier reads as the distinctive summit spire")
		check(fortress.get_node_or_null("RoundKeep") is MeshInstance3D and fortress.get_node_or_null("CliffRib6A") is MeshInstance3D,
			"low round towers and upper rock foundations shape the approach silhouette")
		var physics := world.get_world_3d().direct_space_state
		for segment in fortress.route_segments:
			var rise := segment[1]-segment[0]
			check(rise.y>0.0 and rise.y/rise.length()<.55,"a walkable ascending span")
			for j in range(1,20):
				var p := segment[0].lerp(segment[1],float(j)/20.)
				var hit := physics.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.5,p+Vector3.DOWN*.6,1))
				check(not hit.is_empty() and hit.collider==fortress._solid and absf(hit.position.y-p.y)<.16,"physical deck continuous at %s" % p)
				check(float(world.height_at(world._map(p)))<p.y+.58,"walkway not buried at %s" % p)
		check(fortress.activate(fortress.stations[-1])==0 and fortress.progress==0,"last console cannot skip gatehouse")
		for i in fortress.stations.size():
			check(fortress.gates[i].collision_layer==1,"exit starts solid")
			if FORT.CIRCUIT.has(i):
				check(fortress.activate(fortress.stations[i])==0,"service building cannot skip local circuit")
				check(fortress.activate(fortress._switches[i][1])==0,"local circuit cannot skip its first switch")
				for terminal: Vector3 in fortress._switches[i]:
					check(fortress.activate(terminal)==1 and fortress.progress==i,"activate each local switch without advancing")
			check(fortress.activate(fortress.stations[i])==2 and fortress.progress==i+1,"station advances only in sequence")
			await physics_frame
			check(fortress.gates[i].collision_layer==0 and not fortress.gates[i].visible,"correct gate opens physically")
			var at:=fortress.checkpoint()
			var hit:=physics.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.1,at+Vector3.DOWN*.35,1))
			check(not hit.is_empty() and hit.collider==fortress._solid,"checkpoint is on a solid floor")
		var save_path := "user://fortress-test-%s.cfg"%str(Time.get_ticks_usec())
		check(SAVE.write(save_path,{"position":fortress.checkpoint(),"cinder_crown_progress":fortress.progress}),"objective save writes")
		var saved := SAVE.read(save_path)
		fortress.set_progress(0)
		fortress.set_progress(int(saved.get("cinder_crown_progress",0)))
		await physics_frame
		check(fortress.progress==7 and fortress.gates[6].collision_layer==0,"cold state restoration opens the correct exits")
		SAVE.clear([save_path])
		world.free()
	if failures==0:
		print("CRACKSHOT CINDER CROWN PASS: five percent on both maps, physical route, seven sequential stages and checkpoint restore")
	quit(0 if failures==0 else 1)
