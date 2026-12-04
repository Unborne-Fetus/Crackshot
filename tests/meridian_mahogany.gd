extends SceneTree

const ARENA := preload("res://scripts/arena.gd")
const WOOD := preload("res://shaders/meridian_mahogany.gdshader")
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("CRACKSHOT MERIDIAN MAHOGANY FAIL: ",message)

func _run() -> void:
	var arena := ARENA.new()
	root.add_child(arena)
	arena.build()
	var base: Node3D = arena.open_world.base
	var trim := base.get_node_or_null("Station_atrium_mahogany") as MultiMeshInstance3D
	if trim==null:
		_check(false,"atrium trim batch missing")
		quit(1)
		return
	var stock := trim.multimesh.mesh.surface_get_material(0) as ShaderMaterial
	_check(stock.shader==WOOD and trim.multimesh.instance_count==32,
		"only eight portal jambs and 24 existing hand caps share one trim material batch")
	var placements: Array = trim.get_meta(&"mahogany_placements")
	var caps := 0
	for part: Transform3D in placements:
		var at := part.origin
		var size := part.basis.get_scale()
		if size.x>size.y:
			caps+=1
			_check(is_equal_approx(at.y,9.78) and is_equal_approx(absf(at.z),17.63) and size.y<.09,
				"horizontal wood is only on the existing console tops")
		elif absf(at.x)>20.0:
			_check(absf(at.x)>26.50 and absf(at.z)-size.z*.5>6.59,
				"wing inlays do not narrow the two passageways")
		else:
			_check(absf(at.x)-size.x*.5>5.075 and size.z<.05,
				"fore and aft inlays clear their lens, sill, and passages")
	_check(caps==24 and base._materials[&"wall_steel"].shader!=WOOD and
		base._materials[&"exposed_support"].shader!=WOOD and base._materials[&"deck"].shader!=WOOD,
		"major deck, support and wall surfaces remain steel")
	for room: Node3D in [arena.hall_room,arena.tutorial_room,arena.foundry_room,arena.stealth_room]:
		_check(not room.is_ancestor_of(trim),"training wings do not own any trim")
	for fixture: CollisionShape3D in base._body.get_children():
		for part: Transform3D in placements:
			_check(fixture.position.distance_squared_to(part.origin)>.000001,
				"no independent wood colliders")
	var light: OmniLight3D = base._atrium_night_lights[0]
	var energy := light.light_energy
	base.set_atrium_night(1.0)
	_check(light.light_energy<energy and trim.multimesh.mesh.surface_get_material(0)==stock and
		trim.get_meta(&"mahogany_placements")==placements,"day/night changes only existing lighting, not wood geometry")
	if not failed:
		print("CRACKSHOT MERIDIAN MAHOGANY PASS: one original wood trim batch, clear entrances, unchanged steel and night fade")
	quit(int(failed))
