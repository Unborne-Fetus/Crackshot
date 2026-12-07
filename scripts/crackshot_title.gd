extends Panel
## Dedicated front door. Modal content is still the game's real settings
## and credits; this node owns presentation, navigation and menu affordances.

const TERRAIN := preload("res://art/ashfall_title.svg")
const INK := Color("#161116")
const PAPER := Color("#f4e5ca")
const BRASS := Color("#e5ad76")
const SOFT := Color("#bda897")
const HAIRLINE := Color("#63504a")

var viewport_art: TextureRect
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

func build_title(version: String, nav: Dictionary) -> void:
	name = "CrackshotTitle"
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport_art = TextureRect.new()
	viewport_art.name = "AshfallRelayIllustration"
	viewport_art.texture = TERRAIN
	viewport_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	viewport_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	viewport_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(viewport_art)
	veil = ColorRect.new()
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
	caption = _print("01   /   GHOSTLIGHT STOOP RELAY",14,PAPER)
	detail = _print("ASHFALL BASIN    ·    WESTERN FRONTIER",11,SOFT)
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
	var portrait := size.x/ maxf(size.y,1) < 1.12
	var gutter := clampf(size.x*.048,20,92)
	var column := clampf(size.x*.26,236,445)
	var art_x := size.x*.41
	var art_y := gutter
	var art_height := size.y-art_y*2
	var top := maxf(25,size.y*.12)
	if portrait:
		gutter = clampf(size.x*.065,18,52)
		column = size.x-gutter*2
		art_x = gutter
		art_y = maxf(123.0,size.y*.19)
		top = maxf(22.0,size.y*.045)
		art_height = clampf(size.y*.29,70,maxf(70,size.y-art_y-455))
	viewport_art.position = Vector2(art_x,art_y)
	viewport_art.size = Vector2(maxf(1,size.x-art_x-gutter), maxf(1,art_height))
	veil.color = INK
	veil.position = Vector2.ZERO
	veil.size = size
	# Draw solid backing behind the original vector illustration.
	move_child(veil,0)
	var heading_size := roundi(clampf((column+25)*.25 if portrait else (art_x-gutter)*.205,31,105))
	masthead.add_theme_font_size_override("font_size",heading_size)
	chapter.position = Vector2(gutter,top)
	masthead.position = Vector2(gutter-3,top+16)
	var after_logo := top+16+heading_size*1.27
	context.position = Vector2(gutter,after_logo)
	context.visible = not portrait
	var action_y := minf(maxf(after_logo+67, size.y*.40),size.y-392)
	if portrait:
		action_y = art_y+viewport_art.size.y+maxf(30,size.y*.033)
	status.position = Vector2(gutter,action_y-23)
	actions.position = Vector2(gutter,action_y)
	actions.size.x = column
	actions.add_theme_constant_override("separation",5 if portrait else 7)
	for row: Button in buttons.values():
		row.custom_minimum_size.y = (52 if portrait else 48) if row==play else (42 if portrait else 34)
	build.position = Vector2(gutter,size.y-36)
	caption.visible = not portrait
	detail.visible = not portrait
	caption.position = viewport_art.position+Vector2(38,viewport_art.size.y-83)
	detail.position = caption.position+Vector2(0,23)
