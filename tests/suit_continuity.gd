extends SceneTree
const Gun = preload("res://scripts/arsenal.gd")
const Handling = preload("res://scripts/viewmodel_choreography.gd")
const Actor = preload("res://scripts/player.gd")
const Moves = preload("res://scripts/finishers.gd")
const Enemy = preload("res://scripts/enemy.gd")
var errors := 0

func _initialize() -> void:
	call_deferred("_test")

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr("SUIT CONTINUITY FAIL: ",label)

func _test() -> void:
	var player := Actor.new()
	root.add_child(player)
	player.set_physics_process(false)
	var gun := Gun.new()
	root.add_child(gun)
	gun.setup(player,player.camera)
	gun.set_physics_process(false)
	gun.set_process(false)
	var shell: Node3D = gun._viewmodel_rigs[0].feed
	for count in range(1,17):
		gun.magazines[0] = 16-count
		check(gun.reload_weapon(),"reload starts with %d missing"%count)
		var duration: float = gun._reload_duration
		check(is_equal_approx(duration,.88+float(maxi(0,count-2))*.22),"reload timing preserves ordinary loads")
		var entries := 0
		var showing := false
		var fed := 0
		var samples := ceili(duration*120.0)+1
		const DT := 1.0/120.0
		for tick in samples:
			var before: float = gun._reload_remaining
			gun.tick_timers(DT)
			gun._process(DT)
			if shell.visible and not showing:
				entries += 1
			showing = shell.visible
			for shell_index in count:
				var seat: float = duration*(1.0-Handling.shell_seat_phase(shell_index,count))
				if before>seat and gun._reload_remaining<=seat:
					fed += 1
			check(gun.magazines[0]==16-count+fed,
				"only actually seated shells add one round; pickups grant no ammo")
		check(fed==count,"all expected seat events occurred for a %d-shell reload"%count)
		check(entries==count and gun.magazines[0]==16 and not shell.visible,"exactly %d visible shell pickups then refill"%count)
	var firing: Node3D = gun._viewmodel_rigs[0].firing
	var cuff: MeshInstance3D = firing.get_node("SegmentedFlightSleeve/CeramicWristGuard")
	for glove: Node3D in [gun._glove,gun._melee_palm,gun._grab_glove]:
		var finisher_cuff: MeshInstance3D = glove.get_node("SegmentedFlightSleeve/CeramicWristGuard")
		check(finisher_cuff.material_override==cuff.material_override,"ceramic/cloth identity shared across hands")
	gun._process(.025)
	check(gun._suit_links[0].visible and gun._suit_links[1].visible,"weapon support arm has an upper arm and tracked forearm")
	var target := Enemy.new()
	target.position = Vector3(0,.01,-1.4)
	root.add_child(target)
	target.active = false
	await physics_frame
	for i in Moves.SIDEARM_STYLES.size():
		gun._next_finisher = i
		gun._melee_remaining = 0.0
		check(gun.melee_attack(),"actual regular finisher dispatches")
		var style: int = Moves.SIDEARM_STYLES[i]
		for phase: float in [.001,.09,.43,.567,.75,.96,.999]:
			gun._melee_elapsed = Gun.MELEE_DURATION*phase
			gun._process(.016)
			check(Moves.uses_sidearm(style) and gun._models[2].is_visible_in_tree(),"the cosmetic sidearm remains visible throughout each finisher")
			check(gun._suit_links[4].visible==(style==Moves.BOOT) and gun._suit_links[5].visible==(style==Moves.BOOT),"only boot attack has both connected leg segments")
			var firing_hand: Node3D = gun._viewmodel_rigs[2].firing
			var wrist := player.camera.to_local(firing_hand.to_global(Vector3(0,-.026,.19)))
			var link: Node3D = gun._suit_links[3]
			check(link.visible and (link.transform*Vector3(0,.5,0)).is_equal_approx(wrist),
				"the continuous firing sleeve tracks the visible sidearm grip")
		gun.cancel_finisher()
		check(gun._view.is_visible_in_tree() and not gun._suit_links[5].visible,"interruption restores gun and clears boot")
	if errors==0:
		print("CRACKSHOT SUIT CONTINUITY PASS: 1–16 actual shell pickups, hidden gun states, shared ceramic cuffs, tracked wrists and kick leg")
	quit(1 if errors else 0)
