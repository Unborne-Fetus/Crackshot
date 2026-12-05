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
const ARMORY_Y := 9.65
const ARMORY_Z := 19.43
const BIKE_X := 8.2
# Only the earned Atrium showpiece is oversized. Keep the ridden and
# Workshop models on their authored scale and leave the berth footprint.
const SHOWCASE_BIKE_SCALE := 1.25
const LOCKER_X := 19.1
const WALL_Z := 14.6
const SURVEY_TABLE := Vector3(-17.10,DECK_Y,-16.02)
const GEAR := [
	&"minigun",&"rocket",&"grapple",&"impulse",&"glider",
	&"aegis",&"trailblazer",&"overdrive",&"medweave",&"phase"
]
const WARM := Color("#f1b677")
var _frame: Material
var _metal: Material
var _rubber: Material
var _glass: Material
var _pod_glass: StandardMaterial3D
var _charge_lens: StandardMaterial3D
var _accent: Material
var _rack: StaticBody3D
var _park: Node3D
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
	_pod_glass = _paint("#7dece695",.12,.20)
	_pod_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pod_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_charge_lens = _paint("#64e4db",.14,.25)
	_charge_lens.emission_enabled = true
	_charge_lens.emission = Color("#64d9d5")
	_charge_lens.emission_energy_multiplier = .58
	_accent = _paint("#b17742",.73,.38)
	_rack = StaticBody3D.new()
	_rack.name = "QuartersCollision"
	_rack.collision_mask = 0
	add_child(_rack)
	_build_bunk()
	_build_armory()
	_build_bike_berth()
	_build_gear_wall()
	_build_survey_table()
	_batch_static_furniture()

func sync_rewards(rewards: Dictionary) -> void:
	if not _built:
		return
	var earned := bool(rewards.get(&"motorcycle",false))
	if earned and not is_instance_valid(_bike):
		var bike := Bike.new()
		bike.parked_display = true
		# Center the enlarged wheelbase on the existing berth. In the
		# stand's sideways pose, original model -Z points toward -X.
		var center_x := -(Bike.FRONT_VISUAL_AXLE.z+Bike.REAR_VISUAL_AXLE.z)*.5*SHOWCASE_BIKE_SCALE
		bike.position = Vector3(center_x,.235,.0)
		bike.rotation.y = PI*.5
		_park.add_child(bike)
		bike.get_node("Chassis").scale = Vector3.ONE*SHOWCASE_BIKE_SCALE
		_bike = bike
		_build_parked_collision(bike)
	elif not earned and is_instance_valid(_bike):
		_bike.hide()
		var collision := _bike.get_node_or_null("ParkedMotorcycleCollision") as StaticBody3D
		if is_instance_valid(collision):
			collision.collision_layer = 0
		_bike.queue_free()
		_bike = null
	for id: StringName in _slots:
		_slots[id].display.visible = bool(rewards.get(id,false))

func _build_bunk() -> void:
	var p := Vector3(BED_X,DECK_Y,WALL_Z)
	var bunk := _zone("CrewBunk",p)
	# The low open foot end is the original approach. The armored collar
	# and smoked observation canopy surround only the head of the cradle.
	_part(bunk,"PodFooting",Vector3(0,.19,0),Vector3(1.72,.32,2.81),_frame,.11)
	_part(bunk,"PodHousing",Vector3(0,.40,0),Vector3(1.90,.46,2.93),_metal,.18)
	_part(bunk,"RecliningCradle",Vector3(0,.63,-.13),Vector3(1.49,.22,2.45),_rubber,.094)
	_part(bunk,"HeadCradle",Vector3(0,.73,.91),Vector3(1.08,.18,.49),_rubber,.081)
	_part(bunk,"ChargeControl",Vector3(0,.54,-1.48),Vector3(.81,.135,.10),_glass,.030)
	for i in 5:
		_part(bunk,"ChargeIndicator",Vector3(-.248+float(i)*.124,.544,-1.535),
			Vector3(.091,.027,.014),_charge_lens,.008)
	for side: float in [-1.0,1.0]:
		_part(bunk,"SideCharger",Vector3(side*.89,.71,-.29),Vector3(.17,.38,1.96),_frame,.075)
		_part(bunk,"ChargeRail",Vector3(side*.92,.908,-.31),Vector3(.048,.031,1.79),_charge_lens,.012)
		for z: float in [-.93,-.69,-.45,.95,1.19]:
			_part(bunk,"HeatVent",Vector3(side*.951,.40,z),Vector3(.029,.15,.093),_glass,.014)
		_solid(p+Vector3(side*.89,.71,-.29),Vector3(.17,.38,1.94))
	const ARCS := 10
	for i in ARCS:
		var a := PI*float(i)/ARCS
		var b := PI*float(i+1)/ARCS
		var from := Vector2(cos(a)*.94,.67+sin(a)*1.46)
		var to := Vector2(cos(b)*.94,.67+sin(b)*1.46)
		var mid := (from+to)*.5
		var width := from.distance_to(to)
		var roll := atan2(to.y-from.y,to.x-from.x)
		var pane := Vector3(mid.x,mid.y,.91)
		_part(bunk,"CanopyGlass",pane,Vector3(width+.015,.042,1.25),_pod_glass,.010).rotation.z = roll
		for z: float in [.245,1.57]:
			var rim := Vector3(mid.x,mid.y,z)
			_part(bunk,"ArmoredCanopyRib",rim,Vector3(width+.048,.105,.13),_metal,.029).rotation.z = roll
		_solid(p+pane,Vector3(width+.008,.080,1.33),roll)
	_part(bunk,"ReactorBackplate",Vector3(0,.93,1.57),Vector3(1.76,1.57,.15),_frame,.19)
	_part(bunk,"CoreStatus",Vector3(0,1.04,1.478),Vector3(.56,.095,.045),_charge_lens,.012)
	_solid(p+Vector3(0,.36,0),Vector3(1.89,.72,2.93))
	_solid(p+Vector3(0,.93,1.57),Vector3(1.75,1.57,.15))
	_label(bunk,"CHARGING POD",Vector3(0,2.28,.246),.0048,WARM)

