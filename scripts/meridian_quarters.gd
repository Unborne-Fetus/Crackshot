extends Node3D
## Atrium furnishings in the former fixed seating band. Displays are read-only:
## campaign rewards remain the only source of truth and nothing here auto-equips.
const Chamfer := preload("res://scripts/field_chamfer.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const WeaponModels := preload("res://scripts/arsenal_models.gd")
const Gridline := preload("res://scripts/gridline_finish.gd")
const Opalite := preload("res://scripts/gridline_opalite.gd")
const Bike := preload("res://scripts/motorcycle_presentation.gd")
const DECK_Y := 9.0
const BED_X := -19.0
const ARMORY_X := -10.2
const ARMORY_Z := 19.43
const BIKE_X := 8.2
const LOCKER_X := 19.1
const WALL_Z := 14.6
const GEAR := [
	[&"minigun","MINIGUN"],[&"rocket","ROCKET KIT"],[&"grapple","GRAPPLE"],
	[&"impulse","IMPULSE"],[&"glider","GLIDER"],[&"aegis","AEGIS"],
	[&"trailblazer","TRAILBLAZER"],[&"overdrive","OVERDRIVE"],
	[&"medweave","MEDWEAVE"],[&"phase","PHASE"]
]
const INK := Color("#b8cabd")
const WARM := Color("#f1b677")
var _frame: Material
var _metal: Material
var _rubber: Material
var _glass: Material
var _cloth: Material
var _canvas: Material
var _accent: Material
var _inlays: Material
var _rack: StaticBody3D
var _park: Node3D
var _bike_marker: Label3D
var _bike: Node3D
var _slots: Dictionary = {}
var _static: Array[MeshInstance3D] = []
var _built := false

func build(carbon: Material = null, cobalt: Material = null) -> void:
	if _built:
		return
	_built = true
	name = "MeridianQuarters"
	_frame = _paint("#252e34",.72,.48)
	_metal = cobalt if cobalt!=null else _paint("#748583",.83,.34)
	_rubber = carbon if carbon!=null else _paint("#131c22",.13,.76)
	_glass = _paint("#162831",.46,.23)
	_cloth = _paint("#7e8a7b",.06,.91)
	_canvas = _paint("#46564d",.04,.92)
	_accent = _paint("#b17742",.73,.38)
	_inlays = _paint("#503226",.16,.42)
	_rack = StaticBody3D.new()
	_rack.name = "QuartersCollision"
	_rack.collision_mask = 0
	add_child(_rack)
	_build_bunk()
	_build_armory()
	_build_bike_berth()
	_build_gear_wall()
	_batch_static_furniture()

func sync_rewards(rewards: Dictionary) -> void:
	if not _built:
		return
	var earned := bool(rewards.get(&"motorcycle",false))
	if earned and not is_instance_valid(_bike):
		var bike := Bike.new()
		bike.parked_display = true
		bike.position = Vector3(.0,.235,.0)
		bike.rotation.y = PI*.5
		_park.add_child(bike)
		_bike = bike
		_build_parked_collision(bike)
	elif not earned and is_instance_valid(_bike):
		_bike.hide()
		var collision := _bike.get_node_or_null("ParkedMotorcycleCollision") as StaticBody3D
		if is_instance_valid(collision):
			collision.collision_layer = 0
		_bike.queue_free()
		_bike = null
	_bike_marker.text = "MOTORCYCLE   /   DOCKED" if earned else "MOTORCYCLE   /   BERTH EMPTY"
	_bike_marker.modulate = WARM if earned else INK
	for id: StringName in _slots:
		var item: Dictionary = _slots[id]
		var ready := bool(rewards.get(id,false))
		item.display.visible = ready
		item.status.text = "ON DISPLAY" if ready else "RESERVED"
		item.status.modulate = WARM if ready else INK

func _build_bunk() -> void:
	var p := Vector3(BED_X,DECK_Y,WALL_Z)
	var bunk := _zone("CrewBunk",p)
	_part(bunk,"Footing",Vector3(0,.19,0),Vector3(1.78,.32,2.81),_frame,.07)
	_part(bunk,"Frame",Vector3(0,.39,0),Vector3(1.88,.21,2.93),_metal,.06)
	_part(bunk,"Mattress",Vector3(0,.55,0),Vector3(1.73,.28,2.74),_cloth,.124)
	_part(bunk,"Quilt",Vector3(0,.70,-.48),Vector3(1.69,.11,1.70),_canvas,.06)
	for z in [-1.14,-.83,-.52,-.21,.10]:
		_part(bunk,"QuiltSeam",Vector3(0,.756,z),Vector3(1.54,.010,.012),_cloth,.003)
	_part(bunk,"Pillow",Vector3(0,.775,.91),Vector3(1.06,.19,.56),_cloth,.085)
	_part(bunk,"Rail",Vector3(0,.72,1.49),Vector3(1.94,1.26,.15),_frame,.038)
	_part(bunk,"Headrest",Vector3(0,.96,1.40),Vector3(1.73,.60,.14),_inlays,.036)
	_solid(p+Vector3(0,.34,0),Vector3(1.89,.68,2.93))
	_solid(p+Vector3(0,.77,1.49),Vector3(1.94,1.33,.16))
	_label(bunk,"CREW   /   REST",Vector3(0,1.63,1.28),.006,WARM)

func can_rest(world_point: Vector3) -> bool:
	var p := to_local(world_point)-Vector3(BED_X,DECK_Y,WALL_Z)
	# Front and both sides are reachable, not the corridor behind the wall.
	return _built and absf(p.y)<.62 and absf(p.x)<2.10 and p.z>-2.64 and p.z<1.20

func _build_armory() -> void:
	var p := Vector3(ARMORY_X,DECK_Y,ARMORY_Z)
	var wall := _zone("Armory",p)
	# Anchor the case to the Atrium wall without taking up the walkway.
	# The open presentation uses the same four models/calibration as play.
	_part(wall,"WallBacking",Vector3(0,1.04,.12),Vector3(6.34,1.88,.23),_frame,.07)
	_part(wall,"ServiceHeader",Vector3(0,1.93,-.13),Vector3(6.36,.16,.43),_metal,.033)
	var artist := WeaponModels.new()
	for i in Arsenal.WEAPONS.size():
		var x := (float(i)-1.5)*1.54
		var slot := _zone("WeaponBay%d"%i,Vector3(x,1.20,0),wall)
		_part(slot,"InsetPanel",Vector3(0,0,-.005),Vector3(1.46,.95,.10),_glass,.058)
		_part(slot,"SupportShelf",Vector3(0,-.49,-.22),Vector3(1.49,.12,.48),_metal,.025)
		_part(slot,"LabelRail",Vector3(0,-.61,-.37),Vector3(1.49,.15,.072),_frame,.024)
		for hook: float in [-.37,.37]:
			_part(slot,"Mount",Vector3(hook,-.14,-.19),Vector3(.075,.20,.26),_accent,.018)
		var spec: Dictionary = Arsenal.WEAPONS[i]
		var rig: Dictionary = artist.build(i,spec.name,spec.accent)
		var model: Node3D = rig.model
		model.rotation.y = PI*.5
		model.position = Vector3([.34,.24,.09,.42][i],.03,-.259)
		model.scale *= 1.12
		# All orientation/render adjustments stay on the display copy.
		slot.add_child(model)
		rig.firing.hide()
		rig.offhand.hide()
		if i==1:
			Gridline.apply(rig)
			Opalite.new().install(rig)
		var geometry := _bake_display_geometry(model,slot,i)
		geometry.visibility_range_end = 47.0
		_label(slot,String(spec.name).to_upper(),Vector3(0,-.61,-.409),.0041,INK)
	_label(wall,"MERIDIAN   /   ARMORY",Vector3(0,2.23,-.31),.009,WARM)
	_solid(p+Vector3(0,1.02,-.09),Vector3(6.34,1.94,.66))

func _bake_display_geometry(model: Node3D, slot: Node3D, index: int) -> MeshInstance3D:
	var batches: Dictionary = {}
	var inverse := slot.global_transform.affine_inverse()
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not part.visible or not part.is_visible_in_tree() or part.mesh==null:
			continue
		var placement := inverse*part.global_transform
		for surface in part.mesh.get_surface_count():
			var paint := part.get_active_material(surface)
			if not batches.has(paint):
				var layer := SurfaceTool.new()
				layer.begin(Mesh.PRIMITIVE_TRIANGLES)
				layer.set_material(paint)
				batches[paint] = layer
			(batches[paint] as SurfaceTool).append_from(part.mesh,surface,placement)
	var merged := ArrayMesh.new()
	for layer: SurfaceTool in batches.values():
		layer.commit(merged)
	var display := MeshInstance3D.new()
	display.name = "IssuedModel%d"%index
	display.mesh = merged
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slot.add_child(display)
	model.hide()
	model.queue_free()
	return display

func _build_bike_berth() -> void:
	var p := Vector3(BIKE_X,DECK_Y,WALL_Z-.20)
	_park = _zone("MotorcycleBerth",p)
	_part(_park,"Platform",Vector3(0,.11,0),Vector3(4.72,.22,2.12),_frame,.052)
	_part(_park,"DeckInset",Vector3(0,.217,0),Vector3(4.52,.031,1.94),_rubber,.014)
	for z in [-.83,.83]:
		_part(_park,"BerthStripes",Vector3(0,.237,z),Vector3(4.26,.022,.07),_accent,.009)
		for i in 7:
			_part(_park,"TieDown",Vector3(-1.95+float(i)*.65,.247,z),Vector3(.12,.026,.105),_metal,.012)
	_part(_park,"Identifier",Vector3(0,.86,1.02),Vector3(3.57,.37,.14),_frame,.035)
	_bike_marker = _label(_park,"MOTORCYCLE   /   BERTH EMPTY",Vector3(0,.89,.934),.006,INK)
	_solid(p+Vector3(0,.11,0),Vector3(4.72,.22,2.12))

func _build_parked_collision(bike: Node3D) -> void:
	# The display is solid; the player's mounted bike never receives these
	# shapes. Approximate the silhouette without blocking air beside the tires.
	var body := StaticBody3D.new()
	body.name = "ParkedMotorcycleCollision"
	body.collision_mask = 0
	bike.add_child(body)
	for spec: Array in [
		[Bike.FRONT_VISUAL_AXLE,Vector3(.38,.63,.58)],
		[Bike.REAR_VISUAL_AXLE,Vector3(.47,.63,.58)],
		[Vector3(0,.62,-.40),Vector3(.64,.69,1.84)],
		[Vector3(0,1.08,-.92),Vector3(.84,.20,.34)]]:
		var shape := BoxShape3D.new()
		shape.size = spec[1]
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = spec[0]
		body.add_child(collider)

func _build_gear_wall() -> void:
	var p := Vector3(LOCKER_X,DECK_Y,WALL_Z+.36)
	var wall := _zone("GearDisplay",p)
	_part(wall,"Frame",Vector3(0,1.08,0),Vector3(6.88,2.14,.82),_frame,.12)
	_part(wall,"Header",Vector3(0,2.12,-.41),Vector3(6.92,.19,.09),_accent,.03)
	_label(wall,"EARNED   /   FIELD GEAR",Vector3(0,2.49,-.48),.008,WARM)
	for i in GEAR.size():
		var px := (float(i%5)-2.0)*1.31
		var py := 1.53-float(floori(float(i)/5.0))*.86
		var layout: Array = GEAR[i]
		var holder := _zone(String(layout[0]).capitalize()+"Display",Vector3(px,py,0),wall)
		_part(holder,"CaseSeat",Vector3(0,0,-.429),Vector3(1.18,.68,.12),_glass,.048)
		_part(holder,"Nameplate",Vector3(0,-.31,-.507),Vector3(1.11,.155,.029),_metal,.014)
		_label(holder,layout[1],Vector3(0,-.286,-.532),.0035,Color("#e9f0e5"))
		var status := _label(holder,"RESERVED",Vector3(0,.230,-.511),.0029,INK)
		_part(holder,"UpperHook",Vector3(-.27,.095,-.508),Vector3(.07,.082,.075),_metal,.018)
		_part(holder,"LowerHook",Vector3(.27,-.122,-.508),Vector3(.07,.082,.075),_metal,.018)
		var item := _zone("EarnedItem",Vector3(0,-.028,-.54),holder)
		item.rotation.z = -.36
		_build_token(item,i)
		item.hide()
		_slots[layout[0]]={"display":item,"status":status}
	_solid(p+Vector3(0,1.07,-.055),Vector3(6.88,2.14,.93))

func _build_token(parent: Node3D,index: int) -> void:
	# Different profile, cut and finish for each compact reward cartridge.
	# These are physical display modules, not equippable copies or pickups.
	var width := .42+float(index%3)*.09
	_part(parent,"RewardModule",Vector3.ZERO,Vector3(width,.223,.097),_metal,.042)
	_part(parent,"Inlay",Vector3(0,-.012,-.057),Vector3(width*.78,.113,.025),_accent,.025)
	for i in 4:
		if ((index+1)&(1<<i))!=0:
			_part(parent,"IdentificationMark",Vector3((float(i)-1.5)*.077,-.012,-.076),Vector3(.028,.084,.012),_rubber,.006)

func _zone(tag: String,at: Vector3,parent: Node3D=null) -> Node3D:
	var group := Node3D.new()
	group.name = tag
	group.position = at
	(parent if parent!=null else self).add_child(group,true)
	return group

func _part(parent: Node3D,tag: String,at: Vector3,size: Vector3,paint: Material,bevel: float) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.name = tag
	view.mesh = Chamfer.make_sized(size,bevel)
	view.material_override = paint
	view.position = at
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view,true)
	if parent.name!=&"EarnedItem":
		_static.append(view)
	return view

