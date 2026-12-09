extends SceneTree
const Game := preload("res://main.tscn")
const Reporter := preload("res://scripts/playtest_report.gd")

var errors: int

func _initialize() -> void:
	call_deferred("_run")

func check(assertion: bool, what: String) -> void:
	if not assertion:
		errors += 1
		printerr("TITLE MENU FAIL: ",what)

func _run() -> void:
	var game := Game.instantiate()
	var suffix := str(Time.get_ticks_usec())
	game.campaign_save_path = "user://title-test-"+suffix+".cfg"
	game.reward_save_path = "user://title-test-rewards-"+suffix+".cfg"
	root.add_child(game)
	current_scene = game
	await process_frame
	var title: Panel = game._title_screen
	var play: Button = title.buttons["PlayCampaign"]
	check(title.is_visible_in_tree() and not game.menu_card.is_visible_in_tree(),"real title is visible, not the pause card")
	var solar: SubViewportContainer = title.solar
	check(solar.is_visible_in_tree() and solar.render_view.own_world_3d and solar.render_view.get_camera_3d()!=null,"a real Godot 3D camera renders the title system in an isolated viewport")
	var bodies: Array[MeshInstance3D] = solar.bodies
	var expected: Array[StringName] = [&"PlayableWorld",&"RingedGiant",&"CrateredSatellite",&"VerdantPlanet"]
	var names: Array[StringName] = []
	for i in bodies.size():
		names.append(bodies[i].name)
		check(bodies[i].mesh is SphereMesh and bodies[i].material_override.get_shader_parameter(&"body_kind")==i,"each body has real separate planet geometry and materials")
	check(names==expected and bodies[1].has_node("SkyGiantRings") and solar.stage.has_node("SystemStar"),"the playable world, all three skybox bodies and a central star are present")
	check_orbits(solar)
	var start_position: Vector3 = bodies[2].position
	for i in 12:
		await process_frame
	check(bodies[2].position.distance_to(start_position)>.001,"the visible home screen actually advances its orbit")
	var planet_shader: Shader = bodies[3].material_override.shader
	check(planet_shader.code.contains("fwidth(projection)") and planet_shader.code.contains("resolved_field(projection*31.0")
		and planet_shader.code.contains("clouds=mix(clouds"),"tiny title planets filter unresolved fine detail and preserve cloud coverage")
	check(solar.survey!=null and solar.survey.get_size()==Vector2(48,48)
		and bodies[0].material_override.get_shader_parameter(&"basin_survey")==solar.survey,"the playable planet samples actual world surface data")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var render: Image = solar.render_view.get_texture().get_image()
		check(render!=null and not render.is_empty(),"renderer produced the actual 3D solar viewport")
		if render!=null and not render.is_empty():
			var background := render.get_pixel(4,4)
			var lit_samples := 0
			for y in range(0,render.get_height(),16):
				for x in range(0,render.get_width(),16):
					if absf(render.get_pixel(x,y).get_luminance()-background.get_luminance())>.10:
						lit_samples+=1
			check(lit_samples>20,"renderer shows substantial lit bodies, not a blank background")
	check(play.has_focus() and play.text.begins_with("NEW GAME"),"keyboard starts on the actual new campaign action")
	check(play.get_node(play.focus_neighbor_bottom)==title.buttons["TitleOptions"],"explicit keyboard/controller navigation")
	# The visible homepage and the standard options Back path should
	# play one identical confirmation through the configured SFX bus.
	game.arsenal._build_audio(true)
	var menu_audio: AudioStreamPlayer = game.arsenal._sound
	var before_audio := menu_audio.get_child_count()
	title.buttons["TitleOptions"].pressed.emit()
	var title_voice := menu_audio.get_child(-1) as AudioStreamPlayer if menu_audio.get_child_count()>before_audio else null
	check(menu_audio.get_child_count()==before_audio+1 and title_voice!=null
		and title_voice.playing and title_voice.bus==&"SFX" and title_voice.stream is AudioStreamWAV,
		"actual home Options activation emits exactly one menu cue")
	# Audio mixes in real time even when rendering uses a fixed delta.
	# Keep the witnessed resource and gain, not the expiring one-shot.
	var cue: AudioStream = title_voice.stream if title_voice!=null else null
	var cue_gain: float = title_voice.volume_db if title_voice!=null else 0.0
	check(game.options_card.is_visible_in_tree() and not title.visible and not game.playing,"Options is the real options card and suppresses the title")
	var hidden_elapsed: float = solar.elapsed
	for i in 3:
		await process_frame
	check(not solar.is_processing() and solar.render_view.render_target_update_mode==SubViewport.UPDATE_DISABLED
		and solar.elapsed==hidden_elapsed,"modal screens stop orbital animation and viewport rendering")
	before_audio = menu_audio.get_child_count()
	var back := game.options_card.get_node("OptionsBack") as Button
	back.pressed.emit()
	var back_voice := menu_audio.get_child(-1) as AudioStreamPlayer if menu_audio.get_child_count()>before_audio else null
	check(menu_audio.get_child_count()==before_audio+1 and back_voice!=null and cue!=null
		and back_voice.stream==cue and back_voice.bus==&"SFX" and is_equal_approx(back_voice.volume_db,cue_gain),
		"home confirmation uses the same stream, bus and gain as existing Options Back")
	check(title.visible and title.buttons["TitleOptions"].has_focus(),"Options returns to title focus")
	title.buttons["TitleChangelog"].pressed.emit()
	check(game._changelog_card.is_visible_in_tree() and not title.visible,"Changelog opens from title")
	game._close_changelog()
	check(title.visible and title.buttons["TitleChangelog"].has_focus(),"Changelog returns to title focus")
	var report: Button = title.buttons["TitlePlaytest"]
	game._playtest_folder = "user://title-report-"+suffix
	var headless := DisplayServer.get_name()=="headless"
	check(game._title_report_screenshot.is_empty(),"opening the title alone doesn't capture a report image")
	report.pressed.emit()
	if not headless:
		check(title.is_visible_in_tree() and not game._title_report_card.visible,"awaiting the exact completed title frame before showing the form")
		await RenderingServer.frame_post_draw
		await process_frame
	var photo: PackedByteArray = game._title_report_screenshot
	check(photo.is_empty()==headless and game._title_report_include_photo.disabled==headless,
		"ready graphics produces a game screenshot; headless retains a text-only draft")
	check(game._title_report_card.is_visible_in_tree() and not title.visible and not game.started
		and game._title_report_note.has_focus(),"Report Issue opens the writer without starting a run")
	game._submit_title_report(false)
	check(game._title_report_feedback.text.begins_with("Write a description"),"empty reports are rejected")
	var description := "The title menu overlaps.\nSecond line: café and the build label."
	game._title_report_note.text = description
	game._title_report_card.get_node("ExportTitleReport").pressed.emit()
	var files := DirAccess.get_files_at(game._playtest_folder)
	check(files.size()==1,"the title can export even without recorded gameplay")
	if files.size()==1:
		var path: String = game._playtest_folder.path_join(files[0])
		var payload: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		check(payload is Dictionary and payload.version==game.version and payload.source=="title_screen"
			and payload.important_notes[0].description==description and payload.timeline.size()==1
			and not payload.timeline[0].has("position_m") and payload.has("frame")==(not headless),
			"export has the full typed description and build, not previous gameplay")
		if not headless and payload.has("frame"):
			var bytes := Marshalls.base64_to_raw(payload.frame.data)
			var decoded := Image.new()
			check(bytes==photo and bytes.size()<=Reporter.TITLE_MAX_JPEG_BYTES and decoded.load_jpg_from_buffer(bytes)==OK
				and maxi(decoded.get_width(),decoded.get_height())<=Reporter.TITLE_MAX_EDGE,
				"export includes exactly the bounded JPEG taken before the title form appeared")
		DirAccess.remove_absolute(path)
	if not headless:
		game._title_report_include_photo.set_pressed_no_signal(false)
		game._title_report_card.get_node("ExportTitleReport").pressed.emit()
		var opted_out := DirAccess.get_files_at(game._playtest_folder)
		check(opted_out.size()==1,"unchecked screenshot still exports the report")
		if opted_out.size()==1:
			var path: String = game._playtest_folder.path_join(opted_out[0])
			var payload: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			check(not payload.has("frame") and payload.important_notes[0].description==description,
				"privacy checkbox excludes all image bytes but keeps the written report")
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(game._playtest_folder)
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	game._input(escape)
	check(title.visible and report.has_focus() and game._title_report_note.text.is_empty() and game._title_report_screenshot.is_empty(),
		"Escape cancels the draft and restores title focus")
	var fixture := Image.create_empty(1300,730,false,Image.FORMAT_RGB8)
	fixture.fill(Color("#bbaacc"))
	var fixture_jpeg := Reporter.encode_title_screenshot(fixture)
	var fixture_data := Reporter.title_report("0.561.0",description,fixture_jpeg)
	var fixture_decoded := Image.new()
	check(not fixture_jpeg.is_empty() and fixture_jpeg.size()<=Reporter.TITLE_MAX_JPEG_BYTES
		and fixture_decoded.load_jpg_from_buffer(Marshalls.base64_to_raw(fixture_data.frame.data))==OK
		and maxi(fixture_decoded.get_width(),fixture_decoded.get_height())==Reporter.TITLE_MAX_EDGE,
		"the actual encoder writes bounded valid JPEG bytes and the local report uses its existing frame schema")
	title.update_campaign(true,true)
	check(play.text.begins_with("CONTINUE") and title.buttons["TitleClearSave"].visible,"existing campaign is represented as Continue with a separate clear action")
	# Packaged Windows adds an updater row; include it in the worst-case
	# vertical layout even when this regression runs on a Linux worker.
	if not title.buttons.has("TitleUpdates"):
		var updater := Button.new()
		updater.name = "TitleUpdates"
		updater.text = "CHECK FOR UPDATES"
		title._style_button(updater,false)
		title.actions.add_child(updater)
		title.buttons["TitleUpdates"] = updater
	for viewport: Vector2 in [Vector2(1152,648),Vector2(648,1152),Vector2(648,648),Vector2(864,648),Vector2(320,640),Vector2(400,480),Vector2(640,320),Vector2(640,160),Vector2(2520,1080)]:
		for face: String in ["Georgia","Liberation Serif","DejaVu Serif"]:
			var font := SystemFont.new()
			font.font_names = PackedStringArray([face])
			font.font_weight = 900
			title.masthead.add_theme_font_override("font",font)
			title.size = viewport
			title._layout()
			await process_frame
			assert_no_type_overlap(title,viewport,face)
	check(solar.render_view.get_camera_3d().size>=7.44,"camera fits all four bodies at widescreen")

	play.pressed.emit()
	check(game.playing and game.started and not title.is_visible_in_tree(),"Play runs the real campaign callback")
	game._pause(false)
	check(game.menu_card.is_visible_in_tree() and not title.visible and game.play_button.text=="RESUME","Pause retains Resume instead of showing Title")
	game._return_to_title()
	check(title.is_visible_in_tree() and not game.menu_card.visible and not game.playing,"returning from play restores the title")
	game.queue_free()
	await process_frame
	for path: String in ["user://title-test-"+suffix+".cfg","user://title-test-rewards-"+suffix+".cfg"]:
		for ending: String in ["",".pending",".previous"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ending))
	if errors==0:
		print("CRACKSHOT TITLE MENU PASS: four live solar-system bodies, actual Basin survey, measured text bounds, distinct Pause, real setup/navigation, portrait and widescreen")
	quit(int(errors>0))

