extends Control
## Two passive tools. This wheel never equips commander rewards or writes saves.

const FLASHLIGHT := 0
const BINOCULARS := 1
var selection := FLASHLIGHT
var _motion := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func begin(slot: int) -> void:
	selection = slot
	_motion = 0.0
	show()
	queue_redraw()

func choose(slot: int) -> void:
	selection = clampi(slot, FLASHLIGHT, BINOCULARS)
	queue_redraw()

func steer(relative: Vector2) -> void:
	if not visible or not relative.is_finite():
		return
	_motion = clampf(_motion+relative.x,-64.0,64.0)
	if absf(_motion) > 10.0:
		choose(FLASHLIGHT if _motion<0.0 else BINOCULARS)

func _draw() -> void:
	var center := size*0.5
	var font := ThemeDB.fallback_font
	var ring := minf(136.0,minf(size.x,size.y)*.30)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#10152191"))
	draw_circle(center,ring+5.0,Color("#151d29f8"),true,-1,true)
	for i in 2:
		var angle := PI if i==FLASHLIGHT else 0.0
		var hexagon := PackedVector2Array()
		for step in 25:
			hexagon.append(center+Vector2.from_angle(angle-1.49+2.98*float(step)/24.0)*ring)
		for step in 24:
			hexagon.append(center+Vector2.from_angle(angle+1.49-2.98*float(step)/23.0)*ring*.29)
		draw_colored_polygon(hexagon,Color("#41525d") if i==selection else Color("#24313a"))
		var at := center+Vector2.from_angle(angle)*ring*.66
		var title := "LIGHT" if i==FLASHLIGHT else "OPTICS"
		draw_string(font,at-Vector2(47.5,-4),title,HORIZONTAL_ALIGNMENT_CENTER,95,15,Color("#eff4f1"))
		draw_arc(center,ring,angle-1.49,angle+1.49,32,Color("#efd4a0") if i==selection else Color("#566977"),2.3,true)
	draw_string(font,center-Vector2(35,-4),"TOOLS",HORIZONTAL_ALIGNMENT_CENTER,70,11,Color("#efd4a0"))
	draw_string(font,center+Vector2(-120,ring+27),"MOVE LEFT / RIGHT • RELEASE TO SELECT",HORIZONTAL_ALIGNMENT_CENTER,240,12,Color("#eff4f1"))
