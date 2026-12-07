extends SceneTree
const Arsenal = preload("res://scripts/arsenal.gd")
const Player = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(result: bool,detail: String) -> void:
	if not result:
		failures += 1
		printerr("CRACKSHOT SUPER VISUAL FAIL: ",detail)

func advance(gun: Arsenal,seconds: float) -> void:
	var ticks := maxi(1,ceili(seconds*90.0))
	var delta := seconds/float(ticks)
	for _i in ticks:
		gun.tick_timers(delta)
		gun._process(delta)

func activate_on(gun: Arsenal, next_slot: int) -> void:
	advance(gun,gun.super_remaining+Arsenal.SUPER_REVERT_TIME+.06)
	gun.select_weapon(next_slot)
	gun.super_charge = 100
	check(gun.slot==next_slot and gun.activate_super(),"after expiry the selected slot can activate its own Super")
	advance(gun,Arsenal.SUPER_DEPLOY_TIME+.025)

func _run() -> void:
	var player := Player.new()
	root.add_child(player)
	player.set_physics_process(false)
	var gun := Arsenal.new()
	root.add_child(gun)
	gun.setup(player,player.camera)
	gun.set_physics_process(false)
	gun.set_process(false)
	gun.super_charge = 100  # Isolated weapon transformation fixture.
	check(gun.activate_super(),"real super input starts the temporary window")
	var scatter: Dictionary = gun._viewmodel_rigs[0]
	advance(gun,Arsenal.SUPER_DEPLOY_TIME*.44)
	check(scatter.carbon_collar.visible and not scatter.cutter.visible and not scatter.sparks.visible and scatter.extension.visible,"actual activation brings a carbon collar to the intact shotgun")
	check(not gun.fire_weapon(),"cannot fire while the cosmetic attachment animation is in its work cycle")
	advance(gun,Arsenal.SUPER_DEPLOY_TIME*.61)
	check(scatter.carbon_collar.visible and not scatter.short_bore.visible and scatter.extension.visible,"fully deployed shotgun retains the front and adds the collar")
	check(gun._barrel_end.position.is_equal_approx(scatter.model.transform*Vector3(scatter.muzzle)),"render marker remains at the ordinary front")
	var powered: float = gun.super_remaining
	gun.select_weapon(1)
	check(gun.slot==0 and gun.super_remaining==powered and scatter.carbon_collar.visible,"active Super keeps the selected slot and its visual intact")
	activate_on(gun,1)
	var repeat: Dictionary = gun._viewmodel_rigs[1]
	check(gun.super_remaining>0.0 and repeat.coolant.visible,"an automatic Super deploys its own coolant art")
	check(repeat.coolant.position.is_equal_approx(Vector3(repeat.coolant_home)),"automatic coolant stays docked in powered stance")
	activate_on(gun,3)
	var sniper: Dictionary = gun._viewmodel_rigs[3]
	check(sniper.sleek_mag.visible and not sniper.feed.visible,"rifle Super deploys its distinct magazine on the same chassis")
	check(gun.fire_weapon() and gun.reload_weapon(),"powered rifle uses the real reload dispatcher after a shot")
	advance(gun,.20)
	check(sniper.sleek_mag.visible and not sniper.feed.visible and sniper.sleek_mag.position.y<float(sniper.feed_home.y),"temporary reload continues using the fitted sleek magazine prop")
	activate_on(gun,2)
	var pistol: Dictionary = gun._viewmodel_rigs[2]
	check(gun.sidearm_time_stop_active() and not pistol.secondary.visible,
		"sidearm time stop keeps the ordinary one-sidearm silhouette")
	var ammo: int = gun.magazines[2]
	check(gun.fire_weapon(),"manual shot still dispatches during time stop")
	gun._process(.010)
	check(gun._pistol_shot_side==0 and not pistol.secondary.visible and gun.magazines[2]==ammo-1,
		"time stop uses the visible sidearm and spends an ordinary round")
	advance(gun,gun.super_remaining+Arsenal.SUPER_REVERT_TIME+.06)
	check(not gun.sidearm_time_stop_active() and not pistol.secondary.visible,
		"expiry clears time stop without a duplicate model or stale effect")

	gun.select_weapon(0)
	advance(gun,Arsenal.SUPER_DEPLOY_TIME+.025)
	check(not scatter.short_bore.visible and scatter.extension.visible and not scatter.cutter.visible and not scatter.carbon_collar.visible,"after expiry swapping back restores ordinary front without a stale sawing prop")
	if failures==0:
		print("CRACKSHOT SUPER VISUAL PASS: real temporary window and three cosmetic forms, single-sidearm time stop, and exact reversion")
	quit(1 if failures else 0)