func _batch_static_furniture() -> void:
	var materials := {}
	var inverse := global_transform.affine_inverse()
	for part in _static:
		var paint := part.material_override
		if not materials.has(paint):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surface.set_material(paint)
			materials[paint] = surface
		var batch: SurfaceTool = materials[paint]
		batch.append_from(part.mesh,0,inverse*part.global_transform)
		part.hide()
		part.queue_free()
	var mesh := ArrayMesh.new()
	for surface: SurfaceTool in materials.values():
		surface.commit(mesh)
	var batched := MeshInstance3D.new()
	batched.name = "FurnishingGeometry"
	batched.mesh = mesh
	batched.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batched)
	_static.clear()

func _solid(at: Vector3,size: Vector3) -> void:
	var volume := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	volume.shape = block
	volume.position = at
	_rack.add_child(volume)

func _label(parent: Node3D,caption: String,at: Vector3,scale_px: float,tint: Color) -> Label3D:
	var sign := Label3D.new()
	sign.font_size=60
	sign.pixel_size=scale_px
	sign.outline_size=5
	sign.text=caption
	sign.modulate=tint
	sign.rotation.y=PI
	sign.position=at
	parent.add_child(sign)
	return sign

func _paint(hex: String,metal: float,rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color=Color(hex)
	material.metallic=metal
	material.roughness=rough
	return material
