extends SceneTree

const ARENA = preload("res://scripts/arena.gd")

const PROP = preload("res://scripts/arena_prop.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT FAIL: ", description)

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var arsenal = game.arsenal
	var arena = game.arena
	arsenal.active = true
	arsenal.select_weapon(3)
	arsenal.tick_timers(0.14)
	expect(arsenal.fire_weapon(), "rifle fires from a ready slot")
	arsenal.select_weapon(2)
	arsenal.tick_timers(0.14)
	expect(arsenal.fire_weapon(), "a ready second slot can fire immediately after equipping")
	arsenal.select_weapon(3)
	arsenal.tick_timers(0.14)
	expect(not arsenal.fire_weapon(), "swapping back cannot erase the rifle’s recovery")
	arsenal.tick_timers(0.55)
	expect(arsenal.fire_weapon(), "inactive slot cooldown keeps counting down")

	# A thin wall inside the normal grenade release offset must still block it.
	var camera: Camera3D = game.player.camera
	var heading := -camera.global_basis.z
	var wall := StaticBody3D.new()
	wall.position = camera.global_position + heading * 0.16
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 3.0, 0.06)
	collision.shape = box
	wall.add_child(collision)
	root.add_child(wall)
	await physics_frame
	await physics_frame
	expect(arsenal.throw_grenade(), "grenade is deployed in the close wall fixture")
	var grenade: Node3D = arsenal._grenades[0]["mesh"]
	expect((grenade.global_position - camera.global_position).dot(heading) < 0.13, "grenade is released on the player’s side of close cover")
	wall.queue_free()

	# The same blast must affect an exposed ordinary plate, not one behind cover.
	var exposed = plate_at(Vector3(30.0, 8.0, 32.0))
	var sheltered = plate_at(Vector3(32.0, 8.0, 32.0))
	var shield := StaticBody3D.new()
	var shield_collision := CollisionShape3D.new()
	var shield_box := BoxShape3D.new()
	shield_box.size = Vector3(0.25, 2.0, 2.0)
	shield_collision.shape = shield_box
	shield.add_child(shield_collision)
	shield.position = Vector3(31.0, 8.1, 31.5)
	root.add_child(shield)
	await physics_frame
	await physics_frame
	arsenal._explode(Vector3(30.0, 8.2, 30.0))
	expect(exposed.health < exposed.capacity, "grenade blast damages an exposed ordinary plate")
	expect(sheltered.health == sheltered.capacity, "solid cover blocks grenade blast damage")

	# The rebuilt Pressure Hall no longer puts a breakable wall in its layout.
	# Supply one real tracked barrier to exercise ordinary restart semantics,
	# without reintroducing a removed obstruction in the playable room.
	var restart_panel:=PROP.new()
	arena.hall_room.add_child(restart_panel)
	restart_panel.position=Vector3(3.5,1.25,4.0)
	restart_panel.setup(Vector3(2.2,2.5,.35),StandardMaterial3D.new(),Color("#ffa24c"),true,46.0)
	restart_panel.breach_changed.connect(func(): arena.wall_opened.emit())
	arena.barriers.append(restart_panel)
	await physics_frame
	# Exercise real restart logic several times after combining game-over,
	# exhausted equipment, damaged props, and a breached wall in the plate range.
	for attempt in 3:
		var target = arena.targets[0]
		var barrier = restart_panel
		target.take_damage(target.capacity + 1.0)
		barrier.damage_at(100.0, barrier.global_position)
		arsenal.super_charge = 100  # Isolated weapon transformation fixture.
		arsenal.activate_super()
		game.player.active = true
		game.player.take_damage(1000.0)
		expect(game.dead and game.menu.visible, "death returns to the restart screen")
		game._reset()
		arsenal.active = false
		expect(not game.dead and game.player.health == 100.0 and game.player.velocity.is_zero_approx(), "player restored")
		await physics_frame
		var state: Dictionary = arsenal.get_status()
		expect(game.target_hits == 0 and not game.robot_down and not game.breached, "HUD progress restored")
		expect(not target.gone and target.health == target.capacity and not target.shape.disabled, "plate collision and health restored")
		expect(is_equal_approx(target.ring.emission_energy_multiplier, 0.75), "target hit flash cannot leak across restart")
		expect(barrier.broken_cell_count == 0 and not barrier.cells[0].collider.disabled and barrier.debris.get_child_count() == 0, "barrier restored")
		expect(arsenal._grenades.is_empty() and arsenal._effects.is_empty(), "old grenade and effects removed")
		expect(state.magazine == state.capacity and state.super_remaining == 0.0 and state.grenade_remaining == 0.0, "all weapon state restored")
		arsenal.active = true
	game.player.global_position = arena.hall_room.to_global(Vector3(0,0.08,8))
	game._sync_zone()
	var prior_position: Vector3 = game.player.global_position
	var prior_slot: int = arsenal.slot
	arena.targets[0].take_damage(10000.0)
	restart_panel.damage_at(100.0, restart_panel.global_position)
	game._respawn_targets()
	expect(game.target_hits == 0 and game.current_range == ARENA.RangeId.PLATES and not arena.targets[0].gone, "respawn button restores the practice plates without adding enemies")
	expect(game.breached and restart_panel.broken_cell_count > 0 and game.player.global_position == prior_position and arsenal.slot == prior_slot, "respawn keeps the player, loadout and destroyed cover")

	if failures == 0:
		print("CRACKSHOT FOUNDATION PASS: weapon swaps, close-cover grenades, repeated restart")
	quit(0 if failures == 0 else 1)

func plate_at(at: Vector3):
	var plate = PROP.new()
	plate.position = at
	root.add_child(plate)
	plate.setup(Vector3(0.8, 1.0, 0.2), StandardMaterial3D.new(), Color.WHITE, false, 200.0)
	return plate
