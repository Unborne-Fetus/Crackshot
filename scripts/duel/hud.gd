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
	var font_size := 24 if primary else 21
	if id=="update":
		while font_size>13 and BOLD.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>rect.size.x-60:
			font_size -= 1
	_text(label,c+Vector2(indent,8),font_size,fg,BOLD)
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
		"confirm_wipe": _confirm_wipe()
		"how": _how()
		"gunsmith": _gunsmith()
		"records": _records()
		"pause": _pause_menu()
		"match": _match()
	if game.capture_failed:
		_text("Click again to enable mouse capture.",Vector2(x,y+609),19,RED,TYPE,0.,true)
	elif game.wipe_message!="" and game.screen=="home":
		_text(game.wipe_message,Vector2(x,y+629),19,GOLD)
	elif not game.ledger.saved and game.screen!="confirm_wipe":
		_text("Local save unavailable",Vector2(x,y+629),19,RED)
	elif not game.touch:
		_text("↑ ↓   SELECT       ENTER   CONFIRM"+("       ESC   BACK" if not game.screen in ["home","pause"] else ""),Vector2(x,y+629),15,DIM)
	draw_set_transform(Vector2.ZERO)
	if not paused and not compact and game.screen!="gunsmith":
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
	_text("Wait for DRAW!   Raise your aim.   First to three wins.",Vector2(x,y+199),21,SOFT)
	var step: int = profile.unlocked()
	var start := "START CAMPAIGN" if profile.medal_count()==0 else "CONTINUE"
	if profile.stars[4]>0:
		start = "REPLAY FINALE"
	_row("continue",start,233,"0%d   /   05"%(step+1),true,false,0,0,58)
	_row("trail","BOUNTY BOARD",298,"%d / 15"%profile.medal_count(),false,false,0,236)
	_row("quick","QUICK DUEL",298,"1 v 1",false,false,246,236)
	_row("crossfire","CROSSFIRE",353,"5 WAVES",false,false,0,236)
	_row("gallery","GALLERY",353,"42 SEC",false,false,246,236)
	_row("drill","DRAW DRILL",408,"5 DRAWS",false,false,0,236)
	_row("streak","SURVIVAL",408,"1 LIFE",false,false,246,236)
	_row("records","RECORDS",463,"",false,false,0,153)
	_row("how","HOW TO PLAY",463,"",false,false,163,159)
	_row("options","OPTIONS",463,"",false,false,332,150)
	_row("gunsmith","GUNSMITH",518,"",false,false,0,153)
	_text(profile.rank_name(),Vector2(x+167,y+549),18,GOLD,BOLD)
	_text("FASTEST HIT     "+_time(profile.stats.fastest),Vector2(x+w,y+549),17,PAPER,TYPE,1.)
	var update: String = game.update_label()
	if update!="":
		_row("update",update,571,"v"+str(ProjectSettings.get_setting("application/config/version")),false,false,0,0,32)

