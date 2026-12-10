extends SceneTree
const Arena = preload("res://scripts/commander_arena.gd")
const Commander = preload("res://scripts/commander.gd")
var faults := 0

class PlayerProbe extends CharacterBody3D:
	var active := true
	var health := 100.0
	var hits := 0
	var is_crouched := false
	func take_damage(amount: float) -> void:
		health-=amount
		hits+=1

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	if not ok:
		faults+=1
		printerr("GHOSTLIGHT RELAY FAIL: ",note)

func _run() -> void:
	var arena := Arena.new()
	root.add_child(arena)
	arena.build("Ghostlight relay",Color.WHITE)
	var actor := PlayerProbe.new()
	actor.add_to_group("player")
	actor.collision_layer=1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius=.35
	capsule.height=1.80
	shape.shape=capsule
	shape.position.y=.90
	actor.add_child(shape)
	actor.position=Vector3(0,.04,12)
	root.add_child(actor)
	var boss := Commander.new()
	boss.configure_commander(Commander.GHOSTLIGHT_PROFILE)
	boss.commander_title += " / RELAY GUARD"
	boss.position=Arena.BOSS
	arena.add_child(boss)
	boss.set_arena_combat(arena.position.y,arena.global_position)
	boss.player=actor
	boss.set_physics_process(false)
	await physics_frame
	boss._sync_ghostlight_ward(.1)
	var shield := boss.get_node("GhostlightWardShell") as Node3D
	_check(shield.visible and shield.get_child_count()==4 and is_instance_valid(boss.find_child("GhostlightSplitHalo",true,false)),
		"the closed four-piece protective shell and split halo are real mesh geometry")
	for leaf:Node3D in shield.get_children():
		var icon:=leaf.get_node_or_null("SplitShardInsignia") as Node3D
		_check(icon!=null and icon.get_child_count()==6,"all four ward leaves use the fictional three-tier shard mark")
		if icon!=null:
			for stroke:MeshInstance3D in icon.get_children():
				var extents:=stroke.transform*stroke.get_aabb()
				_check(extents.end.x<-.02 or extents.position.x>.02,"each stroke remains separated from center and cannot form a cross")
	_check(not boss._ward_visual.visible,"the hard-to-read body ring is replaced for the relay")
	var shielded_hp := boss.health
	boss.take_damage(100.0)
	_check(is_equal_approx(shielded_hp-boss.health,30.0),"protected shell is tied to the damage reduction")
	boss._arena_exposed=2.0
	boss._sync_ghostlight_ward(.20)
	_check(not shield.visible,"all projected protection folds away while exposed")
	var open_hp := boss.health
	boss.take_damage(100.0)
	_check(is_equal_approx(open_hp-boss.health,100.0),"the open visual coincides with full damage")
	boss._arena_exposed=0
	boss._arena_driving_volley=true
	var alternating := 0
	var intercepts := 0
	for n in 4:
		# Sample a straight outward route. Tangential motion at a fixed radius
		# is covered by commander_rising_band, not the intercept path here.
		boss._arena_drift = Vector3(0,0,13)
		boss._shoot(actor.global_position+Vector3.UP)
		_check(boss._events.size()<=5,"five-event cap is preserved")
		var lanes: Array[Dictionary] = []
		for wave: Dictionary in boss._events:
			if wave.kind=="ghostlight_lane":
				lanes.append(wave)
			if wave.kind=="arena_intercept":
				intercepts+=1
		if not lanes.is_empty():
			alternating+=1
			_check(lanes.size()==2 and lanes[0].duration>=.72 and lanes[1].duration>=.72 and not lanes[0].marker.visible and not lanes[1].marker.visible,
				"the queued amber strips each get a fresh warning and stay hidden during the route intercept")
			var wave: Dictionary=lanes[0]
			var edge := Vector3.UP.cross(wave.axis)
			_check((wave.marker as MeshInstance3D).mesh is PlaneMesh and
				is_equal_approx((wave.marker.mesh as PlaneMesh).size.x,float(wave.radius)*2.0),
				"visible amber footprint matches the mechanical edge")
			actor.position=(wave.target as Vector3)+edge*(float(wave.radius)-.28)+Vector3.UP*.04
			actor.health=100
			await physics_frame
			var hit_before := actor.hits
			boss._apply_pattern(wave)
			_check(actor.hits==hit_before+1,"remaining in the marked strip takes its normal hit")
			actor.position=(wave.target as Vector3)+edge*(float(wave.radius)+.45)+Vector3.UP*.04
			await physics_frame
			boss._apply_pattern(wave)
			_check(actor.hits==hit_before+1,"stepping over the drawn edge immediately evades")
			actor.position=(wave.target as Vector3)+Vector3.UP*1.7
			await physics_frame
			boss._apply_pattern(wave)
			_check(actor.hits==hit_before+1,"jumping clearly above the ground warning evades")
			actor.position=Vector3(0,.04,12)
		boss._clear_patterns()
	_check(alternating==2 and intercepts==4,"shards and alternating perpendicular strips coexist with committed intercepts")
	boss._arena_recovery=0.0
	boss._arena_exposed=.5
	boss.health=boss.max_health*.73
	boss.take_damage(boss.max_health)
	_check(boss._arena_stage==1 and boss.enabled,"first break keeps required encounter stage")
	boss._arena_recovery=0.0
	boss._arena_exposed=.5
	boss.health=boss.max_health*.37
	boss.take_damage(boss.max_health)
	_check(boss._arena_stage==2 and boss.enabled,"second break still leads to final stage")
	boss._arena_recovery=0.0
	boss._arena_exposed=.5
	boss.take_damage(boss.max_health)
	_check(not boss.enabled and not shield.visible and boss._events.is_empty(),"ordinary final defeat clears the shield and all hazards")
	if faults==0:print("CRACKSHOT GHOSTLIGHT RELAY PASS: split silhouette, state-coupled shell, distinct timed hazards, bounded readable dodge and winning")
	quit(int(faults>0))
