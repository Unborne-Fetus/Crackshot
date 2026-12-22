extends Node3D
## Crossfire shares the player's regular cylinder and the Marshal's line-of-sight shot.
const Marshal := preload("res://scripts/duel/marshal.gd")
const ROSTERS := [[0,1],[2,0],[3,1],[1,4,0],[2,3,4]]
const LANES := [[-2.96,2.96],[-3.55,0.,3.55]]
var members: Array[CharacterBody3D] = []
var timers: Array[float] = []
var patterns: Array[Dictionary] = []
var shields: Array[StaticBody3D] = []
var wave := 0
var strikes := 0
var downs := 0
var count := 0
var bonus := 0
var last_down := -2.
var penalty := 0.
var cleared := false

func setup(first: CharacterBody3D, district: Node3D) -> void:
	members.append(first)
	for i in 2:
		var bot := Marshal.new()
		add_child(bot)
		members.append(bot)
		bot.defeated.connect(first.defeated.emit)
	for side in [-1,1]:
		var crate := StaticBody3D.new()
		crate.set_meta("step_surface",&"wood")
		crate.position = Vector3(side*2.45,0,2.88)
		var collider := CollisionShape3D.new()
		collider.shape = BoxShape3D.new()
		collider.shape.size = Vector3(1.86,1.42,.83)
		collider.position.y = .71
		crate.add_child(collider)
		district.barricade(crate)
		shields.append(crate)
		add_child(crate)
	hide_encounter()

func hide_encounter() -> void:
	for bot in members.slice(1):
		bot.collision_layer = 0
		bot.hide()
		bot.process_mode = Node.PROCESS_MODE_DISABLED
	for crate in shields:
		crate.collision_layer = 0
		crate.hide()

func begin(game) -> void:
	if members.is_empty():
		setup(game.marshal,game.crossing)
	wave = 0
	strikes = 0
	bonus = 0
	cleared = false

func line_up(game) -> void:
	var roster: Array = ROSTERS[wave].duplicate()
	roster.shuffle()
	count = roster.size()
	last_down = -2.
	downs = 0
	patterns.clear()
	timers.clear()
	var first: int = randi_range(0,count-1)
	penalty = [.26,0.,-.16][game.ledger.settings.difficulty]
	if game.touch:
		penalty += .35
	for crate in shields:
		crate.collision_layer = 1
		crate.show()
	for i in count:
		var bot := members[i]
		bot.process_mode = Node.PROCESS_MODE_INHERIT
		bot.show()
		var profile: Dictionary = game.RIVALS[roster[i]]
		patterns.append(profile)
		bot.dress(profile)
		bot.reset(LANES[count-2][i],profile.range+randf_range(-.4,.4))
		bot.stand_off()
		bot.look_at(Vector3(0.,0.,5.))
		timers.append(1.34-.118*wave+penalty+posmod(i-first,count)*.51)

func draw() -> void:
	for i in count:
		members[i].draw_pistol()

func register_hit(time: float, precision: bool) -> bool:
	downs += 1
	bonus += 100+int(precision)*50+int(time-last_down<.72)*75
	last_down = time
	return downs==count

func tick(game, delta: float) -> void:
	for i in count:
		var bot := members[i]
		if bot.health<=0.:
			continue
		var profile := patterns[i]
		var t: float = game.elapsed
		var center: float = LANES[count-2][i]
		var x := center+sin(t*float(profile.step)+i*PI)*minf(.87,t*1.65)
		bot.sidestep(clampf(x-bot.position.x,-2.7*delta,2.7*delta))
		if t>=timers[i]-.245 and not bot.target.is_finite():
			bot.target = bot.sight_point(game.player)
		bot.track(game.player)
		if t>=timers[i]:
			timers[i] = t+1.12+float(profile.gap)*.6+penalty
			bot.fire(game.player)
			if not game.player.active:
				return

func next_threat() -> int:
	var next := -1
	for i in count:
		if members[i].health>0. and (next<0 or timers[i]<timers[next]):
			next = i
	return next