func check_orbits(solar: SubViewportContainer) -> void:
	var orbital_order: Array[int] = [2,0,3,1]
	var periods: Array[float] = [240.0,330.0,420.0,540.0]
	var prior_orbit := 0.0
	var prior_envelope: float = solar.SUN_RADIUS
	for j in orbital_order.size():
		var i := orbital_order[j]
		var period := periods[j]
		var start: Vector3 = solar.orbit_position(i,0.0)
		var turn: Vector3 = solar.orbit_position(i,period*.50)
		check(start.distance_to(solar.orbit_position(i,period))<.00001
			and (start+turn).length()<.00001 and start.distance_to(solar.orbit_position(i,period*.25))>1.0,
			"each orbit makes precisely one full turn at its own requested period")
		var envelope: float = solar.RING_ENVELOPE if i==1 else solar.bodies[i].mesh.radius
		var radius: float = solar.DISPLAY[i][1]
		# A projection by the stated tilt scales all pair distances by at
		# least ORBIT_Y_SCALE; the bound holds even at unrelated phases.
		check((radius-prior_orbit)*solar.ORBIT_Y_SCALE>prior_envelope+envelope,
			"independent orbits cannot overlap the sun, planets or rings")
		prior_orbit = radius
		prior_envelope = envelope
		var inside := true
		for step in 720:
			var position: Vector3 = solar.orbit_position(i,period*step/720.0)
			inside = inside and absf(position.x)+envelope<solar.FRAME_HALF_EXTENT.x
			inside = inside and absf(position.y)+envelope<solar.FRAME_HALF_EXTENT.y
		check(inside,"all 720 orbit samples, including rings, fit the responsive camera")

