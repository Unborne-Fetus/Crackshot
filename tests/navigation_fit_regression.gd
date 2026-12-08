extends RefCounted
## Shared portrait and landscape guidance geometry assertions.
const Atlas := preload("res://scripts/basin_atlas.gd")

static func check_modal_fit(game: Node,check: Callable) -> void:
	var panels: Array[Panel] = [game.graphics_card,game.options_card,
		game._jukebox_card,game._playtest_card,game._title_report_card,game.clear_card]
	for optional: Panel in [game._playtest_stream_card,game._playtest_stream_clear_card]:
		if is_instance_valid(optional):
			panels.append(optional)
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(1512,648),Vector2(590,920),
		Vector2(320,640),Vector2(640,320),Vector2(1152,2045)]:
		game._layout_graphics_for(viewport_size)
		for panel: Panel in panels:
			if not is_instance_valid(panel):
				check.call(false,"expected centered modal exists")
				continue
			var extent: Vector2 = panel.size*panel.scale
			check.call(extent.x<=viewport_size.x*.92+.1 and extent.y<=viewport_size.y*.92+.1,
				str(panel.name)+": modal fits "+str(viewport_size))
			check.call(panel.pivot_offset.is_equal_approx(panel.size*.5),
				str(panel.name)+": modal scales about its center")
			check.call(panel.scale.x>0.0 and is_equal_approx(panel.scale.x,panel.scale.y),
				str(panel.name)+": aspect ratio and visibility are preserved")
		var rail: Panel = game.menu_card
		var rail_extent := rail.size*rail.scale
		check.call(rail.anchor_right==1.0 and rail.anchor_left==1.0
			and rail.pivot_offset.is_equal_approx(Vector2(rail.size.x,rail.size.y*.5))
			and rail_extent.x-rail.offset_right<=viewport_size.x+.1
			and rail_extent.y<=viewport_size.y+.1,
			"pause rail scales about its right edge and stays in the viewport")
	game._layout_graphics_for(Vector2(1152,648))
	for panel: Panel in panels:
		if is_instance_valid(panel) and panel.size.x<=1152*.92 and panel.size.y<=648*.92:
			check.call(panel.scale.is_equal_approx(Vector2.ONE),str(panel.name)+": desktop size restores")
	game._update_graphics_layout()
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(360,240),Vector2(120,60),Vector2(64,32),Vector2(24,16),Vector2(1152,2045),Vector2(1152,648)]:
		game._layout_credits_for(viewport_size)
		game._layout_changelog_for(viewport_size)
		game._layout_playtest_marker_for(viewport_size)
		for panel: Panel in [game._credits_card,game._changelog_card,game._playtest_marker_editor]:
			var extent: Vector2 = panel.size*panel.scale
			check.call(extent.x<=viewport_size.x+.1 and extent.y<=viewport_size.y+.1,
				str(panel.name)+": extreme compact modal stays inside viewport")
			check.call(panel.pivot_offset.is_equal_approx(panel.size*.5) and panel.scale.x>0.0
				and is_equal_approx(panel.scale.x,panel.scale.y),str(panel.name)+": centered uniform scale")
			if viewport_size==Vector2(1152,648):
				check.call(panel.scale.is_equal_approx(Vector2.ONE),str(panel.name)+": desktop scale restores")
	game._update_credits_layout()
	game._update_changelog_layout()
	game._update_playtest_marker_layout()
	if not is_instance_valid(game._bunk_rest_choice):
		game._build_pod_rest_ui()
	var pod: Panel = game._bunk_rest_choice
	var cancel: Button = game._bunk_cancel
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(320,640),Vector2(200,480),Vector2(640,160),Vector2(120,60)]:
		game._layout_pod_rest_for(viewport_size)
		var extent := pod.size*pod.scale
		check.call(extent.x<=viewport_size.x*.92+.1 and extent.y<=viewport_size.y*.92+.1,
			"rest selection fits the viewport")
		check.call(pod.pivot_offset.is_equal_approx(pod.size*.5),"rest selection remains centered")
		var cancel_extent := cancel.size*cancel.scale
		var bottom := viewport_size.y+cancel.offset_top+cancel.pivot_offset.y+cancel_extent.y*.5
		check.call(cancel_extent.x<=viewport_size.x*.92+.1 and bottom<=viewport_size.y
			and bottom-cancel_extent.y>=0.0,"cancel rest stays within the viewport")
		check.call(is_equal_approx(cancel.scale.x,cancel.scale.y),"cancel preserves its aspect ratio")
	game._layout_pod_rest_for(Vector2(1152,648))
	check.call(pod.scale.is_equal_approx(Vector2.ONE) and cancel.scale.is_equal_approx(Vector2.ONE)
		and is_equal_approx(cancel.offset_bottom,-30.0),"rest controls return to desktop geometry")
	game._update_pod_rest_layout()

