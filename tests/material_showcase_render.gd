extends SceneTree
## Ten paired views of the shipped game geometry. "Before" disables only
## atlas contribution for the named material; no art, pose or lights change.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Bore := preload("res://scripts/frontier_tunnels.gd")
const Road := preload("res://scripts/frontier_road.gd")
const Hub := preload("res://scripts/meridian_look.gd")
const District := preload("res://scripts/fortress_district.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const OUTPUT := "res://build/material-showcase/"
const FRAME_SIZE := Vector2i(960,540)
const MIX := &"surface_material_mix"
var _headless := false
var _failures := 0
var _pairs := 0
var _camera: Camera3D
var _world: Node3D
var _level: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		printerr("CRACKSHOT MATERIAL SHOWCASE FAIL: ",message)

func _frame() -> Image:
	for _i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _diff(a: Color,b: Color) -> float:
	return absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)

func _spread(image: Image) -> int:
	var shades := {}
	for y in range(10,image.get_height()-10,11):
		for x in range(10,image.get_width()-10,13):
			var c:=image.get_pixel(x,y)
			shades[Vector3i(int(c.r*31),int(c.g*31),int(c.b*31))]=true
	return shades.size()

func _mix_for(materials: Array) -> Array:
	var knobs: Array = []
	for m: Variant in materials:
		if m is ShaderMaterial:
			var n: Variant = m.get_shader_parameter(MIX)
			if n!=null and float(n)>0.0:
				knobs.append([m,MIX,0.0,n])
	return knobs

func _collect_materials(node: Node, path: String, found: Array) -> void:
	var geometry := node as GeometryInstance3D
	if geometry != null:
		var mesh: Mesh
		if geometry is MultiMeshInstance3D and geometry.multimesh!=null:
			mesh=geometry.multimesh.mesh
		elif geometry is MeshInstance3D:
			mesh=geometry.mesh
		var candidates: Array = [geometry.material_override]
		if mesh!=null:
			for i in mesh.get_surface_count():
				candidates.append(mesh.surface_get_material(i))
				if geometry is MeshInstance3D:
					candidates.append(geometry.get_surface_override_material(i))
		for m: Variant in candidates:
			if m is ShaderMaterial and m.shader!=null and m.shader.resource_path==path and not found.has(m):
				found.append(m)
	for child: Node in node.get_children():
		_collect_materials(child,path,found)

func _pose(eye: Vector3, target: Vector3, fov: float, stream := true) -> void:
	_camera.global_position=eye
	_camera.look_at(target)
	_camera.fov=fov
	if stream:
		for _i in 13:
			_world.update_view(eye,false)

func _pair(label: String, knobs: Array) -> void:
	_pairs += 1
	_check(not knobs.is_empty(),label+" has real active finish controls")
	if _headless:
		print("MATERIAL SHOWCASE SETUP ",label," toggles=",knobs.size())
		return
	var initial := await _frame()
	for k: Array in knobs:
		k[0].set_shader_parameter(k[1],k[2])
	var before := await _frame()
	for k: Array in knobs:
		k[0].set_shader_parameter(k[1],k[3])
	var after := await _frame()
	if initial==null or before==null or after==null or initial.is_empty() or before.is_empty() or after.is_empty():
		_check(false,label+" missing frame")
		return
	# Preserve captures even when a material coverage threshold is missed.
	var file := OUTPUT+label
	_check(before.save_jpg(file+"-before.jpg",.92)==OK,label+" before saved")
	_check(after.save_jpg(file+"-after.jpg",.92)==OK,label+" after saved")
	_check(initial.get_size()==FRAME_SIZE and before.get_size()==FRAME_SIZE and after.get_size()==FRAME_SIZE,
		label+" fixed 960x540 capture")
	if initial.get_size()!=before.get_size() or before.get_size()!=after.get_size():
		return
	_check(_spread(before)>=25 and _spread(after)>=25,label+" nonblank/varied frames")
	var hits := 0
	var stable := 0
	for y in range(25,after.get_height()-25,3):
		for x in range(25,after.get_width()-25,3):
			var a:=after.get_pixel(x,y)
			var b:=before.get_pixel(x,y)
			var c:=initial.get_pixel(x,y)
			var delta:=_diff(a,b)
			hits += int(delta>.023 and delta>_diff(a,c)*2.20+.004)
			stable += int(delta<.008)
	print("CRACKSHOT MATERIAL SHOWCASE PAIR ",label,": ",hits," atlas-difference / ",stable," stable samples")
	if hits<28:
		_check(false,label+" atlas response below threshold: "+str(hits))