func _gunsmith() -> void:
	var bench = game.gunsmith
	var pick: int = bench.index
	var owned: bool = bench.available(pick)
	if size.aspect()>=1.36:
		_heading("S I X   S H O T S     /     %02d OF 06"%(pick+1),"Gunsmith")
	_row("finish","FINISH",215,bench.NAMES[pick],false,true)
	for i in bench.NAMES.size():
		var p := Vector2(x+35+i*82,y+303)
		var color := Color("566578") if i==0 else Color(bench.COLORS[i][0])
		draw_circle(p,20,INK)
		draw_circle(p,16,color)
		if not bench.available(i):
			_diamond(p,6,INK)
		if pick==i:
			draw_arc(p,23.,0.,TAU,36,GOLD,2.,true)
	_text(bench.GOALS[pick],Vector2(x,y+369),24,GOLD if owned else PAPER,BOLD)
	_text("Cosmetic only. All finishes use the same six-shot pistol.",Vector2(x,y+399),19,SOFT)
	if owned:
		_row("equip","EQUIPPED" if pick==game.ledger.finish else "EQUIP",452,"",true)
	else:
		_text("LOCKED",Vector2(x+16,y+484),22,DIM,BOLD)
	_row("back","BACK",513)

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
	var title: String = ["WANTED","QUICK DUEL","DRAW DRILL","SURVIVAL","CROSSFIRE","SHOOTING GALLERY"][mode]
	_heading(title,[entry.name,entry.name,"Deadeye","Last Stand","Crossfire","High Score"][mode])
	if mode==game.Mode.TRAIL:
		_text(entry.tag+"    /    "+entry.town,Vector2(x,y+203),28,GOLD,BOLD)
		_text(entry.tip,Vector2(x,y+248),20,PAPER)
		_text("Three rounds to win. Shooting early costs the round.",Vector2(x,y+278),20,SOFT)
		_text("BONUS STARS     3–0 sweep    /    Hit in %d ms"%entry.goal,Vector2(x,y+354),19,GOLD,BOLD)
	elif mode==game.Mode.QUICK:
		_text(game.RULE_TIPS[game.rule],Vector2(x,y+193),21,PAPER)
		var progress := "%d / 15 BADGES"%game.ledger.challenge_count()
		if game.rule>0:
			var earned: bool = (game.ledger.challenges[game.selected] & (1 << (game.rule-1)))!=0
			progress += "      /      "+("EARNED" if earned else "WIN TO EARN")
		_text(progress,Vector2(x,y+226),18,GOLD,BOLD)
		for i in 3:
			var earned: bool = (game.ledger.challenges[game.selected] & (1 << i))!=0
			var p := Vector2(x+w-76+i*31,y+219)
			draw_circle(p,13,INK)
			if game.rule==i+1:
				draw_arc(p,13.,0.,TAU,24,GOLD,1.5,true)
			_star(p,9.,GOLD if earned else Color("645764"))
		_row("rival","OPPONENT",254,entry.name,false,true)
		_row("rule","RULE",313,game.RULE_NAMES[game.rule],false,true)
	else:
		var lines: Array = {
			2:["Five signals. Land a hit on every draw.","Each draw adds a longer sidestep.","Win all five to record your average hit time."],
			3:["One life. One round against each rival.","Win to face the next gunslinger.","Each lap gets faster. One loss ends the streak."],
			4:["Survive five waves. Three losses end your run.","The marker shows who fires next.","Crouch behind a crate or dash as they aim.","Chain hits within 720 ms for bonus points."],
			5:["Clear five racks of six reds in 42 seconds.","Gold centers pay extra. Blue costs 250.","Four hits in a row raise your multiplier.","Miss or hit blue and the chain breaks."]
		}[mode]
		for i in lines.size():
			_text(lines[i],Vector2(x,y+216+i*39),22,PAPER)
	if mode not in [game.Mode.DRILL,game.Mode.GALLERY]:
		if game.ledger.settings.difficulty==2 and mode==game.Mode.TRAIL:
			_text("ACE    /    Watch for footwork before the bell.",Vector2(x,y+316),18,RED,BOLD)
		_row("set_difficulty","DIFFICULTY",372 if mode==game.Mode.QUICK else 392,game.ledger.OPTIONS.difficulty[game.ledger.settings.difficulty],false,true)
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
	var update: String = game.update_label()
	var has_update := update!="" and not get_tree().paused
	if has_update:
		_row("update",update,536,"",false,false,0,0,38)
	var top := 580. if has_update else 536.
	_row("back","DONE",top,"",false,false,0,236,38)
	_row("wipe_save","WIPE SAVE",top,"",false,false,246,236,38)

func _confirm_wipe() -> void:
	_heading("C A M P A I G N   S A V E","Wipe Save?")
	_text("This deletes campaign progress, records and unlocks.",Vector2(x,y+224),22,PAPER)
	_text("Your settings and original Crackshot saves stay intact.",Vector2(x,y+263),22,SOFT)
	if get_tree().paused:
		_text("Your current match will end.",Vector2(x,y+302),22,SOFT)
	if game.wipe_message!="":
		_text(game.wipe_message,Vector2(x,y+349),22,RED)
	_row("back","CANCEL",411,"",true)
	_row("confirm_wipe","WIPE SAVE",470)

