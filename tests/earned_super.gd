extends SceneTree
const Arsenal = preload("res://scripts/arsenal.gd")

class Target extends Node:
	var health := 100.0
	func take_damage(damage: float) -> void:
		health = maxf(0.0,health-damage)
	func take_quiet_damage(damage: float) -> void:
		take_damage(damage)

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
	assert(a.super_charge==0,"partial hits do not earn a defeat")
	a._damage_player_target(target,100.0,true)
	a._damage_player_target(target,100.0)
	assert(a.super_charge==20 and not a.activate_super(),"a quiet defeat credits once, not once per hit")
	var boss := Boss.new()
	root.add_child(boss)
	boss.set_meta(&"super_combat_credit",true)
	a._damage_player_target(boss,999.0)
	assert(a.super_charge==70,"a defeated commander awards more charge")
	for i in 2:
		target.health = 100.0
		a._damage_player_target(target,100.0)
	assert(a.super_charge==100,"meter caps at full")
	assert(a.activate_super() and a.super_charge==0)
	target.health = 100.0
	a._damage_player_target(target,100.0)
	assert(a.super_charge==0,"Super kills cannot pay for another Super")
	a.tick_timers(8.0)
	assert(not a.activate_super(),"expiry doesn't refill")
	print("CRACKSHOT EARNED SUPER PASS")
	quit()
