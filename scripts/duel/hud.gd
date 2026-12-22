extends Control
## Menus and live HUD share the same logical canvas and input rectangles.
const RYE := preload("res://art/Rye-Regular.ttf")
const BOLD := preload("res://art/BarlowCondensed-Bold.ttf")
const TYPE := preload("res://art/BarlowCondensed-SemiBold.ttf")
const GOLD := Color("ffbb57")
const PAPER := Color("fff2d9")
const SOFT := Color("ccc4ba")
const INK := Color("121620")
const RED := Color("ff765a")
const DIM := Color("9b999f")
const BACK := Color("0e1019ec")
const RULE := Color("f5dfbf44")
var game
var cursor := 0
var buttons: Array[Dictionary] = []
var fade := GradientTexture1D.new()
var page_age := 0.
var x := 0.
var y := 0.
var w := 0.
var ui_scale := 1.
var hover_dir := 1

func _ready() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.,.38,.7,1.])
	gradient.colors = PackedColorArray([Color("090d15fe"),Color("10101aeb"),Color("150e1a87"),Color("190f1800")])
	fade.gradient = gradient
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(delta: float) -> void:
	page_age += delta
	queue_redraw()

func reset_cursor() -> void:
	cursor = 0
	buttons.clear()
	page_age = 0.
	queue_redraw()

func current_action() -> String:
	return buttons[cursor].id if cursor>=0 and cursor<buttons.size() else ""

func move_cursor(step: int) -> void:
	if not buttons.is_empty():
		cursor = posmod(cursor+step,buttons.size())
		game.gun.play_menu_tone()

func hover(point: Vector2) -> void:
	for i in buttons.size():
		var rect: Rect2 = buttons[i].rect
		if rect.has_point(point):
			hover_dir = -1 if buttons[i].adjust and point.x<rect.position.x+rect.size.x*.66 else 1
			cursor = i
			return

func action_at(point: Vector2) -> String:
	hover(point)
	if current_action()!="" and buttons[cursor].rect.has_point(point):
		return current_action()
	return ""

func _text(label: String, at: Vector2, px: int, tint := PAPER, font: Font = TYPE, align := 0., shadow := false) -> void:
	var p := at
	if align!=0.:
		p.x -= font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*align
	if shadow:
		draw_string_outline(font,p.round(),label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color("140f19bf"))
	draw_string(font,p.round(),label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _star(at: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(at+Vector2.UP.rotated(TAU*i/10.)*r*(1. if i%2==0 else .44))
	draw_colored_polygon(points,color)

func _diamond(at: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,at+Vector2.DOWN*r,at+Vector2.LEFT*r]),color)

func _row(id: String, label: String, top: float, value := "", primary := false, adjust := false, left := 0., width := 0., height := 48.) -> void:
	var rect := Rect2(x+left,y+top,width if width>0. else w,height)
	var focus := buttons.size()==cursor
	buttons.append({"rect":Rect2(rect.position*ui_scale,rect.size*ui_scale),"id":id,"adjust":adjust})
	var c := rect.position+Vector2(0,height*.5)
	var end := c.x+rect.size.x
	var bg := Color("1a1e29be")
	if focus:
		bg = GOLD if primary else Color("795034bc")
	elif primary:
		bg = Color("b9763d")
	var fg := INK if primary else PAPER
	draw_rect(rect,bg)
	draw_line(rect.position+Vector2.DOWN*height,rect.end,RULE)
	if focus:
		draw_rect(Rect2(rect.position,Vector2(4,height)),PAPER if primary else GOLD)
	var indent := 19. if not focus else 25.
	_text(label,c+Vector2(indent,8),24 if primary else 21,fg,BOLD)
	if adjust:
		_text("‹",Vector2(end-158,c.y+8),26,GOLD,BOLD,.5)
		_text(value,Vector2(end-92,c.y+7),20,PAPER,TYPE,.5)
		_text("›",Vector2(end-24,c.y+8),26,GOLD,BOLD,.5)
	elif value!="":
		_text(value,Vector2(end-18,c.y+6),17,fg if primary else SOFT,TYPE,1.)
	elif primary or focus:
		draw_polyline(PackedVector2Array([Vector2(end-30,c.y-6),Vector2(end-24,c.y),Vector2(end-30,c.y+6)]),fg,2.,true)