func _how() -> void:
	_heading("F I E L D   G U I D E","How to Play")
	var lines := [
		["01    HOLD FIRE","Your aim starts low. Wait for the bell to move."],
		["02    DRAW!","Lift your aim, track their step, then fire."],
		["03    DODGE","Dodge the glint. Hit back within 420 ms for a bonus."],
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
	rows.append_array([["Headshots  /  Counters","%d  /  %d"%[stats.precision,stats.counters]],["Best duel",str(stats.score)],["Best Crossfire",str(stats.crossfire)],["Best Gallery",str(stats.gallery)],["Quick Duel badges","%d / 15"%game.ledger.challenge_count()]])
	for i in rows.size():
		var p := Vector2(x,y+183+i*30)
		_text(rows[i][0],p,22,SOFT)
		_text(rows[i][1],p+Vector2.RIGHT*w,23,PAPER,BOLD,1.)
		draw_line(p+Vector2(0,8),p+Vector2(w,8),RULE)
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
	elif game.mode==game.Mode.GALLERY:
		headline = "Rack Clear" if game.gallery.finished else "Time Up"
		sub = "%d POINTS     /     %s"%[game.gallery.points,"NEW BEST" if game.new_record else "BEST   %d"%game.ledger.stats.gallery]
	elif game.mode==game.Mode.CROSSFIRE:
		headline = "All Clear" if game.posse.cleared else "Overrun"
		sub = "%d POINTS     /     %s"%[game.match_score,"NEW BEST" if game.new_record else "BEST   %d"%game.ledger.stats.crossfire]
	_heading("D U E L   R E P O R T" if game.mode<4 else ("C R O S S F I R E" if game.mode==4 else "G A L L E R Y"),headline)
	if game.mode==game.Mode.QUICK and game.rule>0:
		sub = "%s    /    %d – %d    /    %s"%[game.RULE_NAMES[game.rule],game.wins,game.losses,"NEW BADGE" if game.new_badge else game.rival.name]
	_text(sub,Vector2(x,y+208),28,GOLD,BOLD)
	var stats := [["FASTEST HIT",_time(game.best_ms())],["AVG. HIT",_time(game.average_hit())],["ACCURACY","%d%%"%roundi(100.*game.wins/maxi(1,game.attempts))]]
	if game.mode==game.Mode.GALLERY:
		stats = [["RED HITS","%d / 30"%game.gallery.hits],["BULLSEYES",str(game.gallery.centers)],["BEST CHAIN",str(game.gallery.longest)]]
	elif game.mode==game.Mode.CROSSFIRE:
		stats = [["WAVES","%d / 5"%game.wins],["HEADSHOTS",str(game.headshots)],["STRIKES","%d / 3"%game.posse.strikes]]
	for i in 3:
		var p := Vector2(x+i*167,y+260)
		_text(stats[i][0],p,17,SOFT)
		_text(stats[i][1],p+Vector2.DOWN*38,31,PAPER,BOLD)
	if game.mode in [game.Mode.TRAIL,game.Mode.QUICK,game.Mode.STREAK]:
		_text("%d PTS     /     %d HEADSHOTS     /     %d COUNTERS"%[game.match_score,game.headshots,game.counters],Vector2(x,y+333),18,GOLD,BOLD)
	if game.mode==game.Mode.GALLERY:
		_text("BLUE HITS   %d       /       ACCURACY   %d%%"%[game.gallery.safety,roundi(100.*game.gallery.hits/maxi(1,game.attempts))],Vector2(x,y+377),21,SOFT,BOLD)
	elif game.mode==game.Mode.TRAIL and victory:
		for j in 3:
			_star(Vector2(x+14+j*36,y+361),14,GOLD if j<game.medals else DIM)
		_text("TRAIL COMPLETE" if game.selected==4 else "BOUNTY CLAIMED",Vector2(x+136,y+369),23,GOLD,BOLD)
	else:
		_text("LAST ROUNDS",Vector2(x,y+362),17,SOFT)
		var last: Array = game.history.slice(maxi(0,game.history.size()-5))
		for i in last.size():
			_text(_time(last[i]) if last[i] else "MISS",Vector2(x+i*95,y+392),20,PAPER if last[i] else RED)
	if game.mode==game.Mode.TRAIL and victory and game.selected<4:
		_row("next","NEXT BOUNTY",439,game.RIVALS[game.selected+1].name,true,false,0,0,56)
	elif game.mode==game.Mode.QUICK and game.rule!=game.Rule.CLASSIC and victory:
		var next: int = (game.selected+1)%game.RIVALS.size()
		_row("next_challenge","NEXT",439,game.RIVALS[next].name,true,false,0,236,56)
		_row("restart","REMATCH",439,"",false,false,246,236,56)
	else:
		_row("restart","PLAY AGAIN",439,"",true,false,0,0,56)
	_row("home","MAIN MENU",509)

func _gameplay() -> void:
	var mid := size*.5
	var center := Vector2(mid.x,0.)
	var normal: bool = game.mode in [game.Mode.TRAIL,game.Mode.QUICK]
	if game.cinematic and game.closeup.current:
		var bar := minf(62.,size.y*.096)
		draw_rect(Rect2(0,0,size.x,bar),INK)
		draw_rect(Rect2(0,size.y-bar,size.x,bar),INK)
	var banner := Rect2(mid.x-236.,0,472,62)
	draw_rect(banner,BACK)
	draw_line(banner.position+Vector2.DOWN*62,banner.end,Color("b58349"),1.6)
	if game.mode==game.Mode.GALLERY:
		var rack = game.gallery
		_text("RACK %d / 5"%rack.rack,center+Vector2(-158,38),22,PAPER,BOLD,.5)
		_text("%d PTS"%rack.points,center+Vector2(0,38),26,GOLD,BOLD,.5)
		_text("×%d    %d LEFT"%[rack.multiplier(),rack.left],center+Vector2(153,38),21,PAPER,BOLD,.5)
	elif game.mode==game.Mode.CROSSFIRE:
		var team = game.posse
		_text("WAVE %d / 5"%(team.wave+1),center+Vector2(-158,38),22,PAPER,BOLD,.5)
		_text("%d PTS"%team.bonus,center+Vector2(0,38),25,GOLD,BOLD,.5)
		_text("STRIKES  %d / 3"%team.strikes,center+Vector2(157,38),20,PAPER,BOLD,.5)
		if game.phase!=game.Phase.RESULT:
			_threat(team)
	else:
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
		elif game.mode==game.Mode.CROSSFIRE:
			heading = "WAVE CLEAR" if game.won_round else "STRIKE %d"%game.posse.strikes
		elif game.mode==game.Mode.GALLERY:
			heading = "ALL CLEAR" if game.won_round else "RANGE CLOSED"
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
		if game.score_gain>0:
			summary += "    /    +%d"%game.score_gain
		elif game.mode<4 and game.first_shot>0 and not game.won_round and game.result!="MISSED":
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
		_text("HOLD FIRE",center+Vector2(0,112),33,PAPER,RYE,.5,true)
		if game.mode!=game.Mode.GALLERY:
			draw_arc(mid,19.,0.,TAU,36,INK,4.,true)
			draw_arc(mid,19.,0.,TAU,36,GOLD,1.7,true)
			_text("ON DRAW   /   "+("SWIPE UP TO AIM" if game.touch else "RAISE YOUR AIM"),mid+Vector2(0,54),20,GOLD,BOLD,.5,true)
		if game.round_number==1 and game.mode!=game.Mode.DRILL and not game.touch:
			_text("LMB   Shoot      /      RMB   Aim      /      Q   Dash      /      Esc   Pause",Vector2(mid.x,size.y-35),18,PAPER,TYPE,.5,true)
		if game.round_number==1 or (game.mode==game.Mode.QUICK and game.rule>0):
			var note: String = game.rival.tip if game.mode!=game.Mode.DRILL else "Five draws. No return fire."
			if game.mode==game.Mode.QUICK and game.rule>0:
				note = game.RULE_TIPS[game.rule]
			elif game.mode==game.Mode.GALLERY:
				note = "Shoot red. Avoid blue. Empty cylinders reload automatically."
			elif game.mode==game.Mode.CROSSFIRE:
				note = "Watch the marker. Crouch behind crates to dodge fire."
			_text(note,center+Vector2(0,147),20,PAPER,TYPE,.5,true)
	elif game.elapsed<.68:
		var rise := 0. if game.ledger.settings.motion else (1.-smoothstep(0.,.16,game.elapsed))*11.
		_text("DODGE!" if game.gun.trigger_locked else "DRAW!",center+Vector2(0,138+rise),57,GOLD,RYE,.5,true)
	else:
		_text("%.1f s"%(game.clock-game.elapsed),center+Vector2(0,100),22,PAPER,TYPE,.5,true)
	if game.phase==game.Phase.LIVE:
		if game.gun.trigger_locked:
			_text("DODGE TO FIRE",mid+Vector2(0,68),20,GOLD,BOLD,.5,true)
		elif game.elapsed<game.callout_until:
			_text(game.callout,mid+Vector2(0,68),22,RED if game.callout.begins_with("BLUE") else GOLD,BOLD,.5,true)
		if game.elapsed<game.counter_until:
			var fraction: float = (game.counter_until-game.elapsed)/.42
			draw_arc(mid,23.,-PI*.5,TAU*fraction-PI*.5,40,GOLD,3.,true)
		if game.elapsed-game.mark_time<.13:
			for i in 4:
				var d := Vector2.ONE.normalized().rotated(i*PI/2)
				draw_line(mid+d*12,mid+d*21,PAPER,3.,true)
		if game.mode==game.Mode.GALLERY and game.gallery.rest>0.:
			_text("RACK CLEAR",mid+Vector2(0,-72),26,GOLD,BOLD,.5,true)
	if game.mode!=game.Mode.GALLERY and game.phase==game.Phase.LIVE and game.player._dash_cooldown>0.:
		var loc := mid+Vector2(-41,95)
		draw_rect(Rect2(loc,Vector2(82,4)),BACK)
		draw_rect(Rect2(loc,Vector2(82*(1.-game.player._dash_cooldown/game.player.DASH_COOLDOWN),4)),GOLD)
		_text("DASH",mid+Vector2(0,118),16,PAPER,BOLD,.5,true)
	var origin := Vector2(105,45) if game.touch else Vector2(size.x-133,size.y-55)
	if game.touch and size.x<870:
		origin = Vector2(mid.x,size.y-44)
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
	if game.playing_rule(game.Rule.ONE_SHOT):
		_text("ONE SHOT",origin+Vector2(0,60 if game.touch and size.x>=870 else -39),19,GOLD,BOLD,.5,true)
	elif info.reloading or info.magazine==0:
		_text("RELOADING" if info.reloading else "RELOAD",origin+Vector2(0,60 if game.touch and size.x>=870 else -39),19,PAPER,BOLD,.5,true)

func _threat(team) -> void:
	var index: int = team.next_threat()
	if index<0:
		return
	var camera: Camera3D = game.player.camera
	var pos: Vector3 = team.members[index].global_position+Vector3.UP*2.12
	var point := camera.unproject_position(pos)
	if camera.is_position_behind(pos):
		point.x = size.x if camera.to_local(pos).x>0. else 0.
	point = point.clamp(Vector2(31,92),size-Vector2(31,48))
	var remaining: float = team.timers[index]-(game.elapsed if game.phase==game.Phase.LIVE else 0.)
	var color := RED if remaining<=.25 else GOLD
	var arc := TAU*clampf(1.-remaining/1.75,.02,1.)
	draw_circle(point,15.,BACK)
	draw_arc(point,14.,-PI*.5,arc-PI*.5,32,color,3.,true)
	draw_polyline(PackedVector2Array([point+Vector2(-6,-3),point+Vector2(0,4),point+Vector2(6,-3)]),color,3.,true)
