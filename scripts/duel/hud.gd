extends Control

const RYE := preload("res://art/Rye-Regular.ttf")
const GOLD := Color("ffc05b")
const PAPER := Color("fff0cc")
const INK := Color("24171a")
var game
var plain := ThemeDB.fallback_font
var fade := GradientTexture1D.new()

func _ready() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.,.54,1.])
	gradient.colors = PackedColorArray([Color("1a0e19f5"),Color("23111ec2"),Color("190f1800")])
	fade.gradient = gradient
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	queue_redraw()

func _text(label: String, at: Vector2, px: int, ink := PAPER, font: Font = RYE) -> void:
	var width := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var start := (at-Vector2(width*.5,0)).round()
	draw_string_outline(font,start,label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color("22131be6"))
	draw_string(font,start,label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func _rule(at: Vector2, length: float) -> void:
	for side in [-1,1]:
		draw_line(at+Vector2(side*11,0),at+Vector2(side*length,0),GOLD,1.5,true)
	draw_colored_polygon(PackedVector2Array([at+Vector2(0,-6),at+Vector2(6,0),at+Vector2(0,6),at+Vector2(-6,0)]),GOLD)

func _draw() -> void:
	var mid := size*.5
	if game.phase in [game.Phase.TITLE,game.Phase.MATCH]:
		_title(mid)
		return
	if get_tree().paused:
		draw_rect(Rect2(Vector2.ZERO,size),Color("170f1dc2"))
		_text("PAUSED",mid,52)
		_text("Tap to resume" if game.touch else "Click to resume",mid+Vector2(0,48),21,GOLD,plain)
		return
	var center := Vector2(mid.x,0)
	draw_rect(Rect2(mid.x-212,0,424,60),Color("20151ce0"))
	draw_line(center+Vector2(-212,60),center+Vector2(212,60),GOLD,2.)
	_text("YOU",center+Vector2(-158,37),18)
	_text("MARSHAL",center+Vector2(150,37),17)
	_text("R %d" % game.round_number,center+Vector2(0,37),19,GOLD)
	for i in 3:
		for side in [-1,1]:
			var p := center+Vector2(side*(46+i*21),30)
			draw_circle(p,6.,GOLD if i<(game.wins if side<0 else game.losses) else Color("59434a"))
			draw_arc(p,6.,0,TAU,20,PAPER,1.,true)
	if game.phase==game.Phase.RESULT:
		var won: bool = game.won_round
		draw_rect(Rect2(0,mid.y-69,size.x,138),Color("23141cce"))
		_text("ROUND WON" if won else "ROUND LOST",mid+Vector2(0,2),46,GOLD if won else PAPER)
		_text(game.result,mid+Vector2(0,42),20,PAPER,plain)
		return
	for i in 4:
		var dir := Vector2.RIGHT.rotated(i*PI/2)
		draw_line(mid+dir*5,mid+dir*12,INK,4.,true)
		draw_line(mid+dir*5,mid+dir*12,PAPER,2.,true)
	draw_circle(mid,1.6,PAPER)
	if game.phase==game.Phase.WAIT:
		_text("HOLD FIRE",center+Vector2(0,136),33)
	elif game.elapsed<.72:
		_text("DRAW!",center+Vector2(0,152),64,GOLD)
	else:
		_text("%.1f s" % (10.-game.elapsed),center+Vector2(0,97),20,PAPER,plain)
	var origin := Vector2(76 if game.touch else size.x-98,42 if game.touch else size.y-48)
	var info: Dictionary = game.gun.get_status()
	for i in 6:
		var p := origin+Vector2((i-2.5)*19,0)
		draw_rect(Rect2(p-Vector2(6,12),Vector2(12,24)),INK)
		if i<info.magazine:
			draw_rect(Rect2(p-Vector2(4,10),Vector2(8,16)),GOLD)
			draw_rect(Rect2(p+Vector2(-5,7),Vector2(10,3)),PAPER)
	if info.reloading or info.magazine==0:
		_text("RELOADING" if info.reloading else "RELOAD",origin+Vector2(0,40 if game.touch else -24),17)

func _title(mid: Vector2) -> void:
	var c := Vector2(size.x*.293,mid.y)
	var home: bool = game.phase==game.Phase.TITLE
	draw_texture_rect(fade,Rect2(0,0,size.x*.69,size.y),false)
	_text("C R A C K S H O T",c+Vector2(0,-159),25,GOLD)
	_rule(c+Vector2(0,-133),210)
	_text("QUICKDRAW" if home else ("VICTORY" if game.wins==3 else "DEFEAT"),c+Vector2(0,-47),78)
	_rule(c+Vector2(0,-19),210)
	if home:
		_text("Wait for DRAW!  An early shot loses the round.",c+Vector2(0,29),21,PAPER,plain)
		_text("One hit wins. First to three takes the duel.",c+Vector2(0,60),21,PAPER,plain)
	else:
		_text("YOU   %d     /     %d   MARSHAL" % [game.wins,game.losses],c+Vector2(0,29),24)
		if is_finite(game.best):
			_text("Fastest hit   %d ms" % roundi(game.best*1000),c+Vector2(0,62),21,PAPER,plain)
	var prompt := ("TAP" if game.touch else "CLICK") + (" TO DUEL" if home else " FOR REMATCH")
	var box := Rect2(c+Vector2(-162,103),Vector2(324,60))
	draw_rect(box,GOLD.lightened(.2) if box.has_point(get_local_mouse_position()) else GOLD)
	draw_rect(box.grow(-5),INK,false,1.5)
	var width := RYE.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	draw_string(RYE,c+Vector2(-width*.5,141),prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,22,INK)
	var hints := "Left stick   Move      /      Drag   Look      /      FIRE   Shoot" if game.touch else "WASD   Move      /      LMB   Fire      /      RMB   Aim      /      R   Reload      /      Esc   Pause"
	_text(hints,Vector2(mid.x,size.y-26),17,PAPER,plain)