func _time(ms: int) -> String:
	return "%d ms" % ms if ms>0 else "—"

func _draw() -> void:
	buttons.clear()
	if game.screen=="":
		_gameplay()
		return
	var paused := get_tree().paused
	if paused:
		draw_rect(Rect2(Vector2.ZERO,size),Color("0d101bda"))
	else:
		if size.x<size.y:
			draw_rect(Rect2(Vector2.ZERO,size),Color("080b142c"))
		else:
			draw_texture_rect(fade,Rect2(0,0,maxf(860.,size.x*.77),size.y),false)
	ui_scale = clampf(minf(size.x/594.,size.y/655.),1.,1.94)
	var space := size/ui_scale
	var compact := space.x<890.
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*ui_scale)
	if compact and not paused:
		draw_rect(Rect2(Vector2.ZERO,space),Color("09132072"))
	x = (space.x-482.)*.5 if paused or compact else clampf(space.x*.068,58.,144.)
	w = 482.
	y = (space.y-648.)*(.88 if compact and not paused else .5)
	if not game.ledger.settings.motion:
		x -= 9.*(1.-smoothstep(0.,.19,page_age))
	match game.screen:
		"home": _home()
		"trail": _trail()
		"brief": _brief()
		"options": _options()
		"how": _how()
		"records": _records()
		"pause": _pause_menu()
		"match": _match()
	if game.capture_failed:
		_text("Click again to enable mouse capture.",Vector2(x,y+609),19,RED,TYPE,0.,true)
	elif not game.ledger.saved:
		_text("Local save unavailable",Vector2(x,y+609),19,RED)
	elif not game.touch:
		_text("↑ ↓   SELECT       ENTER   CONFIRM"+("       ESC   BACK" if not game.screen in ["home","pause"] else ""),Vector2(x,y+611),15,DIM)
	draw_set_transform(Vector2.ZERO)
	if not paused and not compact:
		var corner := Vector2(size.x-48,size.y-42)
		_text(game.rival.town.to_upper()+"     /     "+game.rival.name,corner,19,PAPER,BOLD,1.,true)
		draw_line(corner+Vector2(-193,10),corner+Vector2(0,10),GOLD,2.)

func _heading(kicker: String, title: String) -> void:
	_star(Vector2(x+10,y+60),11,GOLD)
	_text(kicker,Vector2(x+32,y+67),19,GOLD,BOLD)
	_text(title,Vector2(x,y+134),50,PAPER,RYE)
	draw_line(Vector2(x,y+158),Vector2(x+w,y+158),RULE,1.)

func _home() -> void:
	var profile = game.ledger
	_star(Vector2(x+11,y+68),13,GOLD)
	_text("Q U I C K D R A W",Vector2(x+38,y+75),22,GOLD,BOLD)
	draw_line(Vector2(x+196,y+69),Vector2(x+w-7,y+69),RULE,1.5)
	_diamond(Vector2(x+w,y+69),4,GOLD)
	_text("CRACKSHOT",Vector2(x-4,y+157),76,PAPER,RYE)
	_text("Wait for DRAW!   One hit wins.   First to three takes the duel.",Vector2(x,y+199),21,SOFT)
	var step: int = profile.unlocked()
	var start := "START CAMPAIGN" if profile.medal_count()==0 else "CONTINUE"
	if profile.stars[4]>0:
		start = "REPLAY FINALE"
	_row("continue",start,233,"0%d   /   05"%(step+1),true,false,0,0,58)
	_row("trail","BOUNTY BOARD",298,"%d / 15 STARS"%profile.medal_count())
	_row("quick","QUICK DUEL",353,"CHOOSE RIVAL")
	_row("drill","DRAW DRILL",408,"5 DRAWS",false,false,0,236)
	_row("streak","SURVIVAL",408,"1 LIFE",false,false,246,236)
	_row("records","RECORDS",463,"",false,false,0,153)
	_row("how","HOW TO PLAY",463,"",false,false,163,159)
	_row("options","OPTIONS",463,"",false,false,332,150)
	_text(profile.rank_name(),Vector2(x,y+562),20,GOLD,BOLD)
	_text("FASTEST HIT     "+_time(profile.stats.fastest),Vector2(x+w,y+562),19,PAPER,TYPE,1.)