func assert_no_type_overlap(title: Panel, viewport: Vector2, face: String) -> void:
	var bounds := Rect2(Vector2.ZERO,viewport)
	var rects: Array[Rect2] = []
	for item: Control in [title.chapter,title.masthead,title.context,title.status,title.actions,title.build,title.caption,title.detail]:
		if not item.visible:
			continue
		var rect := Rect2(item.position,item.size*item.scale)
		check(is_equal_approx(item.scale.x,item.scale.y) and item.scale.x>0.0,"uniform title scale")
		check(bounds.encloses(rect),"text/action is inside %s with %s: %s"%( [viewport,face,item.text if item is Label else item.name]))
		for prior in rects:
			check(not prior.intersects(rect),"title text and actions do not overlap at %s with %s: %s vs %s"%[viewport,face,prior,rect])
		rects.append(rect)
	var masthead_rect := Rect2(title.masthead.position,title.masthead.size*title.masthead.scale)
	var solar_rect := Rect2(title.solar.position,title.solar.size*title.solar.scale)
	var camera: Camera3D = title.solar.render_view.get_camera_3d()
	var target: Vector2i = title.solar.render_view.size
	var conversion := viewport/Vector2(target)
	var action_rect := Rect2(title.actions.position,title.actions.size*title.actions.scale)
	check(solar_rect==bounds,"the live background fills the entire window, independent of UI scale")
	check(target.x<=1920 and target.y<=1200,"the background obeys its render pixel budget")
	check(title.solar.get_index()<title.veil.get_index() and title.veil.get_index()<title.masthead.get_index(),
		"contrast scrim renders between backdrop and wordmark, without blocking inputs")
	var framed := true
	for i in title.solar.bodies.size():
		var envelope: float = title.solar.RING_ENVELOPE if i==1 else title.solar.bodies[i].mesh.radius
		var period: float = title.solar.DISPLAY[i][3]
		for step in 72:
			var point: Vector3 = title.solar.orbit_position(i,period*step/72.0)
			var corner := Vector3(envelope,envelope,0)
			var upper := camera.unproject_position(point+Vector3(-corner.x,corner.y,0))*conversion
			var lower := camera.unproject_position(point+Vector3(corner.x,-corner.y,0))*conversion
			var body_rect := Rect2(upper,lower-upper)
			framed = framed and bounds.encloses(body_rect) and not masthead_rect.intersects(body_rect) and not action_rect.intersects(body_rect)
	check(framed,"every full orbit fits, including rings, without crossing title controls at %s"%viewport)
	check(action_rect.end.y<title.build.position.y,"actions leave room for build info")
	for button: Button in title.buttons.values():
		if button.visible:
			var button_rect := Rect2(title.actions.position+button.position*title.actions.scale,
				button.size*title.actions.scale)
			# Container pixel rounding can extend a scaled row by a fraction
			# of a pixel; retain a strict subpixel tolerance, not a row margin.
			check(action_rect.grow(.5).encloses(button_rect),"every visible action remains inside its column")
	if viewport.x>=648.0 and viewport.y>=648.0:
		check(title.actions.scale.is_equal_approx(Vector2.ONE),"desktop restores normal size")
	else:
		var expected_canvas := Vector2(1152,648) if viewport.x/viewport.y>=1.22 else (Vector2(648,1152) if viewport.x/viewport.y<.75 else Vector2(648,648))
		var expected_scale := minf(viewport.x/expected_canvas.x,viewport.y/expected_canvas.y)
		check(is_equal_approx(title.actions.scale.x,expected_scale),"compact title uses a fitted, stable canvas")
