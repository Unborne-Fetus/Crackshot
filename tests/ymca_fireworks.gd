extends SceneTree
## Integration witness for the exact in-game world and radio effect entry point.
const World := preload("res://scripts/open_world.gd")
const MatchSites := preload("res://scripts/friendly_frontier.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,detail:String) -> void:
	if not ok:
		failed+=1
		printerr("YMCA FIREWORKS FAIL: ",detail)

func _run() -> void:
	var world:=World.new()
	world.expansion_mode=1
	root.add_child(world)
	await world.initialize()
	var effects:Node3D=world.get_node("SettlementPartyBeacons")
	check(effects.celebrations.size()==7 and effects.celebrations.size()==MatchSites.sites().size(),"one firework per friendly settlement")
	check(effects.meridian_celebrations.size()==3,"three in-world Meridian launch points")
	var lanterns:Array[Node]=world.base._new_hub.find_children("FestivalLantern*","Node3D",false,false)
	check(lanterns.size()==3,"three permanent roof-mounted visual festival lanterns")
	for i in lanterns.size():
		var lantern:Node3D=lanterns[i]
		var source:Node3D=lantern.get_node("CelebrationOrigin")
		check(source.global_position.is_equal_approx(effects.to_global(effects.meridian_celebrations[i].position)),"celebration starts at its physical festival fixture")
		check(lantern.find_children("*","CollisionObject3D",true,false).is_empty(),"decorative lantern adds no collision")
	var hub:Node3D=world.base._new_hub
	var installation:Node3D=hub._party_bloom
	var sculptures:=hub.find_children("FestivalCannonSculpture","Node3D",true,false)
	check(sculptures.size()==1 and sculptures[0]==installation.festival_sculpture,
		"original festival sculpture moved to the actual lift, not duplicated beside the roof lantern")
	var sculpture:Node3D=installation.festival_sculpture
	var cap:MeshInstance3D=installation.festival_cap
	var source:Marker3D=installation.celebration_origin
	check(not sculpture.is_visible_in_tree() and source.get_parent()==cap,
		"sculpture stows with the show and its marker is mounted on the sealed light face")
	var dims:=AABB()
	var first:=true
	for piece:MeshInstance3D in sculpture.find_children("*","MeshInstance3D",true,false):
		var local:Transform3D=sculpture.global_transform.affine_inverse()*piece.global_transform
		var bounds:AABB=local*piece.mesh.get_aabb()
		dims=bounds if first else dims.merge(bounds)
		first=false
	# v721/728 see the old 4.2 m plinth as widest, and the settled, tilted
	# cap extends beyond 3 m at its apex. Measure the actual new mesh bounds.
	check(dims.size.x>=6.0 and dims.size.y<1.25 and dims.size.x>dims.size.y*4.8,
		"new sculpture is >=43% wider and under half the height of the earlier fixture")
	check(sculpture.find_children("*","CollisionObject3D",true,false).is_empty(),
		"sealed light sculpture is display only")
	var start_cues:int=installation.cue_count
	var cue_sizes:Array[int]=[]
	var last_index:=-1
	var traced:=false
	for i in 308:
		hub.set_underside_rainbow(true,.10,false)
		if installation.cue_count>start_cues:
			if last_index>=0:
				cue_sizes.append(i-last_index)
			last_index=i
			start_cues=installation.cue_count
			check(installation._effects.visible and source.global_position.is_equal_approx(
				installation.to_global(installation._trace_center)),
				"every automatic cue starts exactly at the moving sealed cap")
		elif last_index>=0 and i==last_index+1:
			traced=traced or installation._trace_center.distance_to(installation._cap_point())>1.0
	check(installation.is_visible_in_tree() and cap.is_visible_in_tree()
		and hub._party_ball.visible and installation.get_parent()==hub._party_pole_collars[hub.PARTY_BLOOM_COLLAR_STAGE],
		"the full globe and cap occupy the real shared lift together")
	check(cue_sizes.size()>=4 and cue_sizes.min()<cue_sizes.max() and traced,
		"automatic bounded, varying cues emit a visible travelling display without any input")
	var saved_trace:Vector3=installation._trace_center
	hub.set_underside_rainbow(true,0.0,false)
	check(installation._trace_center==saved_trace and installation.cue_count==start_cues,
		"pause never advances or repeats a parked visual cue")
	hub.set_underside_rainbow(false,.10,false)
	check(not sculpture.is_visible_in_tree() and not installation._effects.visible,
		"show stop hides and resets the shared installation immediately")
	for i in 186:
		hub.set_underside_rainbow(false,.10,true)
	check(sculpture.is_visible_in_tree() and hub._kickstart_chopper.visible and not hub._party_ball.visible
		and installation.cue_count>start_cues,
		"Harley uses the exact same shared automatic sculpture without another deck site")
	for i in 100:
		hub.set_underside_rainbow(false,.10,false)
	world.base.rotation.y=PI
	world.sync_meridian_festival_origins()
	for i in lanterns.size():
		var rotated_source:Node3D=lanterns[i].get_node("CelebrationOrigin")
		check(rotated_source.global_position.is_equal_approx(effects.to_global(effects.meridian_celebrations[i].position)),"festival origins follow final station rotation")
	world.base.rotation.y=0.0
	world.sync_meridian_festival_origins()
	var settlement:MeshInstance3D=effects.celebrations[0]
	var ship:MeshInstance3D=effects.meridian_celebrations[0]
	check(not settlement.visible and not ship.visible,"no fireworks on game load")
	var settled_pos:Vector3=settlement.position
	var ship_pos:Vector3=ship.position
	check(ship_pos.distance_to(world.base._new_hub.position+world.base.position)<150.0,"ship launch is part of the Meridian, not a settlement")
	var site:Dictionary=MatchSites.sites()[0]
	var site_pos:Vector3=world._world(site.position)
	check(Vector2(settled_pos.x,settled_pos.z).distance_to(Vector2(site_pos.x,site_pos.z))<.01,"firework is anchored to a canonically placed settlement")
	world.update_settlement_party_beacons(.2,1.0,.10,1800.0)
	check(settlement.visible and ship.visible,"YMCA enables both kinds of display")
	world._update_party_ship_visibility(pow(8046.72,2))
	check(world.base.visible,"main-game streaming keeps the globe and Meridian lights visible at five miles")
	for i in effects.beams.size():
		var beam:MeshInstance3D=effects.beams[i]
		var spot:SpotLight3D=effects.spots[i]
		check((-spot.basis.z).dot(beam.basis.y)>.9999,"settlement light follows its visible beam")
		check(spot.position.is_equal_approx(effects.origins[i]),"settlement lamp retains its launch origin")
		check(spot.visible and spot.light_energy>0.0,"settlement spotlight is enabled with its beam")
	var rising_height:=settlement.position.y
	check(rising_height>settled_pos.y and rising_height<settled_pos.y+200.0,"firework launches upward before bursting")
	for i in 18:
		world.update_settlement_party_beacons(.21,1.0,.10,1800.0)
	var settled_skin:=settlement.material_override as ShaderMaterial
	var ship_skin:=ship.material_override as ShaderMaterial
	check(settlement.position.y>settled_pos.y+500.0 and settlement.position.y>rising_height+300.0,"settlement fireworks clear a 500 m height envelope before bursting")
	check(ship.position.y>ship_pos.y+200.0,"Meridian bursts rise more than 200 m above their launch")
	check((settlement.mesh as QuadMesh).size.x>=300.0 and (ship.mesh as QuadMesh).size.x>=180.0,"both sets use significantly larger burst canvases")
	var styles:Dictionary={}
	for display:MeshInstance3D in effects.celebrations:
		var display_skin:=display.material_override as ShaderMaterial
		styles[display_skin.get_shader_parameter(&"burst_style")]=true
	check(styles.size()==4,"all four fireworks motifs are in the settlement rotation")
	check(is_equal_approx(float(settled_skin.get_shader_parameter(&"effect_view_far")),1800.0) and settlement.extra_cull_margin>=30000.0,"decorative bursts survive the ordinary draw distance without extending terrain rendering")
	check(float(settled_skin.get_shader_parameter(&"progress"))>.23 and float(ship_skin.get_shader_parameter(&"progress"))>.23,"settlement and Meridian both reach the starburst stage")
	var frozen_spot_basis:Basis=effects.spots[0].basis
	var burst_pos:=ship.position
	var burst_phase:Variant=ship_skin.get_shader_parameter(&"progress")
	world.update_settlement_party_beacons(.21,1.0,0.0,1800.0)
	check(ship.position.is_equal_approx(burst_pos) and ship_skin.get_shader_parameter(&"progress")==burst_phase,"paused view holds the exact firework pose")
	check(effects.spots[0].basis.is_equal_approx(frozen_spot_basis),"paused view retains the spotlight orientation")
	# A paused camera can still change draw distance, then resume without
	# resetting its volley or beam pose.
	world.update_settlement_party_beacons(.21,1.0,0.0,2400.0)
	check(is_equal_approx(float(ship_skin.get_shader_parameter(&"effect_view_far")),2400.0),"paused draw-distance changes propagate to fireworks")
	check(is_equal_approx(float(effects.beams[0].material_override.get_shader_parameter(&"beam_view_far")),2400.0),"paused draw-distance changes propagate to beams")
	check(ship.position.is_equal_approx(burst_pos) and effects.spots[0].basis.is_equal_approx(frozen_spot_basis),"changing clip does not advance the show")
	world.update_settlement_party_beacons(.21,.5,.10,1800.0)
	check(is_equal_approx(float(settled_skin.get_shader_parameter(&"gain")),.5) and is_equal_approx(float(ship_skin.get_shader_parameter(&"gain")),.5),"song exit attenuates both displays together")
	world.update_settlement_party_beacons(.21,0.0,.10,1800.0)
	check(not settlement.visible and not ship.visible and effects.sweep==0.0,"lights and fireworks stop and reset with the song")
	for i in effects.beams.size():
		check(not effects.spots[i].visible and not effects.beams[i].visible,"settlement light and cone hide together on song exit")
	world.update_settlement_party_beacons(.21,0.0,.10,1800.0)
	check(not effects._active and effects.sweep==0.0,"repeated inactive updates stay idle")
	world.update_settlement_party_beacons(.21,1.0,.10,1800.0)
	check(effects._active and settlement.visible and effects.spots[0].visible,"a new activation restores effects")
	check(is_equal_approx(float(settled_skin.get_shader_parameter(&"gain")),1.0),"restart restores full gain")
	var saved_sweep:float=effects.sweep
	var far_eye:Vector3=effects.to_global(Vector3(50000,50000,50000))
	world.update_settlement_party_beacons(.21,1.0,0.0,1800.0,far_eye)
	for i in effects.beams.size():
		check(effects.beams[i].visible and not effects.spots[i].visible and effects.spots[i].light_energy==0.0,"distant beams persist without physical local lighting")
	var near_eye:Vector3=effects.to_global(effects.origins[0])
	world.update_settlement_party_beacons(.21,1.0,0.0,1800.0,near_eye)
	check(effects.spots[0].visible and effects.spots[0].light_energy>0.0 and effects.sweep==saved_sweep,"approaching a lamp restores it without advancing a paused show")
	check((-effects.spots[0].basis.z).dot(effects.beams[0].basis.y)>.9999,"restored local lamp exactly follows the current beam")
	check(not effects.spots[-1].visible,"unrelated remote settlements remain unlit locally")
	world.update_settlement_party_beacons(.21,0.0,.10,1800.0)
	check(effects.find_children("*","CollisionObject3D",true,false).is_empty(),"cosmetic displays never add colliders")
	world._update_party_ship_visibility(pow(8046.72,2))
	check(not world.base.visible,"ordinary ship streaming resumes after YMCA")
	var target:Vector3=hub.to_global(Vector3(0,hub.TRACK_Y+110.0,0))
	var center:=world._map(target)
	for bearing in [15.0,30.0]:
		var eye_map:=center+Vector2.from_angle(deg_to_rad(bearing))*8046.72
		var eye_y:=world.height_at(eye_map)+2.0
		var near_clearance:=INF
		for meters in range(25,1050,10):
			var mix:=float(meters)/8046.72
			var ground:=center.lerp(eye_map,mix)
			var ray:=lerpf(target.y,eye_y,mix)
			near_clearance=minf(near_clearance,ray-maxf(world.height_at(ground),world._horizon_height(ground)))
		print("YMCA five-mile bearing ",bearing," nearby ridge clearance: ",near_clearance,"m")
		check(near_clearance>=5.0,"the moved ridge clears the two obstructed five-mile approaches")
	var old_crest:=Vector2(320,5300)
	var moved_crest:Vector2=world.MERIDIAN_VISIBLE_PEAK
	var old_drop:=world._base_height(old_crest,world._cell(old_crest))-world._base_height(old_crest,world._cell(old_crest),true)
	var rise:=world.height_at(moved_crest)-world._raw_height(moved_crest)
	print("YMCA ridge moved: old amplitude reduced ",old_drop,"m; moved terrain rises ",rise,"m")
	check(old_drop>200.0 and rise>135.0,"the world lowers the old ridge and raises the relocated crest in physical terrain")
	for degrees in [0.0,90.0]:
		var crossing:Vector2=world.EAST_RIDGE_CROSSING+Vector2.from_angle(deg_to_rad(degrees))*2.0
		check(absf(world.height_at(crossing)-world.height_at(world.EAST_RIDGE_CROSSING))<3.0,"the existing road grade still matches across the crossing")
	world.queue_free()
	await process_frame
	if failed==0:
		print("CRACKSHOT YMCA FIREWORKS PASS: all seven settlements, Meridian launch sites, ascent, bursts, fade, pause and stop")
	quit(int(failed>0))