func _trail() -> void:
	_heading("C A M P A I G N","Bounty Board")
	for i in game.RIVALS.size():
		var rival: Dictionary = game.RIVALS[i]
		var at: float = 181.+i*60.
		if i>game.ledger.unlocked():
			_text("0%d      %s"%[i+1,rival.name],Vector2(x+20,y+at+34),21,DIM,BOLD)
			_text("LOCKED",Vector2(x+w-18,y+at+33),17,DIM,TYPE,1.)
		else:
			_row("stage_"+str(i),"0%d      %s"%[i+1,rival.name],at," ",false,false,0,0,54)
			_text(_time(game.ledger.splits[i]),Vector2(x+270,y+at+33),18,SOFT,TYPE,.5)
			for j in 3:
				_star(Vector2(x+w-88+j*30,y+at+27),11,GOLD if j<game.ledger.stars[i] else Color("656068"))
	_text("Earn a star for victory, a sweep and a fast hit.",Vector2(x,y+507),21,SOFT)
	_row("back","BACK",536)

func _brief() -> void:
	var entry: Dictionary = game.rival
	var mode: int = game.mode
	var title: String = ["WANTED","QUICK DUEL","DRAW DRILL","SURVIVAL"][mode]
	_heading(title,entry.name if mode<2 else ("Deadeye" if mode==2 else "Last Stand"))
	if mode<2:
		_text(entry.tag+"    /    "+entry.town,Vector2(x,y+203),28,GOLD,BOLD)
		_text(entry.tip,Vector2(x,y+248),20,PAPER)
		_text("Three rounds to win. Shooting early costs the round.",Vector2(x,y+278),20,SOFT)
		if mode==game.Mode.TRAIL:
			_text("BONUS STARS     3–0 sweep    /    Hit in %d ms"%entry.goal,Vector2(x,y+354),19,GOLD,BOLD)
		else:
			_row("rival","OPPONENT",319,entry.name,false,true)
	else:
		var lines := ["Five signals. Try to land a hit on every draw.","Copper moves after two rounds and never fires back.","Win all five to record your average hit time."] if mode==2 else ["One life. One round against each rival.","Win to face the next gunslinger. Each lap gets faster.","Lose a round and the streak ends."]
		for i in lines.size():
			_text(lines[i],Vector2(x,y+216+i*39),22,PAPER)
	if mode!=game.Mode.DRILL:
		_row("set_difficulty","DIFFICULTY",392,game.ledger.OPTIONS.difficulty[game.ledger.settings.difficulty],false,true)
	_row("play","START",460,"",true,false,0,0,57)
	_row("back","BACK",527)

func _options() -> void:
	_heading("P R E F E R E N C E S","Options")
	var i := 0
	for key in game.ledger.settings:
		if key=="difficulty" and get_tree().paused:
			continue
		_row("set_"+key,key.to_upper(),174+i*51.,game.ledger.OPTIONS[key][game.ledger.settings[key]],false,true,0,0,46)
		i+=1
	_row("back","DONE",536)

func _how() -> void:
	_heading("F I E L D   G U I D E","How to Play")
	var lines := [
		["01    HOLD FIRE","Aim at the chest. Fire before the cue and you lose."],
		["02    DRAW!","Fire on the chime. One clean hit wins the round."],
		["03    DODGE","Move when the barrel glints. Missed? Fire again."],
		["CONTROLS","WASD   Move      Shift   Sprint      C   Slide      Q   Dash"],
		["PISTOL","Left click   Fire      Right click   Aim      R   Reload      I   Inspect"]]
	if game.touch:
		lines[3][1] = "Use the left stick to move. Drag on the right to look."
		lines[4][1] = "Tap FIRE to shoot. Hold AIM to zoom. Tap LOAD to reload."
	for i in lines.size():
		_text(lines[i][0],Vector2(x,y+200+i*70),19,GOLD,BOLD)
		_text(lines[i][1],Vector2(x,y+228+i*70),20,PAPER)
	_row("back","BACK",536)

