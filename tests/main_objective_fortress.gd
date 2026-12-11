extends SceneTree
const WORLD := preload("res://scripts/open_world.gd")
const FORT := preload("res://scripts/main_objective_fortress.gd")
const AUDIO := preload("res://scripts/field_audio.gd")
const SAVE := preload("res://scripts/campaign_save.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, description: String) -> void:
	if not ok:
		push_error("CINDER CROWN: "+description)
		failures += 1

func _run() -> void:
	AUDIO.allow_headless_preview = true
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
		_check_masonry(fortress,physics)
		_check_side_masonry(fortress,physics)
		for segment in fortress.route_segments:
			var rise := segment[1]-segment[0]
			check(rise.y>0.0 and rise.y/rise.length()<.55,"a walkable ascending span")
			for j in range(1,20):
				var p := segment[0].lerp(segment[1],float(j)/20.)
				var hit := physics.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.5,p+Vector3.DOWN*.6,1))
				check(not hit.is_empty() and hit.collider==fortress._solid and absf(hit.position.y-p.y)<.16,"physical deck continuous at %s" % p)
				check(float(world.height_at(world._map(p)))<p.y+.58,"walkway not buried at %s" % p)
		check(fortress.activate(fortress.stations[-1])==0 and fortress.progress==0,"last console cannot skip gatehouse")
		check(get_nodes_in_group(&"field_audio_voice").is_empty(),"skipped station is quiet")
		for i in fortress.stations.size():
			check(fortress.gates[i].collision_layer==1,"exit starts solid")
			if FORT.CIRCUIT.has(i):
				check(fortress.activate(fortress.stations[i])==0,"service building cannot skip local circuit")
				check(fortress.activate(fortress._switches[i][1])==0,"local circuit cannot skip its first switch")
				check(get_nodes_in_group(&"field_audio_voice").is_empty(),"rejected circuit actions are quiet")
				for j in fortress._switches[i].size():
					var terminal: Vector3 = fortress._switches[i][j]
					check(fortress.activate(terminal)==1 and fortress.progress==i,"activate each local switch without advancing")
					_check_cue(fortress._switch_lamps[i][j].global_position,&"lift_latch",13.0,1.12)
			check(fortress.activate(fortress.stations[i])==2 and fortress.progress==i+1,"station advances only in sequence")
			_check_cue(fortress.lamps[i].global_position,&"lift_arrived",18.0,.88)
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
		check(get_nodes_in_group(&"field_audio_voice").is_empty(),"restoring saved stations never replays a cue")
		SAVE.clear([save_path])
		world.free()
	if failures==0:
		print("CRACKSHOT CINDER CROWN PASS: five percent on both maps, physical route and masonry, side masonry, seven sequential stages, directional consoles and checkpoint restore")
	quit(0 if failures==0 else 1)

func _check_cue(origin: Vector3, cue: StringName, reach: float, pitch: float) -> void:
	var voices := get_nodes_in_group(&"field_audio_voice")
	check(voices.size()==1,"accepted action creates one directional cue")
	if voices.size()!=1:
		return
	var voice := voices[0] as AudioStreamPlayer3D
	check(voice!=null,"cue is spatial, not a centered UI sound")
	if voice==null:
		return
	check(voice.name==cue and voice.global_position.distance_to(origin)<.01 and voice.bus==&"SFX" and is_equal_approx(voice.max_distance,reach)
		and is_equal_approx(voice.pitch_scale,pitch),
		"cue is mixed as a local source at the actual console")
	check(voice.stream is AudioStreamWAV and not voice.stream.stereo and voice.stream==AUDIO.sample(cue)
		and voice.stream.data.size()>5000,"console reuses the same cached mono clip as the lift")
	voice.free()

# The Abbey façade sits in front of the original structural wall. Test the
# first contact against the visible boundary, not just whether a ray hits
# some collider farther inside. The central doorway is a separate witness.
func _check_masonry(fortress: Node3D, physics: PhysicsDirectSpaceState3D) -> void:
	var tested := 0
	for i in fortress.rooms.size():
		var at: Vector3 = fortress.rooms[i]
		var half_z: float = FORT.DEPTHS[i]*.5
		var half_x: float = FORT.WIDTHS[i]*.5
		for face: float in [-1.0,1.0]:
			for side: float in [-1.0,1.0]:
				for sample: Vector3 in [Vector3(7.,1.35,1.30),Vector3(4.48,1.45,1.68),Vector3(half_x-.4,1.25,1.84)]:
					var start := at+Vector3(side*sample.x,sample.y,face*(half_z+2.75))
					var stop := start-Vector3.BACK*face*2.4
					var hit := physics.intersect_ray(PhysicsRayQueryParameters3D.create(start,stop,1))
					var expected := at.z+face*(half_z+sample.z)
					if hit.get("collider")==fortress._solid and absf(Vector3(hit.position).z-expected)<.035:
						tested += 1
			for lane: float in [-3.4,0.0,3.4]:
				var start := at+Vector3(lane,1.38,face*(half_z+2.75))
				var stop := at+Vector3(lane,1.38,face*(half_z+.05))
				check(physics.intersect_ray(PhysicsRayQueryParameters3D.create(start,stop,1)).is_empty(),
					"visible masonry leaves the doorway clear on both sides of room %d"%i)
	check(tested==84,"visible masonry face contact %d/84"%tested)


# The opaque long walls already enclose glazed structural panels. Check
# the actual outer stone rather than accepting a hit on the inner glass.
func _check_side_masonry(fortress: Node3D, physics: PhysicsDirectSpaceState3D) -> void:
	var contacts := 0
	for i in fortress.rooms.size():
		var at: Vector3 = fortress.rooms[i]
		var half_x: float = FORT.WIDTHS[i]*.5
		var depth: float = FORT.DEPTHS[i]
		var height: float = FORT.HEIGHTS[i]
		for side: float in [-1.0,1.0]:
			for lane: float in [-.22,0.,.22]:
				for y: float in [1.4,height*.75,height-1.85]:
					var start := at+Vector3(side*(half_x+2.6),y,lane*depth)
					var stop := at+Vector3(side*(half_x-.95),y,lane*depth)
					var hit := physics.intersect_ray(PhysicsRayQueryParameters3D.create(start,stop,1))
					var face_x := at.x+side*(half_x+.745)
					if hit.get("collider")==fortress._solid and absf(Vector3(hit.position).x-face_x)<.035:
						contacts += 1
	check(contacts==126,"visible side masonry contact %d/126"%contacts)
	print("CINDER CROWN SIDE MASONRY: %d/126 exact outer stone contacts"%contacts)
