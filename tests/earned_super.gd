extends SceneTree
const Arsenal = preload("res://scripts/arsenal.gd")
const Game = preload("res://main.tscn")

class Target extends Node:
	var health := 100.0
	var protected := false
	func take_damage(damage: float) -> void:
		if not protected:
			health -= damage

class Boss extends Target:
	func commander_engaged() -> bool:
		return true

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var a := Arsenal.new()
	root.add_child(a)
	a.active = true
	var target := Target.new()
	root.add_child(target)
	assert(a.get_status().super_charge==0 and not a.activate_super(),"a new player starts empty")
	a._damage_player_target(target,120.0)
	assert(a.super_charge==0,"training and uncredited damage give no charge")
	target.set_meta(&"super_combat_credit",true)
	target.health = 100.0
	a._damage_player_target(target,40.0)
	assert(is_equal_approx(a.super_charge,4.0),"actual partial damage earns charge before defeat")
	target.protected = true
	a._damage_player_target(target,40.0)
	assert(is_equal_approx(a.super_charge,4.0),"invulnerable targets earn nothing")
	target.protected = false
	a._damage_player_target(target,.5)
	assert(is_equal_approx(a.super_charge,4.05),"fractional health loss accumulates")
	a._damage_player_target(target,100.0)
	a._damage_player_target(target,100.0)
	assert(is_equal_approx(a.super_charge,10.0) and not a.activate_super(),"overkill and repeat hits never mint extra charge")
	var boss := Boss.new()
	root.add_child(boss)
	boss.set_meta(&"super_combat_credit",true)
	boss.health=2200.0
	a._damage_player_target(boss,400.0)
	assert(is_equal_approx(a.super_charge,20.0) and boss.health==1800.0,"boss hit charges before defeat, at a slower rate")
	a._damage_player_target(boss,9999.0)
	assert(is_equal_approx(a.super_charge,65.0),"boss charge tracks actual damage even when the final hit overkills")
	for i in 3:
		target.health = 100.0
		a._damage_player_target(target,100.0)
	assert(is_equal_approx(a.super_charge,95.0) and not a.activate_super(),"damage below full cannot activate early")
	target.health = 100.0
	a._damage_player_target(target,100.0)
	assert(a.super_charge==100,"earned charge caps at full")
	assert(a.activate_super() and a.super_charge==0)
	target.health = 100.0
	a._damage_player_target(target,100.0)
	assert(a.super_charge==0,"Damage during a Super cannot pay for another Super")
	a.tick_timers(8.0)
	assert(not a.activate_super(),"expiry doesn't refill")
	a.tick_passive_super(1.0,true)
	a.tick_passive_super(100.0,false)
	a.tick_passive_super(1.0,true)
	assert(a.super_charge==0,"paused or encounter time does not charge the meter")
	a.tick_passive_super(1.0,true)
	assert(a.super_charge==1,"roaming slowly charges the meter")
	a.tick_passive_super(300.0,true)
	assert(a.super_charge==100 and a.activate_super())
	a.tick_passive_super(300.0,true)
	assert(a.super_charge==0,"passive charging waits until the active Super expires")
	# Exercise the actual main-scene eligibility gate, not just the meter.
	var game := Game.instantiate()
	var stub := "user://qa_passive_super_%d" % Time.get_ticks_usec()
	game.campaign_save_path = stub
	game.reward_save_path = stub+".rewards"
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.playing = true
	game.capture_confirmed = true
	game.dead = false
	game.arsenal.input_suspended = false
	game.boss_panel.hide()
	assert(game._passive_super_allowed(),"ordinary active play permits passive charge")
	game._in_combat = true
	assert(game._passive_super_allowed(),"ordinary non-boss encounter does not suspend passive charge")
	game.boss_panel.show()
	assert(not game._passive_super_allowed(),"visible boss encounter suspends passive charge")
	game.boss_panel.hide()
	game.arsenal.input_suspended = true
	assert(not game._passive_super_allowed(),"modal equipment suspension still disables passive charge")
	game.arsenal.input_suspended = false
	game.capture_confirmed = false
	assert(not game._passive_super_allowed(),"inactive capture still disables passive charge")
	game.free()
	print("CRACKSHOT EARNED SUPER PASS")
	quit()