static func check_layout(game: Node,check: Callable) -> void:
	check_modal_fit(game,check)
	var prior_title: String = game.navigation_title.text
	var prior_hint: String = game.navigation_hint.text
	var long_hint := "AIM AT A HUB SURFACE AND HOLD V TO POLISH  /  H: OPTICS  /  E: RADIO  /  ESC: PAUSE  /  N MARK · HOLD N TO DESCRIBE  /  WALK BACK TO ATRIUM"
	var long_title := "FRONTIER NAVIGATION / SURFACE WORKSHOP / ARCHITECTURAL REFERENCE AND MATERIAL GALLERY"
	game._set_navigation_text(long_title,long_hint)
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(590,920),Vector2(1152,2045)]:
		game._layout_navigation_for(viewport_size)
		var label: Label = game.navigation_hint
		var width: float = label.offset_right-label.offset_left
		var height: float = label.offset_bottom-label.offset_top
		var font := label.get_theme_font("font")
		var font_size := label.get_theme_font_size("font_size")
		check.call(width<=viewport_size.x-16.0 and label.autowrap_mode==TextServer.AUTOWRAP_WORD_SMART,
			"long guidance wraps within the available logical canvas")
		check.call(height>=font.get_multiline_string_size(long_hint,HORIZONTAL_ALIGNMENT_CENTER,width,font_size).y,
			"wrapped guidance receives enough vertical space for all lines")
		check.call(label.text==long_hint,"layout retains the complete prompt instead of dropping instructions")
		var title: Label = game.navigation_title
		var title_width: float = title.offset_right-title.offset_left
		var title_height: float = title.offset_bottom-title.offset_top
		check.call(title.text==long_title and title.autowrap_mode==TextServer.AUTOWRAP_WORD_SMART,
			"long destination preserves the entire name")
		check.call(title_height>=title.get_theme_font("font").get_multiline_string_size(
			long_title,HORIZONTAL_ALIGNMENT_CENTER,title_width,title.get_theme_font_size("font_size")).y,
			"destination has enough height for every line")
		check.call(label.offset_top>=title.offset_top+title.size.y*title.scale.y-.1,
			"wrapped title does not overlap directions after visual scaling")
	var prior_title_visible: bool = game.navigation_title.visible
	var prior_hint_visible: bool = game.navigation_hint.visible
	game.navigation_title.show()
	game.navigation_hint.show()
	for viewport_size: Vector2 in [Vector2(640,160),Vector2(200,80),Vector2(120,60),Vector2(1152,648)]:
		game._layout_navigation_for(viewport_size)
		game._layout_reward_notice_for(viewport_size)
		var title: Label = game.navigation_title
		var hint: Label = game.navigation_hint
		var toast: Panel = game._reward_notice
		var title_bottom := title.offset_top+title.size.y*title.scale.y
		var hint_bottom := hint.offset_top+hint.size.y*hint.scale.y
		check.call(title.offset_top>=0.0 and title_bottom<=hint.offset_top+.1 and hint_bottom<=viewport_size.y*.6+.1,
			"compact navigation stack retains all lines without overlap at %s (title bottom %.2f, hint %.2f–%.2f)"%[
				viewport_size,title_bottom,hint.offset_top,hint_bottom])
		check.call(title.size.x*title.scale.x<=viewport_size.x+.1 and hint.size.x*hint.scale.x<=viewport_size.x+.1,
			"compact navigation stays horizontally inside the viewport")
		check.call(toast.offset_top>=hint_bottom and toast.offset_top+toast.size.y*toast.scale.y<=viewport_size.y+.1
			and toast.size.x*toast.scale.x<=viewport_size.x+.1,"reward toast fits below compact directions")
		if viewport_size==Vector2(1152,648):
			check.call(title.scale.is_equal_approx(Vector2.ONE) and hint.scale.is_equal_approx(Vector2.ONE)
				and toast.scale.is_equal_approx(Vector2.ONE),"navigation and reward desktop scales restore: title %s %s, hint %s %s, reward %s %s"%[
					title.size,title.scale,hint.size,hint.scale,toast.size,toast.scale])
	game.navigation_title.visible = prior_title_visible
	game.navigation_hint.visible = prior_hint_visible
	game._set_navigation_text(prior_title,prior_hint)
	game._layout_navigation_for(Vector2(1152,648))

	var atlas_control: Control = game.atlas
	game._layout_atlas_for(Vector2(1152,648))
	var desktop_map: Rect2 = atlas_control._map_rect()
	var previous_cursor: Vector2 = atlas_control._cursor
	for uv: Vector2 in [Vector2(.03,.05),Vector2(.22,.81),Vector2(.5,.5),Vector2(.97,.95)]:
		game._layout_atlas_for(Vector2(1152,648))
		desktop_map = atlas_control._map_rect()
		atlas_control._cursor = desktop_map.position+desktop_map.size*uv
		var original_world: Vector2 = atlas_control._map_point(atlas_control._cursor,desktop_map)
		for resized: Vector2 in [Vector2(640,160),Vector2(200,80),Vector2(120,60),Vector2(24,16),Vector2(320,640),Vector2(1152,648)]:
			game._layout_atlas_for(resized)
			var current_map: Rect2 = atlas_control._map_rect()
			var current_world: Vector2 = atlas_control._map_point(atlas_control._cursor,current_map)
			check.call(current_world.distance_to(original_world)<.05,
				"atlas cursor preserves the selected map coordinate across resize: %s / %s"%[uv,resized])
	atlas_control._cursor = previous_cursor.clamp(Vector2.ZERO,atlas_control.size)
	for viewport_size: Vector2 in [Vector2(640,160),Vector2(200,80),Vector2(120,60),Vector2(24,16)]:
		game._layout_atlas_for(viewport_size)
		var visual := atlas_control.size*atlas_control.scale
		check.call(visual.x<=viewport_size.x+.1 and visual.y<=viewport_size.y+.1
			and atlas_control.pivot_offset.is_equal_approx(atlas_control.size*.5),
			"compact atlas logical canvas fits and stays centered")
		var compact_map: Rect2 = atlas_control._map_rect()
		check.call(compact_map.size.x>0.0 and compact_map.size.y>0.0
			and Rect2(Vector2.ZERO,atlas_control.size).encloses(compact_map),
			"compact atlas retains a drawable map")
		var sample := compact_map.position+compact_map.size*Vector2(.3,.7)
		var mapped: Vector2 = atlas_control._map_point(sample,compact_map)
		check.call(atlas_control._screen(mapped,compact_map).distance_to(sample)<.05,
			"compact atlas preserves map pointer coordinate round trips")
	game._layout_atlas_for(Vector2(1152,648))
	check.call(atlas_control.scale.is_equal_approx(Vector2.ONE) and atlas_control.anchor_left==0.0
		and atlas_control.anchor_right==1.0 and atlas_control.anchor_bottom==1.0,
		"desktop atlas restores full viewport anchoring")
	game._layout_atlas()

	var notice_font := ThemeDB.fallback_font
	for width: float in [575.0,300.0,120.0,24.0]:
		for ui: float in [1.0,2.0,3.0]:
			for message: String in ["FARLIGHT COLONY","FRIENDLY STOP · SELECT TO PIN · A longer location description that should remain complete"]:
				var point_size := roundi(11*ui)
				var space := Rect2(Vector2(30,100),Vector2(width,15.0*ui))
				var detail := Atlas.detail_line_layout(notice_font,message,point_size,space)
				var visual: Rect2 = detail.rect
				var factor: float = detail.factor
				check.call(detail.text==message and factor>0.0 and factor<=1.0,
					"atlas detail retains the full message at uniform scale")
				check.call(visual.position.x>=space.position.x-.1 and visual.position.y>=space.position.y-.1
					and visual.end.x<=space.end.x+.1 and visual.end.y<=space.end.y+.1,
					"atlas detail text fits its measured row")
	for side: float in [575.0,180.0,60.0,12.0]:
		for ui: float in [1.0,2.0,3.0]:
			var label_map := Rect2(Vector2(30,100),Vector2.ONE*side)
			for anchor: Vector2 in [label_map.position,label_map.end,Vector2(label_map.end.x,label_map.position.y),Vector2(label_map.position.x,label_map.end.y),label_map.get_center()]:
				var font_px := roundi(12*ui)
				var label := Atlas.marker_label_layout(label_map,notice_font,anchor,"A VERY LONG FRIENDLY STOP",ui,font_px,125.0*ui,3)
				if String(label.text).is_empty():
					continue
				var at: Vector2 = label.at
				var span := notice_font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x
				check.call(at.x>=label_map.position.x+3.0 and at.x+span<=label_map.end.x-3.0
					and at.y-notice_font.get_ascent(font_px)>=label_map.position.y+3.0
					and at.y+notice_font.get_descent(font_px)<=label_map.end.y-3.0,
					"atlas edge label and outline stay inside map")
				if side==575.0 and ui==1.0 and anchor==label_map.get_center():
					check.call(not String(label.text).is_empty(),"ordinary map markers retain a visible name")
	for side: float in [575.0,498.0,461.0,180.0,60.0]:
		for ui: float in [1.0,2.0,3.0]:
			var footer_map := Rect2(Vector2(30,100),Vector2.ONE*side*ui)
			var canvas_width := footer_map.end.x+30.0
			var footer := Atlas.footer_layout(footer_map,canvas_width,notice_font,ui,"Nearest: A very long settlement name · 12.34 mi")
			var previous_end: float = footer.left+notice_font.get_string_size(footer.near_text,HORIZONTAL_ALIGNMENT_LEFT,-1,footer.near_size).x
			for entry: Dictionary in footer.entries:
				check.call(entry.left>=previous_end+footer.gap-.1,"atlas footer labels maintain their measured separation")
				previous_end=entry.left+entry.width
			check.call(previous_end<=footer.right+.1 and footer.right<=canvas_width-8.0+.1,"atlas footer stays within its measured row")
			if side==575.0 and ui==1.0:
				check.call(footer.entries.size()==3,"desktop atlas retains all legend entries")
			if side<=180.0 or ui>1.0:
				check.call(footer.entries.is_empty(),"compact or portrait atlas prioritizes nearest-location text")
	for side: float in [575.0,498.0,420.0,180.0,60.0]:
		for ui: float in [1.0,2.0,3.0]:
			var header_map := Rect2(Vector2(30,100),Vector2.ONE*side*ui)
			var canvas_width := header_map.end.x+30.0
			var header := Atlas.header_layout(header_map,canvas_width,notice_font,ui,"A VERY LONG REGION NAME")
			var title_end: float = header.title_left+notice_font.get_string_size(header.title,HORIZONTAL_ALIGNMENT_LEFT,-1,header.title_size).x
			var region_end: float = header.region_left+notice_font.get_string_size(header.region,HORIZONTAL_ALIGNMENT_LEFT,-1,header.region_size).x
			check.call(title_end<=header.region_left-header.gap+.1 and region_end<=header.right+.1
				and header.right<=canvas_width-8.0+.1,"atlas heading and region never overlap or exceed their shared row")
			var alone := Atlas.header_layout(header_map,canvas_width,notice_font,ui,"")
			check.call(String(alone.region).is_empty() and alone.gap==0.0,"atlas heading reclaims unused region space")
	for side: float in [498.0,180.0,60.0,12.0,498.0]:
		var map_rect := Rect2(Vector2(20,30),Vector2.ONE*side)
		for message: String in ["PREPARING LANDING","Landing is currently unavailable. Please return to the field and try again."]:
			var preferred := 234.0 if message=="PREPARING LANDING" else 326.0
			var point_size := 15 if preferred==234.0 else 13
			var layout := Atlas.travel_notice_layout(map_rect,notice_font,message,preferred,point_size)
			var visual: Rect2 = layout.rect
			var logical: Vector2 = layout.logical
			var factor: float = layout.factor
			check.call(map_rect.encloses(visual) and visual.get_center().distance_to(map_rect.get_center())<.01
				and factor>0.0,"atlas travel notice remains centered and fully inside the map")
			check.call(logical.x>=notice_font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x+23.0
				and logical.y>=notice_font.get_height(point_size)+15.0,
				"atlas travel notice allocates space for the complete message")
			if side==498.0 and message=="PREPARING LANDING":
				check.call(is_equal_approx(factor,1.0) and is_equal_approx(logical.x,234.0),
					"atlas loading card restores desktop size")
	var map_control: Control = game.minimap
	for mobile: bool in [false,true]:
		for viewport_size: Vector2 in [Vector2(1152,648),Vector2(320,640),Vector2(640,160),Vector2(120,60),Vector2(24,16),Vector2(1152,648)]:
			game._layout_minimap_for(viewport_size,mobile)
			var extent := map_control.size*map_control.scale
			var left := map_control.offset_left if mobile else viewport_size.x+map_control.offset_right-extent.x
			check.call(left>=-.1 and left+extent.x<=viewport_size.x+.1
				and map_control.offset_top>=-.1 and map_control.offset_top+extent.y<=viewport_size.y+.1,
				"minimap stays inside the viewport in desktop and touch modes")
			check.call(is_equal_approx(extent.x,extent.y) and map_control.scale.x>0.0,
				"minimap remains circular and nonempty")
			if viewport_size==Vector2(1152,648):
				check.call(map_control.scale.is_equal_approx(Vector2.ONE)
					and is_equal_approx(map_control.size.x,112.0 if mobile else 160.0)
					and is_equal_approx(map_control.offset_top,46.0 if mobile else 19.0),
					"minimap restores standard desktop or frame-meter-aware touch geometry")
	game._layout_minimap()

	var top_panel: Panel = game.boss_panel
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(320,640),Vector2(640,160),Vector2(120,60),Vector2(24,16),Vector2(1152,648)]:
		game._layout_top_status_panel_for(viewport_size)
		var extent := top_panel.size*top_panel.scale
		var left := viewport_size.x*.5-extent.x*.5
		check.call(left>=-.1 and left+extent.x<=viewport_size.x+.1
			and top_panel.offset_top>=-.1 and top_panel.offset_top+extent.y<=viewport_size.y+.1,
			"top status panel stays inside the viewport")
		check.call(top_panel.scale.x>0.0 and is_equal_approx(top_panel.scale.x,top_panel.scale.y),
			"top status panel retains its aspect ratio")
		if viewport_size==Vector2(1152,648):
			check.call(top_panel.scale.is_equal_approx(Vector2.ONE)
				and is_equal_approx(top_panel.offset_top,16.0),"desktop top status panel restores")
	# Title, corner map, and commander status may all be live at once.
	game._set_navigation_text("GHOSTLIGHT STOOP","PIN  /  NORTH")
	top_panel.show()
	for mobile: bool in [false,true]:
		for viewport_size: Vector2 in [Vector2(1152,648),Vector2(590,920),Vector2(640,160),Vector2(200,80)]:
			game._layout_top_status_panel_for(viewport_size)
			game._layout_navigation_for(viewport_size)
			game._layout_minimap_for(viewport_size,mobile)
			var bar_size := top_panel.size*top_panel.scale
			var bar := Rect2(Vector2((viewport_size.x-bar_size.x)*.5,top_panel.offset_top),bar_size)
			var map_size := map_control.size*map_control.scale
			var map_x := map_control.offset_left if mobile else viewport_size.x+map_control.offset_right-map_size.x
			var map_bounds := Rect2(Vector2(map_x,map_control.offset_top),map_size)
			check.call(not bar.intersects(map_bounds),"visible commander and corner map do not overlap at %s (%s)"%[viewport_size,mobile])
			check.call(game.navigation_title.offset_top>=bar.end.y,"pin starts below the commander bar at %s"%viewport_size)
			check.call(game.navigation_hint.offset_top+game.navigation_hint.size.y*game.navigation_hint.scale.y<=ceilf(viewport_size.y*.6),
				"short windows keep all navigation lines in their reserved space")
	top_panel.hide()
	game._layout_top_status_panel()
	game._set_navigation_text(prior_title,prior_hint)
	game._update_navigation_layout()
	game._layout_minimap()

	var radio: Label = game.radio_status_label
	var status_panel := game.hud.get_node("WeaponPanel") as Panel
	var previous: String = radio.text
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(320,640),Vector2(200,480),Vector2(640,160),Vector2(120,60),Vector2(24,16)]:
		for sample: String in ["","RADIO OFF","J SKIP / DOUBLE J RESTART / HOLD J CHOOSE  •  A VERY LONG FIELD RADIO TRACK TITLE"]:
			radio.text=sample
			game._layout_radio_status_for(viewport_size)
			var width: float = radio.offset_right-radio.offset_left
			var height: float = radio.offset_bottom-radio.offset_top
			var font := radio.get_theme_font("font")
			var point_size := radio.get_theme_font_size("font_size")
			check.call(radio.autowrap_mode==TextServer.AUTOWRAP_WORD_SMART and radio.text==sample,
				"radio readout preserves the full title and instructions")
			check.call(height>=font.get_multiline_string_size(sample,HORIZONTAL_ALIGNMENT_LEFT,width,point_size).y,
				"radio readout allocates room for wrapped text")
			var bottom := viewport_size.y+radio.offset_bottom
			var panel_bottom := viewport_size.y+status_panel.offset_bottom
			var panel_top := panel_bottom-status_panel.size.y*status_panel.scale.y
			check.call(panel_top>=-.1 and panel_bottom<=viewport_size.y+.1
				and status_panel.offset_left+status_panel.size.x*status_panel.scale.x<=viewport_size.x+.1,
				"status card stays inside the compact viewport")
			check.call(bottom<=panel_top+.1 and bottom-radio.size.y*radio.scale.y>=-.1
				and bottom<=viewport_size.y+.1 and radio.offset_left+radio.size.x*radio.scale.x<=viewport_size.x+.1,
				"radio readout grows above the status card without overlap")
			check.call(absf(panel_top-bottom-minf(2.0,viewport_size.y*.02))<.1
				and status_panel.scale.x>0.0 and is_equal_approx(status_panel.scale.x,status_panel.scale.y),
				"status card preserves aspect ratio and the radio gap")
			check.call(radio.scale.x>0.0 and is_equal_approx(radio.scale.x,radio.scale.y),
				"radio text scales uniformly")
	game._layout_radio_status_for(Vector2(1152,648))
	check.call(is_equal_approx(radio.offset_right-radio.offset_left,254.0)
		and radio.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(radio.offset_bottom,-92.0),
		"desktop radio width, scale and margin restore")
	check.call(status_panel.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(status_panel.offset_left,19.0)
		and is_equal_approx(status_panel.offset_bottom,-19.0),"desktop status panel geometry restores")
	var previous_visibility: bool = radio.visible
	game._set_radio_status_text("RADIO STATUS A")
	check.call(not game._set_radio_status_text("RADIO STATUS A"),
		"unchanged radio status does not recalculate text geometry")
	check.call(game._set_radio_status_text("RADIO STATUS B") and radio.visible,
		"changed radio status updates the visible readout")
	check.call(game._set_radio_status_text("") and not radio.visible,
		"empty status hides the readout")
	radio.text=previous
	radio.visible=previous_visibility
	game._layout_radio_status()

	# Exercise the actual updater layout helper even in headless editor runs,
	# where the production Windows updater node is intentionally absent.
	var update_label := Label.new()
	update_label.text = "UPDATE READY   /   INSTALL FROM PAUSE MENU"
	update_label.add_theme_font_size_override("font_size",13)
	update_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.hud.add_child(update_label)
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(320,640),Vector2(640,160),Vector2(120,60),Vector2(24,16),Vector2(1152,648)]:
		game._layout_windows_update_notice_for(update_label,viewport_size)
		var bottom := viewport_size.y+update_label.offset_bottom
		var extent := update_label.size*update_label.scale
		check.call(extent.x<=viewport_size.x+.1 and bottom-extent.y>=-.1 and bottom<=viewport_size.y+.1,
			"update notification stays inside %s (size %s, scale %s, bottom %.2f)"%[
				viewport_size,update_label.size,update_label.scale,bottom])
		check.call(update_label.scale.x>0.0 and is_equal_approx(update_label.scale.x,update_label.scale.y),
			"update notification retains uniform text scale")
		if viewport_size==Vector2(1152,648):
			check.call(update_label.scale.is_equal_approx(Vector2.ONE)
				and is_equal_approx(update_label.offset_bottom,-181.0),"desktop update position restores")
	update_label.free()

	var lift: Label = game.lift_hint
	var previous_lift: String = lift.text
	lift.text="USE / RETURN TO THE MAIN STATION  /  WAIT FOR THE NEXT AVAILABLE LIFT"
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(590,920),Vector2(320,640),Vector2(640,160),Vector2(200,80)]:
		game._layout_lift_hint_for(viewport_size)
		var width: float = lift.offset_right-lift.offset_left
		var height: float = lift.offset_bottom-lift.offset_top
		check.call(width<=viewport_size.x-32.0 and lift.autowrap_mode==TextServer.AUTOWRAP_WORD_SMART,
			"lift instructions stay inside narrow and wide viewports")
		check.call(height>=lift.get_theme_font("font").get_multiline_string_size(
			lift.text,HORIZONTAL_ALIGNMENT_CENTER,width,lift.get_theme_font_size("font_size")).y,
			"lift hint reserves height for all wrapped lines")
		var top := viewport_size.y*.5+lift.offset_top
		check.call(top>=-.1 and top+height*lift.scale.y<=viewport_size.y+.1,"lift text remains vertically visible")
		if viewport_size.y>=640:
			check.call(lift.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(lift.offset_top,110.0),"lift desktop position restores")
	lift.text=previous_lift
	game._update_lift_hint_layout()

	var dialogue: Label = game._frontier_dialogue
	var previous_dialogue: String = dialogue.text
	dialogue.text="FRONTIER CITIZEN\nThe station is a long way from the gallery, and the old route is closed today. Visit the market to find the new route and ask about the local history."
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(590,920),Vector2(320,640),Vector2(640,160),Vector2(200,80)]:
		game._layout_frontier_dialogue_for(viewport_size)
		var width: float = dialogue.offset_right-dialogue.offset_left
		var height: float = dialogue.offset_bottom-dialogue.offset_top
		check.call(width<=viewport_size.x-32.0,"dialogue fits the viewport width")
		check.call(height>=dialogue.get_theme_font("font").get_multiline_string_size(
			dialogue.text,HORIZONTAL_ALIGNMENT_CENTER,width,dialogue.get_theme_font_size("font_size")).y,
			"dialogue reserves room for all speaker and message lines")
		var top := viewport_size.y+dialogue.offset_top
		var bottom := top+height*dialogue.scale.y
		check.call(top>=-.1 and bottom<=viewport_size.y+.1,"dialogue remains vertically visible")
		check.call(is_equal_approx(bottom,viewport_size.y-minf(84.0,viewport_size.y*.25)),"dialogue retains its bottom margin")
	dialogue.text=previous_dialogue
	game._update_frontier_dialogue_layout()

	var editor: Panel = game._playtest_marker_editor
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(320,640),Vector2(640,160)]:
		game._layout_playtest_marker_for(viewport_size)
		var extent := editor.size*editor.scale
		check.call(extent.x<=viewport_size.x-24.0 and extent.y<=viewport_size.y-24.0,
			"report editor fits narrow and short viewports")
		check.call(editor.pivot_offset.is_equal_approx(editor.size*.5),"report editor scales about its center")
	game._update_playtest_marker_layout()

	var feedback: Label = game._playtest_marker_hint
	var old_feedback: String = feedback.text
	feedback.text="NO ACTIVE PLAYTEST RECORDING"
	for viewport_size: Vector2 in [Vector2(1152,648),Vector2(320,640),Vector2(200,480),Vector2(640,160),Vector2(200,80)]:
		game._layout_playtest_hint_for(viewport_size)
		var width := feedback.offset_right-feedback.offset_left
		var height := feedback.offset_bottom-feedback.offset_top
		check.call(width<=viewport_size.x-32.0 and height>=feedback.get_theme_font("font").get_multiline_string_size(
			feedback.text,HORIZONTAL_ALIGNMENT_CENTER,width,feedback.get_theme_font_size("font_size")).y,
			"status feedback fits and wraps on narrow screens")
		check.call(feedback.offset_top>=-.1 and feedback.offset_top+height*feedback.scale.y<=viewport_size.y+.1,
			"status feedback remains vertically visible")
		if viewport_size.y>=480:
			check.call(is_equal_approx(feedback.offset_top,115.0) and feedback.scale.is_equal_approx(Vector2.ONE),"status feedback preserves its normal anchor")
	feedback.text=old_feedback
	game._update_playtest_hint_layout()
