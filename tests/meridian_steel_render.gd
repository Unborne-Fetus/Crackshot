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


func _soffit_comparison(hub: Node3D,camera: Camera3D,soffit: MeshInstance3D) -> void:
	# Replay the marked Atrium position, pitched up at the actual canopy.
	var eye := Vector3(95.21,12.6165,62.6675)
	camera.global_position = hub.to_global(eye)
	camera.look_at(hub.to_global(eye+Vector3(-.99619,.44593,-.08716).normalized()*48.0))
	var intact := await _frame()
	soffit.hide()
	var missing := await _frame()
	soffit.show()
	var restored := await _frame()
	if intact==null or missing==null or restored==null or intact.get_size()!=FRAME_SIZE or missing.get_size()!=FRAME_SIZE or restored.get_size()!=FRAME_SIZE:
		_check(false,"arrival canopy needs actual full-resolution comparison frames")
		return
	var center := FRAME_SIZE/2
	var hits := 0
	for y in range(center.y-8,center.y+9,4):
		for x in range(center.x-8,center.x+9,4):
			var a := restored.get_pixel(x,y)
			var b := missing.get_pixel(x,y)
			var c := intact.get_pixel(x,y)
			var delta := absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
			var drift := absf(a.r-c.r)+absf(a.g-c.g)+absf(a.b-c.b)
			hits += int(delta>.06 and delta>drift*2.1+.004)
	_check(hits>=20,"visible roof fills the marked central sightline: "+str(hits)+"/25")
	_check(missing.save_png(OUTPUT+"03-arrival-roof-before.png")==OK,"save original arrival underside")
	_check(restored.save_png(OUTPUT+"03-arrival-roof-after.png")==OK,"save repaired arrival underside")

func _fixed_glazing_transmission(arena: Node3D,hub: Node3D,camera: Camera3D) -> void:
	# Sight through the original outboard museum pane, not a test pane.
	var base: Node3D = arena.open_world.base
	var sight: Vector3 = hub.to_global(Vector3(110,17.5,-13.))
	camera.global_position=hub.to_global(Vector3(128,17.5,-13.))
	camera.look_at(sight)
	arena.set_outdoor_view(true,true)
	base.update_exterior_glazing(camera.global_position)
	var pane: MeshInstance3D
	for glass: MeshInstance3D in hub.get_node("StarboardPanoramicMuseum").find_children("MuseumGalleryGlass*","MeshInstance3D",false,false):
		if is_equal_approx(glass.position.x,110.):
			pane=glass
			break
	if pane==null:
		_check(false,"real outboard pane missing")
		return
	var live := pane.material_override as StandardMaterial3D
	_check(live!=null and live.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and live.albedo_color.a<.11,
		"outside observer retains the exact low tint on the real pane")
	if live==null:
		return
	var witness := MeshInstance3D.new()
	var sample := BoxMesh.new()
	sample.size=Vector3(.1,1.0,1.0)
	witness.mesh=sample
	var signal_finish := StandardMaterial3D.new()
	signal_finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	signal_finish.albedo_color=Color("#ff10ee")
	witness.material_override=signal_finish
	hub.add_child(witness)
	witness.position=Vector3(106.,17.5,-13.)
	var clear := await _frame()
	var old := live.duplicate() as StandardMaterial3D
	old.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
	pane.material_override=old
	var opaque := await _frame()
	pane.material_override=live
	witness.queue_free()
	if clear==null or opaque==null or clear.get_size()!=FRAME_SIZE or opaque.get_size()!=FRAME_SIZE:
		_check(false,"valid outside-window comparison frames")
		return
	var visible := 0
	var blocked := 0
	var center := FRAME_SIZE/2
	for y in range(center.y-8,center.y+9,4):
		for x in range(center.x-8,center.x+9,4):
			var through := clear.get_pixel(x,y)
			var stopped := opaque.get_pixel(x,y)
			visible+=int(minf(through.r,through.b)-through.g>.32)
			blocked+=int(minf(stopped.r,stopped.b)-stopped.g<.16)
	print("PROVIDENCE 3 GLAZING: ",visible," transmitted center samples of 25; old opacity blocked ",blocked)
	_check(visible>=20 and blocked>=20,"camera sees the interior witness through the original intact pane only with clear glazing")
	_check(clear.save_png(OUTPUT+"04-ship-window-clear.png")==OK and opaque.save_png(OUTPUT+"04-ship-window-previous.png")==OK,
		"save glass transmission comparison")