func _records() -> void:
	_heading("C A R E E R    /    "+game.ledger.rank_name(),"Records")
	var stats: Dictionary = game.ledger.stats
	var rows := [["Bounty stars","%d / 15"%game.ledger.medal_count()],["Duels won","%d / %d"%[stats.wins,stats.played]],["Fastest hit",_time(stats.fastest)],["Best drill average",_time(stats.drill)],["Best survival streak",str(stats.streak)],["Shot accuracy","%d%%"%roundi(100.*stats.hits/maxi(1,stats.shots))],["False starts",str(stats.fouls)]]
	for i in rows.size():
		var p := Vector2(x,y+202+i*48)
		_text(rows[i][0],p,22,SOFT)
		_text(rows[i][1],p+Vector2.RIGHT*w,23,PAPER,BOLD,1.)
		draw_line(p+Vector2(0,13),p+Vector2(w,13),RULE)
	_row("back","BACK",536)

func _pause_menu() -> void:
	_heading("T I M E   O U T","Paused")
	_row("resume","RESUME",211,"",true,false,0,0,58)
	_row("restart","RESTART MATCH",283)
	_row("options","OPTIONS",343)
	_row("how","HOW TO PLAY",403)
	_row("home","MAIN MENU",463)

func _match() -> void:
	var victory: bool = game.wins==3
	var headline := "Victory" if victory else "Defeat"
	var sub := "YOU    %d   –   %d    %s"%[game.wins,game.losses,game.rival.name]
	if game.mode==game.Mode.DRILL:
		headline = "Drill Results"
		sub = "%d / 5 HITS     •     %s"%[game.wins,"NEW BEST" if game.new_record else ("COMPLETE" if game.wins==5 else "TRY FOR FIVE")]
	elif game.mode==game.Mode.STREAK:
		headline = "Run Over"
		sub = "%d WINS     •     %s"%[game.wins,"NEW RECORD" if game.new_record else "BEST   %d"%game.ledger.stats.streak]
	_heading("D U E L   R E P O R T",headline)
	_text(sub,Vector2(x,y+208),28,GOLD,BOLD)
	var stats := [["FASTEST HIT",_time(game.best_ms())],["AVG. HIT",_time(game.average_hit())],["ACCURACY","%d%%"%roundi(100.*game.wins/maxi(1,game.attempts))]]
	for i in 3:
		var p := Vector2(x+i*167,y+260)
		_text(stats[i][0],p,17,SOFT)
		_text(stats[i][1],p+Vector2.DOWN*38,31,PAPER,BOLD)
	if game.mode==game.Mode.TRAIL and victory:
		for j in 3:
			_star(Vector2(x+14+j*36,y+361),14,GOLD if j<game.medals else DIM)
		_text("TRAIL COMPLETE" if game.selected==4 else "BOUNTY CLAIMED",Vector2(x+136,y+369),23,GOLD,BOLD)
	else:
		_text("LAST ROUNDS",Vector2(x,y+355),17,SOFT)
		var last: Array = game.history.slice(maxi(0,game.history.size()-5))
		for i in last.size():
			_text(_time(last[i]) if last[i] else "MISS",Vector2(x+i*95,y+387),20,PAPER if last[i] else RED)
	if game.mode==game.Mode.TRAIL and victory and game.selected<4:
		_row("next","NEXT BOUNTY",439,game.RIVALS[game.selected+1].name,true,false,0,0,56)
	else:
		_row("restart","PLAY AGAIN",439,"",true,false,0,0,56)
	_row("home","MAIN MENU",509)

