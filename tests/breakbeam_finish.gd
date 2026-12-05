extends SceneTree
## Uses the real Arsenal viewmodel and confirms the same parts are available to Workshop.
const Arsenal := preload("res://scripts/arsenal.gd")
const Artist := preload("res://scripts/arsenal_models.gd")
const Player := preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT BREAKBEAM FINISH FAIL: ",why)

func _run() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor,actor.camera)
	arsenal.set_physics_process(false)
	arsenal.set_process(false)

	var rig: Dictionary = arsenal._viewmodel_rigs[0]
	var body := rig.chassis.get_node("ApprovedBreakbeamExterior") as MeshInstance3D
	var front := rig.extension.get_node("ReplaceableExteriorFront") as MeshInstance3D
	var grip := rig.short_grip.get_node("CarbonForegrip") as MeshInstance3D
	var cap := rig.short_bore.get_node("CarbonFiberEndCap") as MeshInstance3D
	_check(body.is_visible_in_tree() and front.is_visible_in_tree() and grip.is_visible_in_tree() and not cap.is_visible_in_tree(),
		"ordinary view contains the approved shell, full forepiece and carbon grips, but not the Super end cap")
	var found: Dictionary = {}
	for n in body.mesh.get_surface_count():
		var role: String = body.mesh.surface_get_name(n)
		found[role]=body.mesh.surface_get_material(n)
	_check(found.size()==5 and front.mesh.get_surface_count()==3 and grip.mesh.get_surface_count()==1,
		"the imported exterior stays in nine batched material surfaces")
	var white: StandardMaterial3D = found.get("Ceramic")
	var black: StandardMaterial3D = found.get("Obsidian")
	var copper: StandardMaterial3D = found.get("Copper")
	var carbon: StandardMaterial3D = found.get("Weave")
	_check(white.albedo_texture.get_image().get_pixel(128,128).get_luminance() >
		black.albedo_texture.get_image().get_pixel(128,128).get_luminance()+.2,
		"woven grips + genuine bone/obsidian swatches, not swapped texture bindings")
	_check(copper.metallic>.9 and copper.albedo_color.r>copper.albedo_color.b and copper.roughness<.22,
		"polished copper is retained")
	_check(grip.mesh.surface_get_material(0)==carbon and cap.material_override==carbon and carbon.albedo_texture!=null,
		"both grips and Super end cap share the woven carbon finish")

	arsenal.super_charge=100
	_check(arsenal.activate_super(),"gameplay activates a real shotgun Super")
	arsenal.tick_timers(Arsenal.HEAVY_CONVERSION_TIME+.05)
	arsenal._process(Arsenal.HEAVY_CONVERSION_TIME+.05)
	_check(body.is_visible_in_tree() and not front.is_visible_in_tree() and cap.is_visible_in_tree(),
		"only the active short configuration displays the carbon end cap")
	arsenal.super_remaining=0.0
	arsenal._process(Arsenal.SUPER_REVERT_TIME+.05)
	_check(front.is_visible_in_tree() and not cap.is_visible_in_tree(),"expiry restores the approved base exterior")
	var studio := Artist.new()
	var sample := studio.build(0,"Workshop Breakbeam",Color.WHITE)
	_check(sample.chassis.get_node("ApprovedBreakbeamExterior").mesh==body.mesh,"Workshop-style build reuses the same baked resource")
	sample.model.free()
	if failures==0:
		print("CRACKSHOT BREAKBEAM FINISH PASS: approved exterior and real Super-only carbon end cap")
	quit(int(failures>0))