func can_rest(world_point: Vector3) -> bool:
	var p := to_local(world_point)-Vector3(BED_X,DECK_Y,WALL_Z)
	# Front and both sides are reachable, not the corridor behind the wall.
	return _built and absf(p.y)<.62 and absf(p.x)<2.10 and p.z>-2.64 and p.z<1.20

func rest_camera_pose(phase: float) -> Transform3D:
	# Same authored coordinates and travel arc as the old rest action.
	# The open foot and vaulted canopy keep the camera path unobstructed.
	var center := Vector3(BED_X,DECK_Y,WALL_Z)
	var sit_eye := Vector3(0.0,1.66,.12)
	var pillow_eye := Vector3(0.0,1.05,.91)
	var sit_basis := Basis.looking_at(Vector3(0.0,-.65,-1.0))
	var pillow_basis := Basis.looking_at(Vector3(0.0,.94,-.34))
	return global_transform * Transform3D(sit_basis.slerp(pillow_basis,phase),center+sit_eye.lerp(pillow_eye,phase))

func _build_survey_table() -> void:
	# Empty bay between the rear glazing and diagonal walking space. Keep
	# this a low, wordless landmark rather than another interactive menu.
	var table := _zone("BasinSurveyTable",SURVEY_TABLE)
	for side: float in [-1.0,1.0]:
		var x := side*1.34
		_part(table,"SurfaceAnchor",Vector3(x,.095,0),Vector3(.46,.19,1.20),_frame,.061)
		_part(table,"Pedestal",Vector3(x,.50,0),Vector3(.37,.89,.46),_metal,.082)
		_part(table,"ServiceLine",Vector3(x,.57,.236),Vector3(.17,.36,.023),_accent,.010)
		_solid(SURVEY_TABLE+Vector3(x,.47,0),Vector3(.38,.92,.48))
	_part(table,"SurveyDesk",Vector3(0,1.00,0),Vector3(3.91,.30,1.55),_metal,.10)
	_part(table,"InsetScreen",Vector3(0,1.155,0),Vector3(3.49,.041,1.28),_glass,.019)
	for side: float in [-1.0,1.0]:
		_part(table,"PoweredRim",Vector3(side*1.79,1.17,0),Vector3(.035,.024,1.27),_charge_lens,.010)
	_solid(SURVEY_TABLE+Vector3(0,1.02,0),Vector3(3.87,.31,1.51))
	# Small layered contour polygons give the impression of a lit terrain
	# survey from the original camera without any new shaders or lights.
	var strokes: Array[SurfaceTool] = [SurfaceTool.new(),SurfaceTool.new()]
	for layer in strokes:
		layer.begin(Mesh.PRIMITIVE_TRIANGLES)
	_survey_contour(strokes,Vector2(-.65,-.07),Vector2(.82,.42),.14,.077)
	_survey_contour(strokes,Vector2(.66,.08),Vector2(.60,.38),1.26,.062)
	for i in strokes.size():
		var traces := MeshInstance3D.new()
		traces.name = "SurveyContourLayer%d"%i
		traces.mesh = strokes[i].commit()
		traces.material_override = _charge_lens if i==0 else _accent
		table.add_child(traces)
		_static.append(traces)

