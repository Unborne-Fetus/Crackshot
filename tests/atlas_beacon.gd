extends SceneTree

const Arena := preload("res://scripts/arena.gd")
const Game := preload("res://main.tscn")
var errors := 0

func _initialize() -> void:
	call_deferred("_run")

func _test(ok: bool, message: String) -> void:
	if not ok:
		printerr("CRACKSHOT ATLAS BEACON FAIL: ",message)
		errors+=1

func _box_weight(half_span: float) -> float:
	return 1.0 if absf(half_span)<.001 else sin(half_span)/half_span

func _verify_pulse_filter() -> void:
	var code: String=preload("res://shaders/atlas_beacon.gdshader").code
	_test(code.contains("box_wave_weight(dFdx(phase)*.5)*box_wave_weight(dFdy(phase)*.5)"),"pulse uses both pixel axes before mixing brightness")
	_test(code.contains("height*39.0-crackshot_basin_motion_seconds*3.7"),"phase follows the frozen Basin clock, not the render clock")
	for footprint: Vector2 in [Vector2.ZERO,Vector2(.4,-.8),Vector2(2.0,1.5),Vector2(TAU,0.0),Vector2(9.0,-5.0)]:
		for phase: float in [.0,.72,1.8,4.4]:
			var expected := sin(phase)*_box_weight(footprint.x*.5)*_box_weight(footprint.y*.5)
			var integrated := 0.0
			for y in 64:
				for x in 64:
					integrated+=sin(phase+footprint.x*((float(x)+.5)/64.0-.5)+footprint.y*((float(y)+.5)/64.0-.5))
			_test(absf(integrated/4096.0-expected)<.001,"analytic pulse matches the pixel-area average")

func _run() -> void:
	_verify_pulse_filter()
	var game := Game.instantiate()
	game.campaign_save_path="user://atlas_beacon_fixture.cfg"
	game.reward_save_path="user://atlas_beacon_rewards_fixture.cfg"
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.player.set_physics_process(false)
	var world: Node3D = game.arena.open_world
	var at := Vector2(190.0,340.0)
	var feet: Vector3 = world._world(at-Vector2(100,0),50.0)
	game.player.relocate_player(feet)
	game.player._reset_view_samples()
	game.playing=true
	game.capture_confirmed=true
	game.current_range=Arena.RangeId.WORLD
	game.atlas.hide()
	game._update_atlas()
	_test(game._atlas_beacon==null,"no pin leaves world geometry unallocated")
	game.atlas.restore_pin({"map":at})
	var saved: Dictionary = game.atlas.checkpoint_pin()
	game._update_atlas()
	var beam: MeshInstance3D = game._atlas_beacon
	var floor_y: float = world._rendered_height(at)
	_test(beam.visible and beam.get_parent()==world and beam.mesh is QuadMesh and
		beam.get_child_count()==0 and beam.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"the real world gets one unlit, collision-free beam quad")
	_test(beam.position.x==at.x and is_equal_approx(world._map(beam.global_position).y,at.y)
		and is_equal_approx(beam.global_position.y-beam.scale.y*.5,floor_y+.08),
		"the beam's vertical foot projects onto actual mapped terrain")
	_test(beam.scale.x<3.0 and beam.scale.y>=775.0 and beam.scale.y<=2100.0,"nearby beam stays slender and extends overhead")
	_test(not beam.beyond_clip(game.player.camera.global_position,1760.0),"near beacon is inside even the performance clip")
	var first_scale := beam.scale
	game.player.relocate_player(world._world(at+Vector2(-1225.0,0),50.0))
	game.player._reset_view_samples()
	game._update_atlas()
	_test(beam.visible and beam.scale.y>first_scale.y and beam.scale.x>first_scale.x,
		"the same quad grows modestly for far navigation")
	_test(beam.beyond_clip(game.player.camera.global_position,1000.0),"out-of-range navigation state is reported without moving the terrain anchor")
	game.current_range=Arena.RangeId.TUTORIAL
	game._update_atlas()
	_test(not beam.visible,"the beam stays hidden in facility rooms")
	game.current_range=Arena.RangeId.WORLD
	game.atlas.show()
	game._update_atlas()
	_test(not beam.visible,"modal Atlas does not draw the beam")
	game.atlas.hide()
	game.player.relocate_player(world._world(at+Vector2(8.0,0),floor_y))
	game.player._reset_view_samples()
	game._update_atlas()
	_test(not beam.visible and game.atlas.checkpoint_pin()==saved,"arrival hides the beam without removing the user's pin")
	game.player.relocate_player(feet)
	game.player._reset_view_samples()
	game._update_atlas()
	_test(beam.visible and game._atlas_beacon==beam,"moving away restores the same beam")
	game.atlas.restore_pin({})
	game._update_atlas()
	_test(not beam.visible,"clear hides the beam immediately")
	if errors==0:
		print("CRACKSHOT ATLAS BEACON PASS: one terrain-anchored quad; arrival, modal, interior and clear lifecycle")
	quit(int(errors>0))
