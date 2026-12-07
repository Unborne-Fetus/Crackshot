extends Control
## Distinct abstract heraldic marks supplement color and text on unlock cards.
const PATTERNS := {
	&"minigun": [Vector2(.12,.18),Vector2(.88,.18),Vector2(.88,.82),Vector2(.12,.82),Vector2(.12,.18)],
	&"rocket": [Vector2(.50,.08),Vector2(.92,.82),Vector2(.08,.82),Vector2(.50,.08)],
	&"grapple": [Vector2(.12,.12),Vector2(.12,.85),Vector2(.50,.50),Vector2(.88,.85),Vector2(.88,.12)],
	&"impulse": [Vector2(.10,.76),Vector2(.32,.32),Vector2(.50,.76),Vector2(.68,.32),Vector2(.90,.76)],
	&"glider": [Vector2(.08,.26),Vector2(.50,.78),Vector2(.92,.26)],
	&"aegis": [Vector2(.12,.20),Vector2(.50,.10),Vector2(.88,.20),Vector2(.78,.65),Vector2(.50,.90),Vector2(.22,.65),Vector2(.12,.20)],
	&"motorcycle": [Vector2(.10,.22),Vector2(.38,.22),Vector2(.38,.78),Vector2(.62,.78),Vector2(.62,.22),Vector2(.90,.22)],
	&"trailblazer": [Vector2(.10,.88),Vector2(.10,.48),Vector2(.48,.48),Vector2(.48,.12),Vector2(.90,.12)],
	&"overdrive": [Vector2(.10,.20),Vector2(.55,.20),Vector2(.90,.50),Vector2(.55,.80),Vector2(.10,.80)],
	&"medweave": [Vector2(.50,.10),Vector2(.90,.50),Vector2(.50,.90),Vector2(.10,.50),Vector2(.50,.10)],
	&"phase": [Vector2(.12,.15),Vector2(.88,.15),Vector2(.12,.85),Vector2(.88,.85)],
}
var identity: StringName = &""
var accent := Color.WHITE

func set_identity(id: StringName,color: Color) -> void:
	identity=id
	accent=color
	queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_RESIZED:
		queue_redraw()

func _draw() -> void:
	if not PATTERNS.has(identity):
		return
	var points := PackedVector2Array()
	for point: Vector2 in PATTERNS[identity]:
		points.append(point*size)
	draw_polyline(points,accent,1.5,true)
