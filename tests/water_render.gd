extends SceneTree
## Supported GL Compatibility render check against the actual v0.109 shader.
## Native terrain and production water mesh share a fixed camera throughout.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const OldShader := preload("res://tests/fixtures/basin_water_v109.gdshader")
const OUTPUT := "res://build/water-render/"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT WATER RENDER FAIL: ",description)

func _frame() -> Image:
	for i in range(5):
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image!=null and not image.is_empty())
	return image

func _save(image: Image, title: String) -> void:
	_check(image.save_png(OUTPUT+title+".png")==OK,"save "+title)

func _delta(a: Color, b: Color) -> float:
	return absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)

func _lights(color: Color) -> float:
	return color.r*.25 + color.g*.61 + color.b*.14

func _settle(world: Node3D, location: Vector3) -> void:
	for _i: int in range(14):
		world.update_view(location,false)

func _near_water(world: Node3D) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for tile: Node3D in world.chunks.values():
		var water := tile.get_node_or_null("WaterSurface") as MeshInstance3D
		if is_instance_valid(water) and not water.is_queued_for_deletion():
			result.append(water)
	return result

func _sample(image: Image, camera: Camera3D, at: Vector3) -> Color:
	var scale := Vector2(image.get_size())/camera.get_viewport().get_visible_rect().size
	var screen := camera.unproject_position(at)*scale
	var p := Vector2i(screen.round())
	var color := Color(0,0,0,0)
	for y in range(-2,3):
		for x in range(-2,3):
			var xi := clampi(p.x+x,0,image.get_width()-1)
			var yi := clampi(p.y+y,0,image.get_height()-1)
			color += image.get_pixel(xi,yi)
	return color/25.0

