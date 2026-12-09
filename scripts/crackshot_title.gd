extends Panel
## Dedicated front door. Modal content is still the game's real settings
## and credits; this node owns presentation, navigation and menu affordances.

const SOLAR_SYSTEM := preload("res://scripts/title_solar_system.gd")
const SCRIM := preload("res://shaders/title_solar_scrim.gdshader")
const INK := Color("#161116")
const PAPER := Color("#f4e5ca")
const BRASS := Color("#e5ad76")
const SOFT := Color("#bda897")
const HAIRLINE := Color("#63504a")

var solar: SubViewportContainer
var veil: ColorRect
var masthead: Label
var chapter: Label
var context: Label
var status: Label
var build: Label
var caption: Label
var detail: Label
var actions: VBoxContainer
var play: Button
var buttons: Dictionary = {}

func build_title(version: String, nav: Dictionary, world: Node, confirm_tone: Callable) -> void:
	name = "CrackshotTitle"
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	solar = SOLAR_SYSTEM.new()
	add_child(solar)
	solar.setup(world)
	veil = ColorRect.new()
	veil.name = "SolarReadingScrim"
	var scrim := ShaderMaterial.new()
	scrim.shader = SCRIM
	veil.material = scrim
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	masthead = _print("CRACKSHOT", 90, PAPER)
	masthead.name = "CrackshotWordmark"
	var lettering := SystemFont.new()
	lettering.font_names = PackedStringArray(["Georgia","Liberation Serif","DejaVu Serif"])
	lettering.font_weight = 900
	masthead.add_theme_font_override("font",lettering)
	masthead.add_theme_constant_override("outline_size",1)
	masthead.add_theme_color_override("font_outline_color",Color("#d9bb9a"))
	chapter = _print("ASHFALL BASIN    /    FRONTIER DISPATCH",14,BRASS)
	context = _print("A machine. A frontier. No law but your own.",17,PAPER)
	status = _print("",13,SOFT)
	status.name = "CheckpointStatus"
	build = _print("FIELD BUILD   /   %s"%version,12,SOFT)
	caption = _print("ASHFALL BASIN",14,PAPER)
	detail = _print("PLAYABLE WORLD   /   ORBITAL VIEW",11,SOFT)
	actions = VBoxContainer.new()
	actions.name = "TitleActions"
	actions.add_theme_constant_override("separation",7)
	add_child(actions)
	for key: String in nav:
		var config: Array = nav[key]
		var row := Button.new()
		row.name = key
		row.text = config[0]
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y = 35
		# Only an accepted activation gets the normal menu confirmation.
		row.pressed.connect(confirm_tone)
		row.pressed.connect(config[1])
		_style_button(row,key=="PlayCampaign")
		actions.add_child(row)
		buttons[key] = row
	play = buttons["PlayCampaign"]
	play.custom_minimum_size.y = 48
	resized.connect(_layout)
	_layout()

func update_campaign(has_campaign: bool, can_erase: bool) -> void:
	play.text = "CONTINUE  →" if has_campaign else "NEW GAME  →"
	status.text = "CHECKPOINT AVAILABLE" if has_campaign else "NEW CAMPAIGN  /  AUTOSAVE"
	var erase: Button = buttons["TitleClearSave"]
	erase.visible = can_erase
	_relink()

func _relink() -> void:
	var rows: Array[Button] = []
	for row: Button in buttons.values():
		if row.visible:
			rows.append(row)
	for i in rows.size():
		var row := rows[i]
		var ahead := row.get_path_to(rows[(i+1)%rows.size()])
		var behind := row.get_path_to(rows[(i+rows.size()-1)%rows.size()])
		row.focus_neighbor_bottom = ahead
		row.focus_neighbor_top = behind
		row.focus_next = ahead
		row.focus_previous = behind

func _print(value: String, font_size: int, tone: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tone)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(label)
	return label

func _style_button(button: Button, primary: bool) -> void:
	for draw_name: String in ["normal","hover","pressed","disabled","focus"]:
		var style := StyleBoxFlat.new()
		style.content_margin_left = 14
		style.content_margin_right = 9
		style.set_border_width_all(1)
		style.border_color = HAIRLINE
		style.bg_color = Color("#292025")
		if primary:
			style.bg_color = BRASS
			style.border_color = BRASS
		if draw_name=="hover" or draw_name=="pressed":
			style.bg_color = Color("#483137") if not primary else Color("#ffd39d")
			style.border_color = BRASS
		elif draw_name=="focus":
			style.draw_center = false
			style.set_border_width_all(2)
			style.border_color = PAPER
		elif draw_name=="disabled":
			style.bg_color = Color("#231c21")
		button.add_theme_stylebox_override(draw_name,style)
	for key: String in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(key,INK if primary else PAPER)
	button.add_theme_color_override("font_disabled_color",SOFT)
	button.add_theme_font_size_override("font_size",17 if primary else 14)