func _frontage() -> Array:
	var site: Vector2=World.POIS[0][1]
	var look: Vector3=_world._world(site,_world.height_at(site)+2.6)
	for _i in 15:
		_world.update_view(look,false)
	var picks: Array = []
	var best:=INF
	for tile: Node3D in _world.chunks.values():
		if tile.is_queued_for_deletion() or tile.get_node_or_null("FortressDistrict")==null:
			continue
		var origin: Vector2=_world._map(tile.global_position)
		var extent:=Vector2.ONE*World.CELL
		var area:=District.build_bounds(origin,extent,site)
		var plan:=District._plan(origin,0)
		for lot: Dictionary in District._lots(area,site,plan):
			var point: Vector2=lot.at
			var distance:=point.distance_to(site)
			if distance<best:
				best=distance
				picks=[lot,tile.get_node("FortressDistrict")]
	return picks

func _run() -> void:
	_headless=DisplayServer.get_name()=="headless"
	if not _headless:
		root.size=FRAME_SIZE
		_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))==OK,"capture directory")
	Catalog.apply_render_atlases()
	_level=Arena.new()
	root.add_child(_level)
	_level.build()
	_level.set_physics_process(false)
	_level.set_process(false)
	_world=_level.open_world
	_camera=Camera3D.new()
	_camera.far=3800.0
	root.add_child(_camera)
	_camera.make_current()
	_world._water_mat.set_shader_parameter(&"water_time",.76)
	_world._terrain_mat.set_shader_parameter(&"wet_optics_time",.76)
	for mesh: Mesh in _world._undergrowth_mesh:
		mesh.surface_get_material(0).set_shader_parameter(&"flora_time",1.0)
	for i in range(6,_world._growth_mesh.size()):
		_world._growth_mesh[i].surface_get_material(0).set_shader_parameter(&"flora_time",1.0)
	var materials: Array=[]
	_collect_materials(_level,Hub.FINISH.resource_path,materials)
	var hub_set:=_mix_for(materials)
	var hub:Node3D=_world.base._new_hub
	_level.set_outdoor_view(false,true)
	_pose(hub.to_global(Vector3(93.5,13.3,62.0)),hub.to_global(Vector3(96.25,11.08,53.0)),63.,false)
	await _pair("01-meridian-atrium-floor-and-trim",hub_set)
	# Inspect the actual deck and brushed frames of the glazed bridge.
	var bridge:Node3D=hub.get_node("SkybridgeBelowTrack")
	var bridge_deck:MeshInstance3D=bridge.get_node("BridgeDeck")
	var frame_material:Material=_world.base._materials[&"exposed_support"]
	_check(bridge_deck.material_override==_world.base._materials[&"deck"],"bridge deck uses the shared hub floor material")
	var mullions:=0
	for part:Node in bridge.get_children():
		if part is MeshInstance3D and String(part.name).begins_with("BridgeGlazingMullion") and part.material_override==frame_material:
			mullions+=1
	_check(mullions==30,"all thirty bridge mullions use the brushed support material")
	_pose(hub.to_global(Vector3(-52.5,12.65,1.45)),hub.to_global(Vector3(-56.57,11.9,4.18)),58.,false)
	await _pair("02-meridian-west-threshold-and-rail",_mix_for([bridge_deck.material_override,frame_material]))

	_level.set_outdoor_view(true)
	var run: Dictionary=_world._tunnels[0]
	var approach: float=-Bore.DECK_EXTENSION-6.0
	var road_at: Vector2=run.a+run.dir*approach+run.cross*2.25
	var road_target: Vector2=run.a+run.dir*(approach+13.)+run.cross*.8
	_pose(_world._world(road_at,_world._rendered_height(road_at)+2.4),
		_world._world(road_target,_world._rendered_height(road_target)+.1),62.0)
	await _pair("03-frontier-road-aggregate",_mix_for([Road.material()]))
	var cursor:=lerpf(float(run.roof_first),float(run.roof_last),.24)
	var entrance: Vector2=run.a+run.dir*cursor-run.cross*1.7
	var liner: Vector2=run.a+run.dir*(cursor+13.0)+run.cross*3.5
	_pose(_world._world(entrance,Bore.deck(run,cursor)+2.1),
		_world._world(liner,Bore.deck(run,cursor+13.0)+3.1),59.0)
	await _pair("04-transit-bore-slab-liner",_mix_for([_world._liner_mesh.material]))

	var terrain: ShaderMaterial=_world._terrain_mat
	var ground_off:=_mix_for([terrain])
	for item: Array in [
		["05-western-prism-dry-wash",Vector2(-2380,933),Vector2(-4.8,6.2)],
		["06-meridian-foothills-clay-and-rock",World.HUB_MAP+Vector2(-251.0,233.0),Vector2(-3.0,6.5)],
	]:
		var location: Vector2=item[1]
		var aim: Vector2=location+item[2]
		_pose(_world._world(location,_world._rendered_height(location)+3.2),
			_world._world(aim,_world._rendered_height(aim)+.1),61.0)
		await _pair(item[0],ground_off)

	# Keep both landscapes as real in-game replacements for the rejected
	# wood finish. The new unpublished bark has not been sampled.
	var cinder := Vector2(3020,7260)
	var slope_aim := Vector2(-5.5,6.0)
	_pose(_world._world(cinder,_world._rendered_height(cinder)+3.0),
		_world._world(cinder+slope_aim,_world._rendered_height(cinder+slope_aim)+.1),58.0)
	await _pair("07-cinder-field-volcanic-ground",ground_off)
	var varied: Vector3=_world._world(Vector2(1179,364),World.WATER_LEVEL)
	_pose(varied+Vector3(5.0,14.3,5.0),varied,54.0)
	await _pair("08-basin-shoreline-pattern-variation",[[terrain,&"surface_variation",0.0,1.0]])

	var city:=_frontage()
	if city.is_empty():
		_check(false,"no visible real outpost front")
	else:
		var lot: Dictionary=city[0]
		var district: Node3D=city[1]
		var front:=FloatSign.from_yaw(lot.yaw)
		var facade: Vector2=lot.at+Vector2(0.0,-front*float(lot.d)*.5)
		var outside:=facade+Vector2(-2.1,-front*7.8)
		# Northern/southern frontage is authored from each lot's yaw.
		_pose(_world._world(outside,_world._rendered_height(outside)+2.75),
			_world._world(facade,_world._rendered_height(lot.at)+4.6),62.0,false)
		var finishes: Array=[]
		_collect_materials(district,"res://shaders/field_surfaces.gdshader",finishes)
		await _pair("09-hollow-outpost-street-frontage",_mix_for(finishes))

	var shore: Vector3=_world._world(Vector2(1195,363),World.WATER_LEVEL)
	_pose(shore+Vector3(9.0,7.5,5.0),shore+Vector3(-2.6,-.2,-.7),56.0)
	var sand: Array=[]
	for key: StringName in [&"surface_dry_sand_id",&"surface_wet_sand_id"]:
		var slot: Variant=terrain.get_shader_parameter(key)
		if slot!=null and int(slot)>=0:
			sand.append([terrain,key,-1,slot])
	await _pair("10-lake-rippled-bank-and-wet-sand",sand)

	_check(_pairs==10,"exactly ten pairs, got %d" % _pairs)
	if _failures==0:
		print("CRACKSHOT MATERIAL SHOWCASE ", "SETUP PASS" if _headless else "RENDER PASS",": ",_pairs," matched pairs")
	_level.free()
	_camera.free()
	quit(0 if _failures==0 else 1)

class FloatSign:
	static func from_yaw(yaw: float) -> float:
		return 1.0 if absf(yaw)<.01 else -1.0