func _validate_soffit(hub: Node3D) -> MeshInstance3D:
	var arrival := hub.get_node("StarboardArrival")
	var roof := arrival.get_node_or_null("IntegratedBowOverhang") as MeshInstance3D
	var soffit := arrival.get_node_or_null("IntegratedBowSoffit") as MeshInstance3D
	if roof==null or soffit==null:
		_check(false,"authored roof and visible underside exist")
		return null
	var source := roof.mesh.get_aabb()
	var underside := soffit.mesh.get_aabb()
	var up: PackedVector3Array = roof.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var down: PackedVector3Array = soffit.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	_check(absf(source.size.x-underside.size.x)<.002 and absf(source.size.z-underside.size.z)<.002 and absf(underside.size.y-.24)<.002 and (source.position+Vector3.DOWN*.24).is_equal_approx(underside.position),"closed underside matches the roof footprint and is 24cm deep")
	var top_faces := 0
	var underside_faces := 0
	for normal in up:
		top_faces += int(normal.y>.99)
	for normal in down:
		underside_faces += int(normal.y<-.99)
	var fascia_faces:=0
	for normal in down:
		fascia_faces+=int(absf(normal.y)<.01)
	_check(up.size()==6 and down.size()==30 and top_faces==6 and underside_faces==6 and fascia_faces==24,"closed overhead cladding has opposing skins and four vertical fascia faces")
	_check(roof.material_override==soffit.material_override and soffit.material_override is ShaderMaterial,"same live finish above and below")
	_check(arrival.has_node("IntegratedBowOverhangBody") and not arrival.has_node("IntegratedBowSoffitBody") and soffit.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"existing physical roof is the only collision and caster")
	return soffit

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
	var soffit := _validate_soffit(hub)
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
			if fixtures==walls:
				# Exterior jambs share one coat derived from the same brushed
				# steel, without coloring the original interior resource.
				var original: ShaderMaterial = base._materials[&"wall_steel"]
				_check(mat!=null and mat!=original and mat.shader==original.shader
					and mat==walls[0].material_override
					and mat.get_shader_parameter(&"station_exterior_charcoal")==true
					and original.get_shader_parameter(&"station_exterior_charcoal")!=true,
					"outer jambs share a charcoal-only variant of the original wall shader")
				if mat!=null:
					for parameter: StringName in [
						&"station_steel_finish", &"station_finish_detail", &"finish_color",
						&"finish_roughness", &"finish_metallic", &"surface_material_id"
					]:
						_check(mat.get_shader_parameter(parameter)==original.get_shader_parameter(parameter),
							"charcoal jamb retains exact brushed-steel recipe: "+String(parameter))
			else:
				_check(mat==base._materials[&"exposed_support"],"museum mullion still uses intended shared material")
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
		# This established A/B isolates the underlying brushed-steel
		# finish. The exterior coat has its own separate render A/B.
		var wall_material := wall.material_override as ShaderMaterial
		wall_material.set_shader_parameter(&"station_exterior_charcoal",false)
		await _pair("01-main-wall-panels",wall,base._materials[&"steel"])
		wall_material.set_shader_parameter(&"station_exterior_charcoal",true)
		var beam := beams[3] as MeshInstance3D
		camera.global_position = hub.to_global(beam.position+Vector3(3.8,-1.3,2.8))
		camera.look_at(hub.to_global(beam.position+Vector3(0,-1.3,0)))
		await _pair("02-exposed-museum-mullion",beam,base._materials[&"trim"])
		await _soffit_comparison(hub,camera,soffit)
		await _fixed_glazing_transmission(arena,hub,camera)
		camera.free()
	arena.free()
	if failures==0:
		print("CRACKSHOT MERIDIAN STEEL SETUP PASS" if headless else "CRACKSHOT MERIDIAN STEEL RENDER PASS")
	quit(int(failures>0))