func _layout() -> void:
	if not is_instance_valid(actions):
		return
	# Use the normal measured layout at a stable minimum logical size,
	# then fit the complete composition together on compact windows.
	# Scaling only the interface preserves button hit areas and focus
	# navigation without imposing a letterbox on the background.
	var canvas := size
	var factor := 1.0
	if size.x<648.0 or size.y<648.0:
		# Fixed, previously tested aspect ratios prevent an ultra-wide
		# logical canvas from inflating the masthead past the row budget.
		var ratio := size.x/maxf(size.y,1.0)
		canvas = Vector2(1152,648) if ratio>=1.22 else (Vector2(648,1152) if ratio<.75 else Vector2(648,648))
		factor = clampf(minf(size.x/canvas.x,size.y/canvas.y),.001,1.0)
	var origin := (size-canvas*factor)*.5
	var visuals: Array[Control] = [masthead,chapter,context,status,build,caption,detail,actions]
	for visual: Control in visuals:
		visual.scale = Vector2.ONE
	var narrow := canvas.x/ maxf(canvas.y,1) < 1.22
	var gutter := clampf(minf(canvas.x*.046,canvas.y*.065),18,76)
	var art_x := canvas.x*.43 if not narrow else gutter
	var column := (art_x-gutter*1.58) if not narrow else canvas.x-2*gutter
	var art_y := gutter
	var top := clampf(canvas.y*(.053 if narrow else .084),22,84)
	var font_size := 102 if not narrow else mini(84,roundi(canvas.y*.101))
	var font: Font = masthead.get_theme_font("font")
	# A Windows serif and a Linux fallback do not have the same metrics.
	# Fit the actual resolved font, not an estimated character count.
	while font_size>24 and font.get_string_size(masthead.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>column-8:
		font_size -= 1
	masthead.add_theme_font_size_override("font_size",font_size)
	_place_label(chapter,Vector2(gutter,top),column)
	_place_label(masthead,Vector2(gutter,chapter.get_rect().end.y+8),column)
	context.visible = not narrow
	_place_label(context,Vector2(gutter,masthead.get_rect().end.y+9),column)
	_place_label(build,Vector2(gutter,canvas.y-gutter-build.get_combined_minimum_size().y),column)

	var row_gap := 5 if narrow else 6
	var row_height := 36 if narrow else 34
	var play_height := 47
	actions.add_theme_constant_override("separation",row_gap)
	for row: Button in buttons.values():
		row.custom_minimum_size.y = play_height if row==play else row_height
	var max_action_height := play_height+(buttons.size()-1)*(row_height+row_gap)
	if narrow:
		art_y = masthead.get_rect().end.y+13
	var art_height := canvas.y-art_y-gutter if not narrow else minf(canvas.y*.37,build.position.y-art_y-max_action_height-56)
	var art := Rect2(Vector2(art_x,art_y),Vector2(maxf(1,canvas.x-art_x-gutter),maxf(54,art_height)))
	# The full viewport shows deep space. This focus rectangle only frames
	# the celestial bodies so they don't pass under masthead or actions.
	solar.position = Vector2.ZERO
	solar.size = size
	solar.frame_orbits(Rect2(origin+art.position*factor,art.size*factor),narrow)

	var status_y := art.end.y + 14 if narrow else context.get_rect().end.y + 22
	_place_label(status,Vector2(gutter,status_y),column)
	actions.position = Vector2(gutter,status.get_rect().end.y+8)
	actions.size = Vector2(column,actions.get_combined_minimum_size().y)
	var scrim: ShaderMaterial = veil.material
	scrim.set_shader_parameter(&"vertical_menu",narrow)
	scrim.set_shader_parameter(&"art_edge",clampf((origin.x+art.position.x*factor)/maxf(size.x,1.0),.12,.65))
	veil.position = Vector2.ZERO
	veil.size = size

	caption.visible = not narrow
	detail.visible = not narrow
	var art_width := art.size.x-44
	_place_label(caption,art.position+Vector2(22,art.size.y-58),art_width)
	_place_label(detail,Vector2(caption.position.x,caption.get_rect().end.y+3),art_width)
	for visual: Control in visuals:
		visual.position = origin+visual.position*factor
		visual.scale = Vector2.ONE*factor

func _place_label(label: Label, at: Vector2,width: float) -> void:
	label.position = at
	label.size = Vector2(maxf(1,width),label.get_combined_minimum_size().y)
