extends SceneTree
## Uses the real Arsenal viewmodel and confirms the same parts are available to Workshop.
const Arsenal := preload("res://scripts/arsenal.gd")
const Artist := preload("res://scripts/arsenal_models.gd")
const Player := preload("res://scripts/player.gd")
const Room := preload("res://scripts/workshop_model_room.gd")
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
	_check((rig.action.transform * (rig.short_grip.transform * grip.transform)).origin.length()<.005,
		"pump grip authored in chassis space sits correctly at rest")
	var cap := rig.carbon_collar.get_node("BoneCeramicSolidCore") as MeshInstance3D
	_check(body.is_visible_in_tree() and front.is_visible_in_tree() and grip.is_visible_in_tree() and not cap.is_visible_in_tree(),
		"ordinary view contains the approved shell, full forepiece and carbon grips, but not the Super end cap")
	var found: Dictionary = {}
	for n in body.mesh.get_surface_count():
		var role: String = body.mesh.surface_get_name(n)
		found[role]=body.mesh.surface_get_material(n)
	_check(found.size()==4 and not found.has("Shadow") and front.mesh.get_surface_count()==2 and grip.mesh.get_surface_count()==2,
		"exterior sectors are shared with only their dedicated finish batches")
	var white: StandardMaterial3D = found.get("Ceramic")
	var black: StandardMaterial3D = found.get("Obsidian")
	var copper: StandardMaterial3D = found.get("Copper")
	var carbon: StandardMaterial3D = found.get("Weave")
	_check(white != null and black != null and copper != null and carbon != null, "the four imported finish roles exist")
	if white!=null and black!=null and copper!=null and carbon!=null:
		_check(white.albedo_texture!=null and white.albedo_texture==black.albedo_texture
			and white.albedo_texture==carbon.albedo_texture and copper.normal_texture!=null,
			"the approved atlas and normal map survive import and are shared among mapped materials")
		_check(white.albedo_color.get_luminance()<.86,"ceramic tint leaves highlight headroom")
		_check(copper.metallic_texture!=null and copper.roughness_texture!=null
			and Color(white.get_meta(&"workshop_bake_tint")).get_luminance()
				> Color(black.get_meta(&"workshop_bake_tint")).get_luminance()+.4,
			"polished copper and warm ceramic/obsidian contrast survive both baked and detailed visuals")
	_check(cap.material_override.resource_name=="BoneCeramic" and cap.mesh is CylinderMesh
		and rig.carbon_collar.has_node("SealedOxbloodBadge") and rig.carbon_collar.get_child_count()==6
		and rig.carbon_collar.get_node("CarbonBand").material_override.albedo_texture!=null,
		"Super-only bone ceramic ornament keeps its solid graphic face and a woven-carbon band")
	_check(body.mesh.get_aabb().size.z>.75 and front.mesh.get_aabb().get_center().z<-.20
		and rig.chassis.find_children("*Shell*", "Skeleton3D", true, false).is_empty(),
		"the uploaded art is aligned and stripped to a static exterior")

	arsenal.super_charge=100
	_check(arsenal.activate_super(),"gameplay activates a real shotgun Super")
	arsenal.tick_timers(Arsenal.HEAVY_CONVERSION_TIME+.05)
	arsenal._process(Arsenal.HEAVY_CONVERSION_TIME+.05)
	_check(body.is_visible_in_tree() and front.is_visible_in_tree() and cap.is_visible_in_tree()
		and rig.carbon_collar.position.is_equal_approx(rig.carbon_collar_seat) and rig.extension.position==Vector3.ZERO,
		"Super adds a fitted end collar without dropping or deforming the approved front")
	arsenal.super_remaining=0.0
	arsenal._process(Arsenal.SUPER_REVERT_TIME+.05)
	_check(front.is_visible_in_tree() and not cap.is_visible_in_tree(),"expiry restores the approved base exterior")
	var display := Node3D.new()
	root.add_child(display)
	var just_display := Artist.new().build(0,"Breakbeam case",Color.WHITE)
	display.add_child(just_display.model)
	Room._route_weapon_display(just_display.model)
	Room._add_weapon_display_lighting(display)
	var lamp_rig := display.get_node("SharedWeaponDisplayLighting")
	var case_mesh := just_display.chassis.get_node("ApprovedBreakbeamExterior") as MeshInstance3D
	var held_mask: int = 1 << (preload("res://scripts/atrium_wall_mirrors.gd").HELD_VIEW_LAYER - 1)
	_check(lamp_rig.get_child_count()==2 and case_mesh.layers==(1|Room.WEAPON_DISPLAY_MASK)
		and body.layers==held_mask and (held_mask & Room.WEAPON_DISPLAY_MASK)==0
		and (1 & Room.WEAPON_DISPLAY_MASK)==0,"scoped exhibit lamps remain isolated from held geometry and world")
	for lamp: DirectionalLight3D in lamp_rig.get_children():
		_check(lamp.light_cull_mask==Room.WEAPON_DISPLAY_MASK and not lamp.shadow_enabled and lamp.sky_mode==DirectionalLight3D.SKY_MODE_LIGHT_ONLY,"a bounded shadow-free display lamp")
	display.free()
	var studio := Artist.new()
	var sample := studio.build(0,"Workshop Breakbeam",Color.WHITE)
	_check(sample.chassis.get_node("ApprovedBreakbeamExterior").mesh==body.mesh,"Workshop-style build reuses the same baked resource")
	sample.model.free()
	if failures==0:
		print("CRACKSHOT BREAKBEAM FINISH PASS: approved exterior and real Super-only carbon end cap")
	quit(int(failures>0))
