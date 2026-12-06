extends SceneTree
## In-engine A/B captures on the actual Meridian station. Only the two
## audited material bindings change between frames; geometry and light do not.
const Arena := preload("res://scripts/arena.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const FRAME_SIZE := Vector2i(960,540)
const OUTPUT := "res://build/meridian-steel-render/"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT MERIDIAN STEEL RENDER FAIL: ",what)

func _frame() -> Image:
	for _i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _pair(label: String, target: GeometryInstance3D, previous: Material) -> void:
	var initial := await _frame()
	var override := target.material_override
	target.material_override = previous
	var before := await _frame()
	target.material_override = override
	var after := await _frame()
	if initial == null or before == null or after == null:
		_check(false,label+" missing frame")
		return
	if initial.get_size()!=FRAME_SIZE or before.get_size()!=FRAME_SIZE or after.get_size()!=FRAME_SIZE:
		_check(false,label+" report must contain actual 960x540 frames")
		return
	_check(before.save_png(OUTPUT+label+"-before.png")==OK,label+" save before")
	_check(after.save_png(OUTPUT+label+"-after.png")==OK,label+" save after")
	var hits := 0
	var stable := 0
	for y in range(16,FRAME_SIZE.y-16,3):
		for x in range(16,FRAME_SIZE.x-16,3):
			var a := after.get_pixel(x,y)
			var b := before.get_pixel(x,y)
			var c := initial.get_pixel(x,y)
			var delta := absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
			var drift := absf(a.r-c.r)+absf(a.g-c.g)+absf(a.b-c.b)
			if delta > .024 and delta > drift*2.1 + .004:
				hits += 1
			elif delta < .009:
				stable += 1
	print("MERIDIAN STEEL ",label,": ",hits," confirmed comparison samples, ",stable," unchanged")
	_check(hits>=28 and stable>=500,label+" material changes visibly while surroundings remain unchanged")

func _run() -> void:
	var headless := DisplayServer.get_name()=="headless"
	if not headless:
		root.size = FRAME_SIZE
		_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))==OK,"capture directory")
	Catalog.apply_render_atlases()
	var arena := Arena.new()
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.set_outdoor_view(false,true)
	var base: Node3D = arena.open_world.base
	base.set_physics_process(false)
	var hub: Node3D = base._new_hub
	var walls := hub.find_children("RecessedPortalJamb*","MeshInstance3D",true,false)
	var beams := hub.find_children("MuseumGlazingMullion*","MeshInstance3D",true,false)
	_check(walls.size()==2,"two real brushed steel arrival jambs")
	_check(beams.size()==23,"museum retains 23 glazing mullions outside the new bridge opening")
	var jambs := hub.find_children("MuseumBridgeJamb*","MeshInstance3D",true,false)
	_check(jambs.size()==2,"two steel jambs frame the new passage")
	for jamb: MeshInstance3D in jambs:
		_check(jamb.material_override==base._materials[&"exposed_support"],"doorway jamb retains structural steel finish")
	for fixtures: Array in [walls,beams]:
		for fixture: MeshInstance3D in fixtures:
			var mat := fixture.material_override as ShaderMaterial
			_check(mat!=null and mat.get_shader_parameter(&"surface_material_id")==Catalog.id(&"meridian_steel")
				and mat.get_shader_parameter(&"exposed_bare_metal")==true,
				"actual rebuilt structural steel is atlas-bound and polished: "+String(fixture.name))
			_check(mat==base._materials[&"wall_steel" if fixtures==walls else &"exposed_support"],"fixture uses intended shared material")
	for pair: Array in [["PortKeel/FlightDeck",&"terrazzo"],["StarboardArrival/SlopingArrivalLane",&"ribbed_rubber"],["StarboardPanoramicMuseum/ContinuousMuseumRoof",&"ceramic_tile"]]:
		var part := hub.get_node_or_null(pair[0]) as MeshInstance3D
		var mat := part.material_override as ShaderMaterial if part!=null else null
		_check(mat!=null and mat.get_shader_parameter(&"surface_material_id")==Catalog.id(pair[1]),"real rebuilt surface retains "+String(pair[1]))
	if failures==0 and not headless:
		# Test the underlying steel independently of the station-local lighting.
		for mat: ShaderMaterial in base._atrium_steel_materials:
			mat.set_shader_parameter(&"station_all_steel",false)
		var camera := Camera3D.new()
		camera.fov = 60.0
		camera.far = 2800.0
		root.add_child(camera)
		camera.make_current()
		var wall := walls[0] as MeshInstance3D
		camera.global_position = hub.to_global(wall.position+Vector3(6.8,.5,14.0))
		camera.look_at(hub.to_global(wall.position+Vector3(0,0,9.7)))
		await _pair("01-main-wall-panels",wall,base._materials[&"steel"])
		var beam := beams[3] as MeshInstance3D
		camera.global_position = hub.to_global(beam.position+Vector3(3.8,-1.3,2.8))
		camera.look_at(hub.to_global(beam.position+Vector3(0,-1.3,0)))
		await _pair("02-exposed-museum-mullion",beam,base._materials[&"trim"])
		camera.free()
	arena.free()
	if failures==0:
		print("CRACKSHOT MERIDIAN STEEL SETUP PASS" if headless else "CRACKSHOT MERIDIAN STEEL RENDER PASS")
	quit(int(failures>0))