func _gameplay() -> void:
	var mid := size*.5
	var center := Vector2(mid.x,0.)
	var normal: bool = game.mode in [game.Mode.TRAIL,game.Mode.QUICK]
	var banner := Rect2(mid.x-236.,0,472,62)
	draw_rect(banner,BACK)
	draw_line(banner.position+Vector2.DOWN*62,banner.end,Color("b58349"),1.6)
	_text("YOU",center+Vector2(-169,38),23,PAPER,BOLD,.5)
	_text(game.rival.name,center+Vector2(165,38),22,PAPER,BOLD,.5)
	if normal:
		_text("R %d"%game.round_number,center+Vector2(0,39),24,GOLD,BOLD,.5)
		for i in 3:
			for side in [-1,1]:
				var p := center+Vector2(side*(44+i*23),31)
				_diamond(p,8.,GOLD if i<(game.wins if side<0 else game.losses) else Color("594957"))
	else:
		_text("DRILL   %d / 5"%game.round_number if game.mode==game.Mode.DRILL else "STREAK   %d"%game.wins,center+Vector2(0,38),23,GOLD,BOLD,.5)
	if game.phase==game.Phase.RESULT:
		if game.elapsed<.22:
			if game.won_round:
				for i in 4:
					var angle := Vector2.ONE.normalized().rotated(i*PI/2)
					draw_line(mid+angle*8,mid+angle*18,PAPER,3.,true)
			return
		var top := mid.y+minf(mid.y*.42,129.)
		var rect := Rect2(mid.x-239,top-56,478,115)
		draw_rect(rect,BACK)
		draw_rect(Rect2(rect.position,Vector2(4,115)),GOLD if game.won_round else RED)
		var heading := "ROUND WON" if game.won_round else "ROUND LOST"
		if game.mode==game.Mode.DRILL:
			heading = "ON TARGET" if game.won_round else "MISSED"
		_text(heading,Vector2(mid.x,top-1),37,PAPER,RYE,.5)
		var summary: String = game.result
		if game.won_round:
			summary += "    /    "+_time(game.round_time)
			if game.personal_best:
				summary += "    /    NEW BEST"
		elif game.result=="TOO SOON":
			summary += "    /    WAIT FOR DRAW!"
		else:
			summary += "    /    "+_time(game.round_time)
		if game.first_shot>0 and (not game.won_round or game.round_shots>1):
			summary += "    /    FIRST SHOT   "+_time(game.first_shot)
		_text(summary,Vector2(mid.x,top+35),21,GOLD if game.won_round else RED,BOLD,.5)
		return
	var aim_color: Color = [PAPER,Color("66ffbf"),GOLD][game.ledger.settings.reticle]
	var gap := 5. if not game.gun.aiming else 3.
	for i in 4:
		var dir := Vector2.RIGHT.rotated(i*PI/2)
		draw_line(mid+dir*gap,mid+dir*(gap+7),INK,4.,true)
		draw_line(mid+dir*gap,mid+dir*(gap+7),aim_color,2.,true)
	draw_circle(mid,2.4,INK)
	draw_circle(mid,1.5,aim_color)
	if game.phase==game.Phase.WAIT:
		_text("HOLD FIRE",center+Vector2(0,139),35,PAPER,RYE,.5,true)
		if game.round_number==1 and game.mode!=game.Mode.DRILL and not game.touch:
			_text("LMB   Shoot      /      RMB   Aim      /      Q   Dash      /      Esc   Pause",Vector2(mid.x,size.y-35),18,PAPER,TYPE,.5,true)
		if game.round_number==1:
			var note: String = game.rival.tip if game.mode!=game.Mode.DRILL else "Five draws. No return fire."
			_text(note,center+Vector2(0,173),20,PAPER,TYPE,.5,true)
	elif game.elapsed<.68:
		var rise := 0. if game.ledger.settings.motion else (1.-smoothstep(0.,.16,game.elapsed))*11.
		_text("DRAW!",center+Vector2(0,156+rise),65,GOLD,RYE,.5,true)
	else:
		_text("%.1f s"%(game.clock-game.elapsed),center+Vector2(0,100),22,PAPER,TYPE,.5,true)
	var origin := Vector2(105,45) if game.touch else Vector2(size.x-133,size.y-55)
	var info: Dictionary = game.gun.get_status()
	draw_rect(Rect2(origin+Vector2(-86,-28),Vector2(172,57)),Color("0a0e19c7"))
	for i in 6:
		var p := origin+Vector2((i-2.5)*21,0)
		var color := GOLD if i<info.magazine else Color("6c6564")
		draw_circle(p+Vector2.UP*10,5.,color,true,-1.,true)
		draw_rect(Rect2(p-Vector2(5,10),Vector2(10,19)),color)
		draw_rect(Rect2(p+Vector2(-6,11),Vector2(12,3)),color)
	if info.reloading:
		draw_rect(Rect2(origin+Vector2(-86,28),Vector2(172*info.reload_progress,3)),GOLD)
	if info.reloading or info.magazine==0:
		_text("RELOADING" if info.reloading else "RELOAD",origin+Vector2(0,60 if game.touch else -39),19,PAPER,BOLD,.5,true)