func _survey_contour(strokes: Array[SurfaceTool],center: Vector2,radius: Vector2,phase: float,rise: float) -> void:
	for tier in 4:
		var point_scale := 1.0-float(tier)*.21
		var height := 1.185+float(tier)*rise
		var previous := Vector3.ZERO
		var stroke := strokes[tier%strokes.size()]
		for k in 11:
			var azimuth := TAU*float(k)/10.0
			var jitter := 1.0+.15*cos(3.0*azimuth+phase)+.075*sin(2.0*azimuth-phase)
			var offset := Vector2(cos(azimuth),sin(azimuth))*radius*jitter*point_scale
			var point := Vector3(center.x+offset.x,height,center.y+offset.y)
			if k>0:
				var side := Vector3.UP.cross(point-previous).normalized()*.014
				for pos: Vector3 in [previous-side,previous+side,point+side,previous-side,point+side,point-side]:
					stroke.set_normal(Vector3.UP)
					stroke.add_vertex(pos)
			previous = point

func _build_armory() -> void:
	var p := Vector3(ARMORY_X,ARMORY_Y,ARMORY_Z)
	var wall := _zone("Armory",p)
	# Match the previous case envelope and collision footprint: two recessed
	# rows share one support backing, clear of the walkway and the window.
	_part(wall,"WallBacking",Vector3(0,1.04,.12),Vector3(6.34,1.88,.23),_frame,.07)
	for y: float in [.27,1.06,1.93]:
		_part(wall,"CaseEdge",Vector3(0,y,-.13),Vector3(6.36,.105,.43),_metal,.033)
	var artist := WeaponModels.new()
	for i in Arsenal.WEAPONS.size():
		var x := (float(i)-1.5)*1.54
		var issued := _zone("WeaponBay%d"%i,Vector3(x,.66,0),wall)
		var super_bay := _zone("SuperBay%d"%i,Vector3(x,1.48,0),wall)
		_build_weapon_display(issued,artist,i,false)
		_build_weapon_display(super_bay,artist,i,true)
	_solid(p+Vector3(0,1.02,-.09),Vector3(6.34,1.94,.66))

func _build_weapon_display(slot: Node3D,artist: RefCounted,index: int,enhanced: bool) -> void:
	_part(slot,"InsetPanel",Vector3(0,0,-.005),Vector3(1.46,.70,.10),_glass,.052)
	var spec: Dictionary = Arsenal.WEAPONS[index]
	var rig: Dictionary = artist.build(index,spec.name,spec.accent)
	var model: Node3D = rig.model
	slot.add_child(model)
	if index==1:
		Gridline.apply(rig)
		Opalite.new().install(rig)
	if enhanced:
		artist.apply_form(rig,1.0,0.0)
		if index==2:
			# Orient the genuine second Super sidearm alongside the first,
			# not behind it as it would be in a side-on first-person pose.
			rig.secondary.position = Vector3(.018,.13,.32)
			rig.secondary.rotation = Vector3(0,.07,.10)
	# The first-person form solver sets the root transform. Replace that
	# pose only after applying the kit so every display is a side profile.
	model.rotation = Vector3(0,PI*.5,0)
	model.position = Vector3.ZERO
	model.scale = Vector3.ONE
	rig.firing.hide()
	rig.offhand.hide()
	var display_name := ("SuperModel%d" if enhanced else "IssuedModel%d") % index
	var geometry := _bake_display_geometry(model,slot,display_name)
	var bounds := geometry.mesh.get_aabb()
	var fit := minf(1.12,minf(1.38/bounds.size.x,.62/bounds.size.y))
	geometry.scale = Vector3.ONE*fit
	geometry.position = Vector3(-bounds.get_center().x*fit,-bounds.get_center().y*fit,-.085-bounds.end.z*fit)
	geometry.visibility_range_end = 47.0

func _bake_display_geometry(model: Node3D, slot: Node3D, display_name: String) -> MeshInstance3D:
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
	display.name = display_name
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
		# Bake dimensions into each shape instead of scaling a physics node.
		shape.size = spec[1]*SHOWCASE_BIKE_SCALE
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = spec[0]*SHOWCASE_BIKE_SCALE
		body.add_child(collider)

func _build_gear_wall() -> void:
	var p := Vector3(LOCKER_X,DECK_Y,WALL_Z+.36)
	var wall := _zone("GearDisplay",p)
	_part(wall,"Frame",Vector3(0,1.08,0),Vector3(6.88,2.14,.82),_frame,.12)
	_part(wall,"Header",Vector3(0,2.12,-.41),Vector3(6.92,.19,.09),_accent,.03)
	for i in GEAR.size():
		var px := (float(i%5)-2.0)*1.31
		var py := 1.53-float(floori(float(i)/5.0))*.86
		var id: StringName = GEAR[i]
		var holder := _zone(String(id).capitalize()+"Display",Vector3(px,py,0),wall)
		_part(holder,"CaseSeat",Vector3(0,0,-.429),Vector3(1.18,.68,.12),_glass,.048)
		var item := _zone("EarnedItem",Vector3(0,-.028,-.54),holder)
		item.rotation.z = -.36
		_build_token(item,i)
		item.hide()
		_slots[id]={"display":item}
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

func _solid(at: Vector3,size: Vector3,roll := 0.0) -> void:
	var volume := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	volume.shape = block
	volume.position = at
	volume.rotation.z = roll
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
