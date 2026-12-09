extends CanvasLayer

const ShipIdentity := preload("res://scripts/ship_identity.gd")
## A read-only inspection room; a single articulated asset in its own world.
signal closed

const Arsenal = preload("res://scripts/arsenal.gd")
const WeaponModels = preload("res://scripts/arsenal_models.gd")
const Gridline = preload("res://scripts/gridline_finish.gd")
const Opalite = preload("res://scripts/gridline_opalite.gd")
const Body = preload("res://scripts/first_person_body.gd")
const Marshal := preload("res://scripts/bronze_marshal.gd")
const Bike = preload("res://scripts/motorcycle_presentation.gd")
const PlayerHeight := preload("res://scripts/player.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Commander = preload("res://scripts/commander.gd")
const Fauna = preload("res://scripts/basin_fauna_actor.gd")
const FaunaSpecies = preload("res://scripts/basin_fauna_species.gd")
const Flora = preload("res://scripts/basin_flora.gd")
const FLORA_CANOPY := preload("res://materials/basin_canopy_bark.tres")
const FLORA_UNDERSTORY := preload("res://shaders/basin_understory.gdshader")
const Turret = preload("res://scripts/fortress_turret.gd")
const RampSentinel := preload("res://scripts/ramp_sentinel.gd")
const CleaningSpray := preload("res://scripts/hub_cleaning_spray.gd")
const CleaningCloth := preload("res://scripts/cleaning_cloth.gd")
const Geology = preload("res://scripts/basin_geology.gd")
const Nature := preload("res://scripts/basin_natural_formations.gd")
const Architecture := preload("res://scripts/workshop_architecture.gd")
const GROUPS := ["Field gear", "Hostiles & dummies", "Wildlife", "Plant life", "Infrastructure"]

var catalog: Array[Dictionary] = []
var _stage: SubViewport
var _orbit: Node3D
var _asset: Node3D
var _camera: Camera3D
var _group: OptionButton
var _index: ItemList
var _title: Label
var _annotation: Label
var _turn: HSlider
var _zoom: HSlider
var _active_id := -1
var _frame_size := 2.5
var _center := Vector3.ZERO
var _weapon_models: RefCounted
var _flora_canopy_material: ShaderMaterial
var _flora_understory_material: ShaderMaterial

func _flora_material(canopy: bool) -> ShaderMaterial:
	# The detailed gallery uses the field's exact UV shading, but keeps
	# specimen roots and silhouettes static for physical display bounds.
	if canopy:
		if _flora_canopy_material==null:
			_flora_canopy_material=FLORA_CANOPY.duplicate() as ShaderMaterial
			_flora_canopy_material.set_shader_parameter(&"museum_preview",true)
			_flora_canopy_material.set_meta(&"workshop_bake_tint",Color.WHITE)
		return _flora_canopy_material
	if _flora_understory_material==null:
		_flora_understory_material=ShaderMaterial.new()
		_flora_understory_material.shader=FLORA_UNDERSTORY
		_flora_understory_material.set_shader_parameter(&"museum_preview",true)
		_flora_understory_material.set_meta(&"workshop_bake_tint",Color.WHITE)
	return _flora_understory_material

func _ready() -> void:
	layer = 70
	_build_catalog()
	_build_display()
	_select_group(0)
	_close_button.grab_focus()

func _add(group: int, id: String, title: String, source: StringName, variant: int=0) -> void:
	catalog.append({"group":group,"id":id,"title":title,"source":source,"variant":variant})

func _build_catalog() -> void:
	_add(0,"field_suit","Bronze Marshal" if Marshal.available() else ShipIdentity.NAME + " field suit",&"suit")
	_add(0,"sugilite_cruiser","Sugilite cruiser",&"bike")
	_add(0,"hub_polisher","Hub cleaning spray",&"polisher")
	_add(0,"siege_bore","Siege Bore / Reward",&"reward",0)
	_add(0,"warden_rotor","Warden Rotor / Reward",&"reward",1)
	for i in Arsenal.WEAPONS.size():
		var data: Dictionary = Arsenal.WEAPONS[i]
		_add(0,"arsenal_%d"%i,data.name,&"weapon",i)
		_add(0,"super_%d"%i,data.name+" / "+data.super.capitalize(),&"super",i)
	_add(1,"dummy","Training crash dummy",&"dummy")
	for i in 3:
		_add(1,"remnant_%d"%i,["Remnant / Viridian","Remnant / Amber","Remnant / Violet"][i],&"remnant",i)
	for i in Commander.PROFILES.size():
		_add(1,"commander_%d"%i,String(Commander.PROFILES[i][0]).capitalize(),&"commander",i)
	for i in Fauna.SPECIES_NAMES.size():
		_add(2,"fauna_%d"%i,String(Fauna.SPECIES_NAMES[i]).capitalize(),&"fauna",i)
	for i in FaunaSpecies.ROWS.size():
		var species := FaunaSpecies.FIRST+i
		_add(2,"fauna_%d"%species,String(FaunaSpecies.info(species)[0]).capitalize(),&"fauna",species)
	for i in Flora.LARGE_NAMES.size():
		_add(3,"canopy_%d"%i,Flora.LARGE_NAMES[i],&"canopy",i)
		_add(3,"understory_%d"%i,Flora.GROUND_NAMES[i],&"understory",i)
	_add(4,"base_turret",ShipIdentity.NAME + " defense turret",&"turret",0)
	_add(4,"outpost_turret","Fortress pulse turret",&"turret",1)
	_add(4,"basin_arch","Basin stone arch",&"arch")
	for i in Nature.ROWS.size():
		_add(4,"natural_formation_%02d"%i,Nature.ROWS[i][0],&"nature",i)
	for i in range(Flora.ORIGINAL_GROUND_COUNT,Flora.SECONDARY_GROUND_COUNT):
		_add(3,"understory_%d"%i,Flora.GROUND_NAMES[i],&"secondary_plant",i)
	for i in range(3,Enemy.RemnantSculpt.FORM_COUNT):
		_add(1,"remnant_%d"%i,"Remnant / "+Enemy.RemnantSculpt.FORM_NAMES[i],&"remnant",i)
	_add(0,"cleaning_cloth","Microfiber cleaning towel",&"cloth")
	# Append new entries so existing baked specimen IDs remain stable.
	for i in range(Flora.SECONDARY_GROUND_COUNT,Flora.GROUND_NAMES.size()):
		_add(3,"understory_%d"%i,Flora.GROUND_NAMES[i],&"secondary_plant",i)
	for i in Architecture.NAMES.size():
		_add(4,"architecture_%02d"%i,Architecture.NAMES[i],&"architecture",i)

var _close_button: Button
func _label(copy: String, size_px: int, color: Color) -> Label:
	var text := Label.new()
	text.text = copy
	text.add_theme_font_size_override("font_size",size_px)
	text.add_theme_color_override("font_color",color)
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return text

func _build_display() -> void:
	var ink := Color("#edede4")
	var muted := Color("#9eb6c2")
	var panel := ColorRect.new()
	panel.name = "ModelGalleryPanel"
	panel.color = Color("#111e28")
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margins := MarginContainer.new()
	panel.add_child(margins)
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:
		margins.add_theme_constant_override("margin_"+edge,12)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	margins.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var heading := _label("SURFACE WORKSHOP / MODEL GALLERY",18,ink)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	_close_button = Button.new()
	_close_button.text = "BACK"
	_close_button.pressed.connect(close)
	header.add_child(_close_button)
	if not OS.has_feature("web"):
		column.add_child(_label("N: mark  ·  Hold N: open report",12,muted))
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation",12)
	column.add_child(middle)
	var inventory := VBoxContainer.new()
	inventory.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory.size_flags_stretch_ratio = .36
	middle.add_child(inventory)
	_group = OptionButton.new()
	for title: String in GROUPS:
		_group.add_item(title)
	_group.item_selected.connect(_select_group)
	inventory.add_child(_group)
	_index = ItemList.new()
	_index.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_index.clip_contents = true
	_index.item_selected.connect(func(row: int): select_model(int(_index.get_item_metadata(row))))
	inventory.add_child(_index)
	var viewing := VBoxContainer.new()
	viewing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewing.size_flags_stretch_ratio = 1.0
	middle.add_child(viewing)
	_title = _label("",20,ink)
	viewing.add_child(_title)
	_annotation = _label("",13,muted)
	viewing.add_child(_annotation)
	var container := SubViewportContainer.new()
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.clip_contents = true
	container.stretch = true
	container.resized.connect(_frame_camera)
	viewing.add_child(container)
	_stage = SubViewport.new()
	_stage.name = "InspectionViewport"
	_stage.size = Vector2i(512,384)
	_stage.own_world_3d = true
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_stage.positional_shadow_atlas_size = 0
	container.add_child(_stage)
	var scene := Node3D.new()
	_stage.add_child(scene)
	var world_light := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#203644")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e3efff")
	env.ambient_light_energy = .74
	var sky := Sky.new()
	var dome := ProceduralSkyMaterial.new()
	dome.sky_top_color = Color("#4e6372")
	dome.sky_horizon_color = Color("#c0d1d7")
	dome.ground_horizon_color = Color("#9c9282")
	dome.ground_bottom_color = Color("#233541")
	sky.sky_material = dome
	env.sky = sky
	world_light.environment = env
	scene.add_child(world_light)
	for config: Array in [[Vector3(-40,32,0),Color("#fff1db"),1.6],[Vector3(-18,-125,0),Color("#afd8ff"),.9]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = config[0]
		lamp.light_color = config[1]
		lamp.light_energy = config[2]
		scene.add_child(lamp)
	_orbit = Node3D.new()
	scene.add_child(_orbit)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = .01
	_camera.far = 150.0
	scene.add_child(_camera)
	_camera.current = true
	var adjustments := HBoxContainer.new()
	adjustments.add_theme_constant_override("separation",10)
	viewing.add_child(adjustments)
	_turn = _slider(adjustments,"Rotate",-180.0,180.0,0.0,1.0)
	_zoom = _slider(adjustments,"Zoom",.75,2.5,1.0,.025)
	_turn.value_changed.connect(func(_value: float): _frame_camera())
	_zoom.value_changed.connect(func(_value: float): _frame_camera())

func _slider(row: HBoxContainer, copy: String, lo: float, hi: float, start: float, step: float) -> HSlider:
	var caption := _label(copy,13,Color("#bcd3df"))
	caption.custom_minimum_size.x = 42
	row.add_child(caption)
	var slider := HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.value = start
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(30,28)
	slider.tooltip_text = copy
	row.add_child(slider)
	return slider

func _select_group(group: int) -> void:
	_index.clear()
	for model_id in catalog.size():
		var item: Dictionary = catalog[model_id]
		if item.group != group:
			continue
		# A terse list prevents long variant names from widening the stage.
		_index.add_item(String(item.title))
		_index.set_item_metadata(_index.item_count-1,model_id)
	if _index.item_count > 0:
		_index.select(0)
		select_model(int(_index.get_item_metadata(0)))

func select_model(id: int) -> void:
	if not is_instance_valid(_orbit) or id<0 or id>=catalog.size() or id==_active_id:
		return
	if is_instance_valid(_asset):
		_asset.free()
	_active_id = id
	var item: Dictionary = catalog[id]
	_asset = Node3D.new()
	_asset.name = "Asset_"+String(item.id)
	_orbit.add_child(_asset)
	_build_asset(_asset,item.source,item.variant)
	var bounds := _bounds(_asset,Transform3D.IDENTITY)
	_center = bounds.get_center()
	_frame_size = maxf(bounds.size.length()*1.08,.36)
	_title.text = item.title
	_annotation.text = "%s  /  Read-only game model" % GROUPS[int(item.group)]
	_turn.set_value_no_signal(0)
	_zoom.set_value_no_signal(1)
	_frame_camera()

func _build_asset(target: Node3D, source: StringName, variant: int) -> void:
	match source:
		&"weapon", &"super", &"reward":
			if _weapon_models==null:
				_weapon_models = WeaponModels.new()
			var spec: Dictionary = Arsenal.WEAPONS[variant]
			var rig: Dictionary = _weapon_models.build(variant,spec.name,spec.accent)
			target.add_child(rig.model)
			if variant==1:
				Gridline.apply(rig)
				Opalite.new().install(rig)
				if source!=&"reward":
					WeaponModels.GridlineConcept.install(rig)
			if source==&"super":
				_weapon_models.apply_form(rig,1.0,0.0)
			elif source==&"reward":
				_weapon_models.apply_form(rig,0.0,0.0,0,true)
				_weapon_models.update_reward_shell(rig,true)
			rig.firing.hide()
			rig.offhand.hide()
		&"suit":
			var imported := Marshal.build(false)
			if is_instance_valid(imported):
				target.add_child(imported)
				return
			var model := Body.new()
			target.add_child(model)
			model.set_model_preview(true)
			model.pose(target.global_transform,Vector3.ZERO,0.0,true,false,false,false,0.0)
			for side in 2:
				var sign_side := -1.0 if side==0 else 1.0
				var rest := Vector3(sign_side*.215,1.15,.18)
				var elbow := rest+Vector3(sign_side*.068,-.23,.009)
				var wrist := rest+Vector3(sign_side*.084,-.42,-.015)
				var into := _camera.global_transform.affine_inverse()*target.global_transform
				var arm: PackedVector3Array = [into*rest,into*(rest.lerp(elbow,.68)),into*elbow,into*wrist]
				model.set_arm_performance(side,_camera,arm)
				if _weapon_models==null:
					_weapon_models = WeaponModels.new()
				var glove: Node3D = _weapon_models.build_field_glove(target,"FieldGlove%d"%side,side==0,false).node
				glove.position = wrist
				glove.rotation.x = -PI*.5
				glove.show()
		&"bike":
			var model := Bike.new()
			# Build the same model without a rider, rider fragments, or
			# active cockpit systems; hiding old part names missed the
			# newer continuous first-person sleeves.
			model.parked_display = true
			model.process_mode = Node.PROCESS_MODE_DISABLED
			target.add_child(model)
			model.show()
		&"polisher":
			target.add_child(CleaningSpray.new())
		&"cloth":
			target.add_child(CleaningCloth.new())
		&"dummy", &"remnant", &"commander":
			var actor: CharacterBody3D = Commander.new() if source==&"commander" else Enemy.new()
			actor.process_mode = Node.PROCESS_MODE_DISABLED
			actor.exterior_creature = source!=&"dummy"
			if source==&"dummy":
				# Display the actual tall yellow tutorial fit, not the old orange shell.
				actor.set_meta(&"awareness_squad",&"tutorial")
			if source==&"remnant":
				actor.remnant_archetype = variant
			elif source==&"commander":
				actor.configure_commander(variant)
			target.add_child(actor)
			if source==&"dummy":
				# Match the standing player reference in this read-only museum.
				# Campaign actors and their physical dimensions are untouched.
				var dummy_bounds := _bounds(actor,Transform3D.IDENTITY)
				if dummy_bounds.size.y>.01:
					actor.scale=Vector3.ONE*(PlayerHeight.STAND_HEIGHT/dummy_bounds.size.y)
			actor.remove_from_group(&"arena_enemy")
			actor.collision_layer = 0
			actor.collision_mask = 0
			target.set_meta(&"preview_actor",actor)
			target.set_meta(&"preview_variant",variant)
		&"fauna":
			var animal := Fauna.new()
			animal.process_mode = Node.PROCESS_MODE_DISABLED
			animal.prepare_preview(variant)
			# Visual-only specimen: do not run configure()/habitat assembly.
			if variant>=FaunaSpecies.FIRST:
				# Oblique idle pose reveals the new bodies, fins and wing spans
				# from the main aisle without a moving, ticking preview.
				animal.rotation.y = deg_to_rad(29.0)
			target.add_child(animal)
			animal._build_visual()
			animal.collision_layer = 0
			animal.collision_mask = 0
			target.set_meta(&"preview_actor",animal)
			target.set_meta(&"preview_variant",variant)
		&"canopy", &"understory":
			var plants := Flora.new()
			var paint := _flora_material(source==&"canopy")
			var mesh := MeshInstance3D.new()
			mesh.mesh = plants.canopy(variant,paint) if source==&"canopy" else plants.understory(variant,paint)
			target.add_child(mesh)
			# Representative field-grown plant sizes, not normalized source
			# geometry. Canopies are reduced and labeled by the room if large.
			if source==&"canopy":
				var rise: Vector2 = Flora.HEIGHTS[variant]
				var spread: Vector2 = Flora.WIDTH_RATIO[variant]
				var height := (rise.x+rise.y)*.5
				var width := height*(spread.x+spread.y)*.5
				mesh.scale = Vector3(width,height,width)
			else:
				var height := 2.16 if variant==2 else 1.085  # Mid-range shore / dry stand.
				mesh.scale = Vector3(.76*height,height,.76*height)
		&"turret":
			if variant==0:
				if _weapon_models==null:
					_weapon_models = WeaponModels.new()
				var turret := RampSentinel.build(target,_weapon_models,Color("#67ddd8"))
				turret.casing.collision_layer = 0
			else:
				var turret := Turret.new()
				turret.setup("workshop",{})
				turret.process_mode = Node.PROCESS_MODE_DISABLED
				target.add_child(turret)
				turret.remove_from_group(&"crackshot_target")
				turret.collision_layer = 0
		&"secondary_plant":
			var plants := Flora.new()
			var paint := _flora_material(false)
			var specimen := MeshInstance3D.new()
			specimen.mesh=plants.understory(variant,paint)
			target.add_child(specimen)
		&"architecture":
			var exhibit := MeshInstance3D.new()
			exhibit.mesh = Architecture.mesh(variant)
			target.add_child(exhibit)
		&"nature":
			var exhibit := MeshInstance3D.new()
			exhibit.mesh = Nature.mesh(variant)
			target.add_child(exhibit)
		&"arch":
			var mesh := MeshInstance3D.new()
			mesh.mesh = Geology.arch(7.4,4.9,1.35,-.4,.2,139,Color("#997c68"))
			mesh.material_override = Geology.finish()
			target.add_child(mesh)

static func animate_asset(target: Node3D, delta: float) -> void:
	if not target.has_meta(&"preview_actor"):
		return
	var actor: Node = target.get_meta(&"preview_actor")
	if is_instance_valid(actor) and actor.has_method(&"preview_idle"):
		actor.call(&"preview_idle",delta,int(target.get_meta(&"preview_variant",0)))

func _process(delta: float) -> void:
	if visible and is_instance_valid(_asset) and _asset.has_meta(&"preview_actor"):
		animate_asset(_asset,delta)
		_stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func _bounds(node: Node3D, pose: Transform3D) -> AABB:
	var box := AABB()
	if node is MeshInstance3D and node.mesh!=null and node.layers!=0 and node.is_visible_in_tree():
		box = pose * node.mesh.get_aabb()
	for child: Node in node.get_children():
		if child is Node3D and child.is_visible_in_tree():
			var extent := _bounds(child,pose*child.transform)
			if extent.has_volume():
				box = box.merge(extent) if box.has_volume() else extent
	return box

func _frame_camera() -> void:
	if not is_instance_valid(_camera) or not is_instance_valid(_zoom) or _active_id<0:
		return
	var aspect := float(_stage.size.x)/maxf(_stage.size.y,1)
	_camera.size = _frame_size/maxf(minf(aspect,1.0),.2)/_zoom.value
	var yaw := deg_to_rad(128.0+_turn.value)
	var reach := maxf(2.0,_frame_size*1.25)
	_camera.position = _center+Vector3(sin(yaw),.31,cos(yaw))*reach
	_camera.look_at(_center)
	# Only render when opening, choosing a model, or manipulating the camera.
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func workshop_context() -> String:
	return "Surface Workshop / Models" if _active_id<0 else "Surface Workshop / Models / "+str(catalog[_active_id].title)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if is_queued_for_deletion():
		return
	hide()
	closed.emit()
	queue_free()