func _marker(stage: Node3D, at: Vector3, tone: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size=Vector3(.65,.08,.76)
	var ink := StandardMaterial3D.new()
	ink.albedo_color=Color(tone)
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.disable_receive_shadows=true
	box.material=ink
	node.mesh=box
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position=at
	stage.add_child(node)
	return node

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("CRACKSHOT WATER RENDER FAIL: this needs a supported Compatibility display")
		quit(1)
		return
	_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))==OK,"create output")
	root.size=Vector2i(900,608)
	Catalog.apply_render_atlases()
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_physics_process(false)
	level.set_outdoor_view(true)
	var world: Node3D=level.open_world
	var camera := Camera3D.new()
	camera.fov=62.0
	camera.far=3800.0
	root.add_child(camera)
	camera.make_current()
	# Surveyed northern bank of authored basin 0, 1.9 m local depth.
	var center: Vector3=world._world(Vector2(1180,374),World.WATER_LEVEL)
	var at := center+Vector3(.85,5.65,2.95)
	_settle(world,at)
	camera.global_position=at
	camera.look_at(center)
	var water := _near_water(world)
	_check(not water.is_empty(),"atlas scene streamed actual Basin lake")
	var old := ShaderMaterial.new()
	old.shader=OldShader
	for tile: MeshInstance3D in water:
		tile.material_override=old
	var finish: ShaderMaterial=world._water_mat
	var terrain: ShaderMaterial=world._terrain_mat
	terrain.set_shader_parameter(&"wet_optics_strength",0.0)
	var opaque := await _frame()
	_save(opaque,"01-basin-v109")
	for tile: MeshInstance3D in water:
		tile.hide()
	var bed := await _frame()
	for tile: MeshInstance3D in water:
		tile.material_override=finish
		tile.show()
	finish.set_shader_parameter(&"water_time",0.7)
	terrain.set_shader_parameter(&"wet_optics_time",0.7)
	terrain.set_shader_parameter(&"wet_optics_strength",1.0)
	var clear := await _frame()
	_save(clear,"02-basin-clear")
	var covered := 0
	var restored := 0
	for y in range(roundi(clear.get_height()*.42),roundi(clear.get_height()*.73),4):
		for x in range(roundi(clear.get_width()*.29),roundi(clear.get_width()*.71),4):
			var target := bed.get_pixel(x,y)
			var v109_error := _delta(target,opaque.get_pixel(x,y))
			if v109_error>.07:
				covered+=1
				restored+=int(_delta(target,clear.get_pixel(x,y))+.021 < v109_error)
	_check(covered>95 and float(restored)>float(covered)*.47,
		"actual bed preserved across shallow water: %d improved / %d old-water occluded" % [restored,covered])

	# Compare the actual submerged sediment directly, without the water
	# surface or moving glints masking a rain-induced ground color change.
	var saved_eye := camera.global_transform
	var bed_map := Vector2(1180,374)
	var bed_height: float = world._rendered_height(bed_map)
	_check(World.WATER_LEVEL-bed_height>.8,"rain isolation sample is submerged")
	var bed_center: Vector3 = world._world(bed_map,bed_height)
	camera.global_position=bed_center+Vector3.UP*2.0
	camera.look_at(bed_center,Vector3.FORWARD)
	for tile: MeshInstance3D in water:
		tile.hide()
	terrain.set_shader_parameter(&"wet_optics_strength",0.0)
	world.set_rain_wetness(0.)
	var bed_dry := await _frame()
	world.set_rain_wetness(1.)
	var bed_rain := await _frame()
	var changed := 0
	for y in range(roundi(bed_dry.get_height()*.44),roundi(bed_dry.get_height()*.56),4):
		for x in range(roundi(bed_dry.get_width()*.44),roundi(bed_dry.get_width()*.56),4):
			changed += int(_delta(bed_dry.get_pixel(x,y),bed_rain.get_pixel(x,y))>.02)
	_check(changed<=2,"rain does not darken the submerged bed: %d changed samples" % changed)
	_save(bed_dry,"07-submerged-dry")
	_save(bed_rain,"08-submerged-rain")
	world.set_rain_wetness(0.)
	terrain.set_shader_parameter(&"wet_optics_strength",1.0)
	for tile: MeshInstance3D in water:
		tile.show()
	camera.global_transform=saved_eye

	# Optical witness: two ordinary opaque surfaces below water must retain
	# distinct colors. A foreground marker must still occlude water fully.
	var witness := Node3D.new()
	root.add_child(witness)
	var lower := _marker(witness,center+Vector3(-.62,-.43,-.15),"#debd83")
	var dark := _marker(witness,center+Vector3(.52,-.43,-.15),"#18222c")
	var front := _marker(witness,center+Vector3(.2,.31,.94),"#61b89f")
	for tile: MeshInstance3D in water:
		tile.hide()
	var unobstructed := await _frame()
	for tile: MeshInstance3D in water:
		tile.show()
	var witness_clear := await _frame()
	var l := lower.position+Vector3.UP*.04
	var d := dark.position+Vector3.UP*.04
	var f := front.position+Vector3.UP*.04
	var dry_contrast := absf(_lights(_sample(unobstructed,camera,l))-_lights(_sample(unobstructed,camera,d)))
	var wet_contrast := absf(_lights(_sample(witness_clear,camera,l))-_lights(_sample(witness_clear,camera,d)))
	var front_delta := _delta(_sample(unobstructed,camera,f),_sample(witness_clear,camera,f))
	_check(dry_contrast>.22 and wet_contrast>dry_contrast*.46,
		"objects below water remain distinct: %.3f / %.3f" % [wet_contrast,dry_contrast])
	_check(front_delta<.022,"foreground depth remains opaque: %.3f delta" % front_delta)
	_save(witness_clear,"03-depth-witness")
	witness.free()

	# Face the existing Basin sun through a shallower camera. Same world
	# and frozen framing, but a different wave time must move real glints.
	camera.global_position=center+Vector3(1.48,3.15,3.60)
	camera.look_at(center)
	finish.set_shader_parameter(&"water_time",.4)
	terrain.set_shader_parameter(&"wet_optics_time",.4)
	var glint_a := await _frame()
	finish.set_shader_parameter(&"water_time",2.08)
	terrain.set_shader_parameter(&"wet_optics_time",2.08)
	var glint_b := await _frame()
	var moved := 0
	var strong := 0
	for y in range(roundi(glint_a.get_height()*.27),roundi(glint_a.get_height()*.72),3):
		for x in range(roundi(glint_a.get_width()*.28),roundi(glint_a.get_width()*.72),3):
			var c1 := glint_a.get_pixel(x,y)
			var c2 := glint_b.get_pixel(x,y)
			moved += int(_delta(c1,c2)>.043)
			strong += int(maxf(_lights(c1),_lights(c2))>.59 and maxf(c1.r-c1.b,c2.r-c2.b)>.074)
	_check(moved>35 and strong>8,"narrow warm glints animate: %d changes, %d bright samples" % [moved,strong])
	_save(glint_a,"04-ripple-a")
	_save(glint_b,"05-ripple-b")

	# A real coastal eye spans local terrain, joined water and the
	# decorative offshore continuation; helps review the LOD handoff.
	var coast_at: Vector3=world._world(Vector2(-World.HALF+114.0,505.0),World.WATER_LEVEL+14.0)
	_settle(world,coast_at)
	camera.global_position=coast_at
	camera.look_at(world._world(Vector2(-World.HALF-640.0,520.0),World.WATER_LEVEL))
	_save(await _frame(),"06-western-coast")
	# Frame only the actual offshore continuation from above. The center
	# of this view is past the fine-ripple distance cutoff, but long
	# swells must still move on the unchanged, flat world-space surface.
	var ocean:=world.get_node("WesternOffshoreWater") as MeshInstance3D
	var ocean_finish:=ocean.material_override as ShaderMaterial
	# Expanded Windows maps place the offshore plane beyond the actual edge,
	# not beyond the unchanged legacy inner shelf at -World.HALF.
	var west_edge:float=world.map_bounds().position.x
	camera.global_position=world._world(Vector2(west_edge-200.0,505.0),World.WATER_LEVEL+75.0)
	camera.look_at(world._world(Vector2(west_edge-580.0,520.0),World.WATER_LEVEL))
	ocean_finish.set_shader_parameter(&"water_time",.2)
	var swell_a:=await _frame()
	ocean_finish.set_shader_parameter(&"water_time",5.8)
	var swell_b:=await _frame()
	var swell_moved:=0
	for y in range(roundi(swell_a.get_height()*.43),roundi(swell_a.get_height()*.57),4):
		for x in range(roundi(swell_a.get_width()*.35),roundi(swell_a.get_width()*.65),4):
			swell_moved+=int(_delta(swell_a.get_pixel(x,y),swell_b.get_pixel(x,y))>.006)
	_check(swell_moved>20,"distant offshore swells remain animated: %d changed samples"%swell_moved)
	_save(swell_a,"09-offshore-swell-a")
	_save(swell_b,"10-offshore-swell-b")
	ocean_finish.set_shader_parameter(&"water_time",-1.0)
	if failures==0:
		print("CRACKSHOT WATER RENDER PASS: ",restored," bed samples recovered; contrasts ",wet_contrast,
			"/",dry_contrast,"; ",moved," ripple changes; ",strong," warm glint samples")
	level.free()
	camera.free()
	quit(0 if failures==0 else 1)
