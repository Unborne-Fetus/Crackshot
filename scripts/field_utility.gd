extends Control
## Field equipment. This wheel never equips commander rewards or writes saves.

const FLASHLIGHT := 0
const BINOCULARS := 1
const RADIO := 2
const TITLES := ["LIGHT","OPTICS","RADIO"]
const ANGLES := [PI*5.0/6.0,PI/6.0,-PI/2.0]
var selection := FLASHLIGHT
var _motion := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func begin(slot: int) -> void:
	selection = slot
	_motion = Vector2.ZERO
	show()
	queue_redraw()

func choose(slot: int) -> void:
	selection = clampi(slot, FLASHLIGHT, RADIO)
	queue_redraw()

func step(direction: int) -> void:
	choose(posmod(selection+direction,TITLES.size()))

func steer(relative: Vector2) -> void:
	if not visible or not relative.is_finite():
		return
	_motion = (_motion+relative).limit_length(48.0)
	if _motion.length_squared()>100.0:
		var direction := _motion.normalized()
		var best_score := -INF
		for i in ANGLES.size():
			var score := direction.dot(Vector2.from_angle(ANGLES[i]))
			if score>best_score:
				best_score = score
				choose(i)

func _draw() -> void:
	var center := size*0.5
	var font := ThemeDB.fallback_font
	var ring := minf(136.0,minf(size.x,size.y)*.30)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#10152191"))
	draw_circle(center,ring+5.0,Color("#151d29f8"),true,-1,true)
	for i in TITLES.size():
		var angle: float = ANGLES[i]
		var hexagon := PackedVector2Array()
		for step in 25:
			hexagon.append(center+Vector2.from_angle(angle-.99+1.98*float(step)/24.0)*ring)
		for step in 24:
			hexagon.append(center+Vector2.from_angle(angle+.99-1.98*float(step)/23.0)*ring*.29)
		draw_colored_polygon(hexagon,Color("#41525d") if i==selection else Color("#24313a"))
		var at := center+Vector2.from_angle(angle)*ring*.66
		var title: String = TITLES[i]
		draw_string(font,at-Vector2(47.5,-4),title,HORIZONTAL_ALIGNMENT_CENTER,95,15,Color("#eff4f1"))
		draw_arc(center,ring,angle-.99,angle+.99,32,Color("#efd4a0") if i==selection else Color("#566977"),2.3,true)
		if i==RADIO:
			draw_string(font,at+Vector2(-47.5,17),"ONLINE",HORIZONTAL_ALIGNMENT_CENTER,95,9,Color("#efd4a0"))
	draw_string(font,center-Vector2(35,-4),"TOOLS",HORIZONTAL_ALIGNMENT_CENTER,70,11,Color("#efd4a0"))
	draw_string(font,center+Vector2(-120,ring+27),"MOVE TOWARD TOOL • RELEASE TO SELECT",HORIZONTAL_ALIGNMENT_CENTER,240,12,Color("#eff4f1"))
