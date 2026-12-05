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
	advance(gun,Arsenal.SUPER_DEPLOY_TIME+.025)
	var repeat: Dictionary = gun._viewmodel_rigs[1]
	check(gun.super_remaining<powered and gun.super_remaining>0.0 and repeat.coolant.visible,"switching guns keeps the same running window and rebinds coolant art")
	check(repeat.coolant.position.is_equal_approx(Vector3(repeat.coolant_home)),"automatic coolant stays docked in powered stance")
	gun.select_weapon(3)
	advance(gun,Arsenal.SUPER_DEPLOY_TIME+.025)
	var sniper: Dictionary = gun._viewmodel_rigs[3]
	check(sniper.sleek_mag.visible and not sniper.feed.visible,"active window rebinds distinct sniper magazine on same chassis")
	check(gun.fire_weapon() and gun.reload_weapon(),"powered rifle uses the real reload dispatcher after a shot")
	advance(gun,.20)
	check(sniper.sleek_mag.visible and not sniper.feed.visible and sniper.sleek_mag.position.y<float(sniper.feed_home.y),"temporary reload continues using the fitted sleek magazine prop")
	gun.select_weapon(2)
	advance(gun,Arsenal.SUPER_DEPLOY_TIME+.025)
	var pistol: Dictionary = gun._viewmodel_rigs[2]
	check(pistol.secondary.visible and gun._second_barrel_end.position.x<gun._barrel_end.position.x-.49,"pistol renders separate offhand barrel marker during same window")
	var ammo: int = gun.magazines[2]
	check(gun.fire_weapon(),"first powered shot dispatches")
	gun._process(.010)
	var recoil: float = pistol.action.position.z-float(pistol.action_home.z)
	check(gun._pistol_shot_side==0 and recoil>.026,"first shot cycles only the main slide")
	advance(gun,.35)
	check(gun.fire_weapon(),"second powered shot dispatches")
	gun._process(.010)
	check(gun._pistol_shot_side==1 and pistol.second_slide.position.z>float(pistol.second_slide_home.z)+.04 and pistol.action.position.is_equal_approx(Vector3(pistol.action_home)),"second shot cycles only the left slide")
	check(gun.magazines[2]==ammo,"temporary cinematic forms do not consume a separate ammo pool")
	advance(gun,gun.super_remaining+Arsenal.SUPER_REVERT_TIME+.06)
	check(not pistol.secondary.visible and pistol.offhand.position.is_equal_approx(Vector3(pistol.hand_rest)),"expiry reholsters the left sidearm and reconnects the support glove")
	gun.select_weapon(0)
	advance(gun,Arsenal.SUPER_DEPLOY_TIME+.025)
	check(not scatter.short_bore.visible and scatter.extension.visible and not scatter.cutter.visible and not scatter.carbon_collar.visible,"after expiry swapping back restores ordinary front without a stale sawing prop")
	if failures==0:
		print("CRACKSHOT SUPER VISUAL PASS: real temporary window and all four props; dual-slide dispatch and exact reversion")
	quit(1 if failures else 0)
