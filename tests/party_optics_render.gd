extends SceneTree
## Isolated real-renderer witness for the actual searchlight shader.
const BEAM := preload("res://assets/party_searchlight.gdshader")
const OUT := "res://build/party-optics/"
var failures := 0
var viewport: SubViewport

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool, reason:String) -> void:
	if not ok:
		failures+=1
		printerr("PARTY OPTICS FAIL: ",reason)

func capture() -> Image:
	for i in 5:
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func sample(image:Image,control:Image,point:Vector2) -> float:
	var sum:=0.0
	var center:=Vector2i(point)
	for y in range(center.y-3,center.y+4):
		for x in range(center.x-3,center.x+4):
			sum+=image.get_pixel(x,y).get_luminance()-control.get_pixel(x,y).get_luminance()
	return sum/49.0

# Measure the optical centerline rather than averaging dark pixels next
# to the narrow projected base. Keep the seven vertical witness pixels.
func centerline(image:Image,control:Image,point:Vector2) -> float:
	var sum:=0.0
	var center:=Vector2i(point)
	for y in range(center.y-3,center.y+4):
		sum+=image.get_pixel(center.x,y).get_luminance()-control.get_pixel(center.x,y).get_luminance()
	return sum/7.0

func measure_globe_limb(frame:Image,center:Vector2,radius:float) -> Vector3:
	# Average chroma instead of luminosity: the steel mirrors retain direct
	# reflections, but the blue/green geographical color should feather.
	var accum:=Vector3.ZERO
	for y in range(maxi(0,floori(center.y-radius)),mini(frame.get_height(),ceili(center.y+radius)),2):
		for x in range(maxi(0,floori(center.x-radius)),mini(frame.get_width(),ceili(center.x+radius)),2):
			var distance:=Vector2(x,y).distance_to(center)/radius
			if distance<.91 or distance>.978:
				continue
			var pixel:=frame.get_pixel(x,y)
			accum.x+=absf(pixel.g-pixel.b)
			accum.y+=1.0
			accum.z+=pixel.get_luminance()
	return accum/Vector3(maxf(1.,accum.y),1.0,maxf(1.,accum.y))

func check_globe_gradient(camera:Camera3D,globe:MeshInstance3D,earth:ShaderMaterial,environment:Environment) -> void:
	# Render a controlled hard edge from the identical production shader,
	# camera and mesh, with only coastal width and limb tint held hard.
	var hard_shader:=Shader.new()
	hard_shader.code=earth.shader.code.replace("smoothstep(.68,1.30,shore)","smoothstep(.90,1.08,shore)").replace(
		"float globe_face=smoothstep(.02,.56,sphere_facing);","float globe_face=1.0;")
	var hard:=earth.duplicate() as ShaderMaterial
	hard.shader=hard_shader
	for name_:String in ["folding_tiles","unfold","shell_radius","packed_panel_scale","landmark_deployed","palette_phase","surface_detail"]:
		hard.set_shader_parameter(name_,earth.get_shader_parameter(name_))
	var old_fov:=camera.fov
	var old_position:=camera.position
	var old_far:=camera.far
	var old_range:float=earth.get_shader_parameter("ball_view_far")
	var old_background:=environment.background_color
	var old_source:=environment.ambient_light_source
	var old_energy:=environment.ambient_light_energy
	var old_ambient:=environment.ambient_light_color
	var old_rotation:=globe.rotation
	globe.rotation.y=.19
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	for distance:float in [1690.,7600.]:
		var eyedown:=Vector3(0,-.231,.973).normalized()
		camera.position=eyedown*distance
		camera.look_at(Vector3.ZERO)
		camera.far=distance+650.
		camera.fov=rad_to_deg(2.0*atan(450.0/distance))
		earth.set_shader_parameter("ball_view_far",camera.far)
		hard.set_shader_parameter("ball_view_far",camera.far)
		var tangent:=eyedown*(320.*320./distance)+Vector3.RIGHT*sqrt(320.*320.-pow(320.*320./distance,2.))
		var center:=camera.unproject_position(Vector3.ZERO)
		var radius:=center.distance_to(camera.unproject_position(tangent))
		for sunlight:bool in [false,true]:
			environment.background_color=Color("#719aca") if sunlight else Color("#101b34")
			environment.ambient_light_color=Color("#c4d7ee") if sunlight else Color("#36436d")
			environment.ambient_light_energy=.90 if sunlight else .11
			globe.material_override=hard
			var sharp:=await capture()
			globe.material_override=earth
			var soft:=await capture()
			var before:=measure_globe_limb(sharp,center,radius)
			var after:=measure_globe_limb(soft,center,radius)
			var label:="%dm %s"%[int(distance),"day" if sunlight else "night"]
			print("PARTY OPTICS COASTAL LIMB ",label,": ",before," -> ",after)
			check(after.y>250. and before.x>.035 and after.x<before.x*.965 and after.z>.038,
				"real Earth plates feather the colored rim without disappearing: "+label)
			check(soft.save_png(OUT+"05f-soft-earth-"+label.replace(" ","-")+".png")==OK,"rendered gradient witness")
	globe.rotation=old_rotation
	camera.position=old_position
	camera.look_at(Vector3.ZERO)
	camera.fov=old_fov
	camera.far=old_far
	earth.set_shader_parameter("ball_view_far",old_range)
	environment.background_color=old_background
	environment.ambient_light_source=old_source
	environment.ambient_light_energy=old_energy
	environment.ambient_light_color=old_ambient

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		check(false,"requires Compatibility renderer")
		quit(1)
		return
	viewport=SubViewport.new()
	viewport.size=Vector2i(960,540)
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color.BLACK
	viewport.add_child(env)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=3900.0
	camera.far=2000.0
	viewport.add_child(camera)
	camera.position=Vector3(0,0,800)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	var beam:=MeshInstance3D.new()
	var cylinder:=CylinderMesh.new()
	cylinder.height=3480.0
	cylinder.top_radius=75.0
	cylinder.bottom_radius=.85
	cylinder.radial_segments=24
	cylinder.cap_top=false
	cylinder.cap_bottom=false
	beam.mesh=cylinder
	var material:=ShaderMaterial.new()
	material.shader=BEAM
	material.set_shader_parameter(&"beam_length",3480.0)
	material.set_shader_parameter(&"beam_tint",Color.WHITE)
	beam.material_override=material
	viewport.add_child(beam)
	beam.hide()
	var control:=await capture()
	beam.show()
	var lit:=await capture()
	check(lit!=null and control!=null and not lit.is_empty() and lit.get_size()==control.get_size() and lit.get_size()==viewport.size,"control and beam images are valid")
	if failures>0:
		quit(1)
		return
	var levels:=PackedFloat32Array()
	for t:float in [.15,.45,.70,.90,.975]:
		var at:=camera.unproject_position(Vector3(0,3480.0*(t-.5),0))
		print("PARTY OPTICS sample coordinate: ",at)
		levels.append(centerline(lit,control,at))
	print("PARTY OPTICS brightness samples: ",levels)
	check(levels[0]>.30,"near beam is visibly brighter than background")
	check(levels[0]>levels[1] and levels[1]>levels[2] and levels[2]>levels[3],"progressively dimmer beam")
	check(levels[4]<levels[0]*.16,"far end nearly disappears")
	check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))==OK,"capture directory")
	check(lit.save_png(OUT+"01-searchlight.png")==OK and control.save_png(OUT+"02-control.png")==OK,"write real renderer witness")
	# A beam at 12km must remain visible despite a 2km camera clip.
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.fov=60.0
	camera.position=Vector3(0,0,12000)
	camera.look_at(Vector3.ZERO)
	beam.extra_cull_margin=35000.0
	beam.hide()
	var distant_control:=await capture()
	beam.show()
	material.set_shader_parameter(&"beam_view_far",2000.0)
	var distant:=await capture()
	var distant_energy:=0.0
	var center_x:=int(distant.get_width()*.5)
	for y in range(12,distant.get_height()-12):
		for x in range(center_x-15,center_x+15):
			distant_energy+=maxf(0.0,distant.get_pixel(x,y).get_luminance()-distant_control.get_pixel(x,y).get_luminance())
	print("PARTY OPTICS 12km rendered energy: ",distant_energy)
	check(distant_energy>.20,"remote beam visible beyond 2km gameplay camera clip")
	check(distant.save_png(OUT+"03-distant-beacon.png")==OK,"capture remote beam")
	# The 0.427.0 low-distance camera used a 1,760m far clip. Prove
	# 25x that specific baseline; this is an isolated optical witness,
	# not a claim that the physical map extends 44km.
	camera.far=1760.0
	camera.position=Vector3(0,0,44000)
	camera.look_at(Vector3.ZERO)
	beam.extra_cull_margin=50000.0
	beam.hide()
	var range_control:=await capture()
	beam.show()
	material.set_shader_parameter(&"beam_view_far",1760.0)
	var range_image:=await capture()
	var range_energy:=0.0
	for y in range(12,range_image.get_height()-12):
		for x in range(center_x-6,center_x+6):
			range_energy+=maxf(0.0,range_image.get_pixel(x,y).get_luminance()-range_control.get_pixel(x,y).get_luminance())
	print("PARTY OPTICS 44km low-clip energy: ",range_energy)
	check(range_energy>.20,"25x historical low camera clip still renders a beam")
	check(range_image.save_png(OUT+"03b-44km-beacon.png")==OK,"capture 25x low-clip witness")
	# Render the actual Earth-inspired mirror material in isolation.
	beam.hide()
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.position=Vector3(0,0,30)
	camera.look_at(Vector3.ZERO)
	var globe:=MeshInstance3D.new()
	var sphere:=SphereMesh.new()
	sphere.radius=8.0
	sphere.height=16.0
	sphere.radial_segments=64
	sphere.rings=32
	globe.mesh=sphere
	var earth:=ShaderMaterial.new()
	earth.shader=preload("res://assets/party_mirror_ball.gdshader")
	earth.set_shader_parameter(&"palette_phase",.15)
	globe.material_override=earth
	viewport.add_child(globe)
	var blue:=0
	var green:=0
	for i in 2:
		globe.rotation.y=PI*float(i)
		var globe_frame:=await capture()
		for y in range(0,globe_frame.get_height(),2):
			for x in range(0,globe_frame.get_width(),2):
				var c:=globe_frame.get_pixel(x,y)
				blue+=int(c.b>c.g*1.10 and c.b>c.r*1.15 and c.b>.08)
				green+=int(c.g>c.b*1.10 and c.g>c.r*1.15 and c.g>.08)
		check(globe_frame.save_png(OUT+"04-earth-"+str(i)+".png")==OK,"capture both globe hemispheres")
	print("PARTY OPTICS Earth tile witnesses: ",blue," blue; ",green," green")
	check(blue>100 and green>100,"actual globe renders distinct ocean and continent colors")
	earth.set_shader_parameter(&"surface_detail",0.0)
	var plain_earth:=await capture()
	earth.set_shader_parameter(&"surface_detail",1.0)
	var detailed_earth:=await capture()
	var changed_detail:=0
	for y in range(0,detailed_earth.get_height(),2):
		for x in range(0,detailed_earth.get_width(),2):
			var a:=plain_earth.get_pixel(x,y)
			var b:=detailed_earth.get_pixel(x,y)
			changed_detail+=int(absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.055)
	check(changed_detail>80,"close geography relief and cloud detail change actual rendered pixels")
	check(detailed_earth.save_png(OUT+"04b-earth-surface-detail.png")==OK,"capture upgraded globe surface")
	# Check the globe proxy with a 200m clip and a 1km viewing distance.
	camera.far=200.0
	camera.position=Vector3(0,0,1000)
	camera.look_at(Vector3.ZERO)
	globe.extra_cull_margin=35000.0
	globe.hide()
	var globe_control:=await capture()
	globe.show()
	earth.set_shader_parameter(&"ball_view_far",200.0)
	var globe_remote:=await capture()
	var globe_energy:=sample(globe_remote,globe_control,Vector2(globe_remote.get_width()*.5,globe_remote.get_height()*.5))
	print("PARTY OPTICS remote globe energy: ",globe_energy)
	check(globe_energy>.02,"Earth globe visible beyond normal camera clip")
	check(globe_remote.save_png(OUT+"05-distant-earth.png")==OK,"capture remote globe")
	# Prove the landmark LOD, not just a warm subpixel speck. The
	# camera is 44 km away with the historical low-distance clip.
	camera.far=1760.0
	camera.position=Vector3(0,0,44000)
	camera.look_at(Vector3.ZERO)
	globe.extra_cull_margin=50000.0
	earth.set_shader_parameter(&"ball_view_far",camera.far)
	globe.hide()
	var earth_control:=await capture()
	globe.show()
	blue=0
	green=0
	var land_energy:=0.0
	for i in 2:
		globe.rotation.y=PI*float(i)
		var far_earth:=await capture()
		var center:=far_earth.get_size()/2
		for y in range(center.y-14,center.y+15):
			for x in range(center.x-14,center.x+15):
				var c:=far_earth.get_pixel(x,y)
				if c.get_luminance()-earth_control.get_pixel(x,y).get_luminance()>.06:
					land_energy+=1.0
				blue+=int(c.b>c.g*1.20 and c.b>c.r*1.25 and c.b>.14)
				green+=int(c.g>c.b*1.20 and c.g>c.r*1.25 and c.g>.14)
		check(far_earth.save_png(OUT+"05b-44km-earth-"+str(i)+".png")==OK,"capture distant Earth landmark")
	print("PARTY OPTICS 44km Earth landmark: ",blue," blue; ",green," green; ",land_energy," lit pixels")
	check(blue>=12 and green>=12 and land_energy>=60.0,"low clip preserves a recognizable blue and green globe at 44 km")
	var occluder:=MeshInstance3D.new()
	var screen:=BoxMesh.new()
	screen.size=Vector3(20.0,20.0,1.0)
	occluder.mesh=screen
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color.BLACK
	occluder.material_override=ink
	viewport.add_child(occluder)
	occluder.position=camera.position-Vector3(0,0,60)
	var occluded:=await capture()
	check(absf(sample(occluded,earth_control,Vector2(occluded.get_size())*.5))<.02,"near solid foreground geometry still occludes the far Earth landmark")
	occluder.queue_free()
	# Render the exact batched panel mesh and show that unfolding changes
	# real geometry coverage, not just the material's brightness.
	camera.far=3500.0
	camera.position=Vector3(380,1140,1680)
	camera.look_at(Vector3.ZERO)
	globe.rotation=Vector3.ZERO
	globe.mesh=preload("res://scripts/meridian_folding_globe.gd").build(320.0)
	earth.set_shader_parameter(&"folding_tiles",true)
	earth.set_shader_parameter(&"shell_radius",320.0)
	earth.set_shader_parameter(&"packed_panel_scale",28.0/320.0)
	earth.set_shader_parameter(&"ball_view_far",camera.far)
	earth.set_shader_parameter(&"landmark_deployed",0.0)
	globe.hide()
	var shell_bg:=await capture()
	globe.show()
	var coverages:Array[int]=[]
	var green_shell:=0
	for open in [0.0,.52,1.0]:
		earth.set_shader_parameter(&"unfold",open)
		var reveal:=await capture()
		var coverage:=0
		# Sample every pixel: the compressed stack is intentionally tiny,
		# and a stride of two can miss its narrow projected silhouette.
		for y in range(reveal.get_height()):
			for x in range(reveal.get_width()):
				var col:=reveal.get_pixel(x,y)
				coverage+=int(col.get_luminance()-shell_bg.get_pixel(x,y).get_luminance()>.045)
				if open==1.0:
					green_shell+=int(col.g>col.b*1.1 and col.g>col.r*1.1 and col.g>.12)
		coverages.append(coverage)
		check(reveal.save_png(OUT+"05c-unfold-%.2f.png"%open)==OK,"capture real folding tiles")
	print("PARTY OPTICS folding Earth coverage: ",coverages,"; green pixels ",green_shell)
	check(coverages[0]>4 and coverages[1]>coverages[0]*5 and coverages[2]>coverages[0]*20 and green_shell>80,"the real planet grows from the packed plates and maintains Earth color")
	# Compare the settled fast path with the final animated pose under the same camera.
	earth.set_shader_parameter(&"unfold",.999999)
	var almost_settled:=await capture()
	earth.set_shader_parameter(&"unfold",1.0)
	var settled:=await capture()
	var settled_delta:=0.0
	var settled_samples:=0
	for y in range(0,settled.get_height(),2):
		for x in range(0,settled.get_width(),2):
			settled_delta+=absf(settled.get_pixel(x,y).get_luminance()-almost_settled.get_pixel(x,y).get_luminance())
			settled_samples+=1
	check(settled_delta/float(maxi(1,settled_samples))<.004,"settled globe fast path matches the last animated pose")
	# The deployed 640m globe still fills a substantial angle at 2km.
	# Its detail switch must affect the real large mesh, not only the
	# small SphereMesh fixture used in the earlier test.
	camera.position=Vector3(0,0,2000)
	camera.look_at(Vector3.ZERO)
	earth.set_shader_parameter(&"surface_detail",0.0)
	var large_plain:=await capture()
	earth.set_shader_parameter(&"surface_detail",1.0)
	var large_detailed:=await capture()
	var large_detail_pixels:=0
	for py in range(0,large_detailed.get_height(),2):
		for px in range(0,large_detailed.get_width(),2):
			var first_color:=large_plain.get_pixel(px,py)
			var second_color:=large_detailed.get_pixel(px,py)
			large_detail_pixels+=int(absf(first_color.r-second_color.r)+absf(first_color.g-second_color.g)+absf(first_color.b-second_color.b)>.035)
	check(large_detail_pixels>40,"deployed large globe retains visible geographical detail at 2km")
	check(large_detailed.save_png(OUT+"05e-large-globe-detail.png")==OK,"capture full-size globe surface detail")
	await check_globe_gradient(camera,globe,earth,env.environment)
	# Exercise the actual full-size tiled mesh at map-scale distance, too.
	camera.far=1760.0
	camera.position=Vector3(0,0,44000)
	camera.look_at(Vector3.ZERO)
	earth.set_shader_parameter(&"ball_view_far",camera.far)
	earth.set_shader_parameter(&"landmark_deployed",1.0)
	globe.hide()
	var tiled_control:=await capture()
	globe.show()
	var tiled_far:=await capture()
	var tiled_center:=tiled_far.get_size()/2
	var tiled_pixels:=0
	for y in range(tiled_center.y-20,tiled_center.y+21):
		for x in range(tiled_center.x-20,tiled_center.x+21):
			if tiled_far.get_pixel(x,y).get_luminance()-tiled_control.get_pixel(x,y).get_luminance()>.06:
				tiled_pixels+=1
	print("PARTY OPTICS 44km tiled 640m globe: ",tiled_pixels," lit pixels")
	check(tiled_pixels>=100,"the full-size tiled globe survives low camera clipping from 44 km")
	check(tiled_far.save_png(OUT+"05d-44km-tiled-earth.png")==OK,"capture the full-size globe at distance")
	# At the same pose and range, rainbow tile phase must no longer
	# change the subpixel material, including diffuse and specular terms.
	earth.set_shader_parameter(&"palette_phase",.65)
	var far_palette_shift:=await capture()
	var palette_error:=0.0
	for py in range(tiled_center.y-20,tiled_center.y+21):
		for px in range(tiled_center.x-20,tiled_center.x+21):
			var first_color:=tiled_far.get_pixel(px,py)
			var second_color:=far_palette_shift.get_pixel(px,py)
			palette_error+=absf(first_color.r-second_color.r)+absf(first_color.g-second_color.g)+absf(first_color.b-second_color.b)
	check(palette_error<.1,"far globe geography is stable across rainbow tile phases")
	earth.set_shader_parameter(&"surface_detail",0.0)
	var far_no_detail:=await capture()
	var detail_error:=0.0
	for py in range(tiled_center.y-20,tiled_center.y+21):
		for px in range(tiled_center.x-20,tiled_center.x+21):
			var a_color:=far_palette_shift.get_pixel(px,py)
			var b_color:=far_no_detail.get_pixel(px,py)
			detail_error+=absf(a_color.r-b_color.r)+absf(a_color.g-b_color.g)+absf(a_color.b-b_color.b)
	check(detail_error<.1,"fully distant fast path ignores the close-detail switch")
	var globe_ambient_source:=env.environment.ambient_light_source
	var globe_ambient_color:=env.environment.ambient_light_color
	var globe_ambient_energy:=env.environment.ambient_light_energy
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color(1.0,.12,.08)
	env.environment.ambient_light_energy=2.0
	var globe_warm_ambient:=await capture()
	env.environment.ambient_light_color=Color(.08,.18,1.0)
	var globe_cool_ambient:=await capture()
	var globe_ambient_error:=0.0
	var globe_ambient_samples:=0
	for py in range(tiled_center.y-20,tiled_center.y+21):
		for px in range(tiled_center.x-20,tiled_center.x+21):
			if tiled_far.get_pixel(px,py).get_luminance()-tiled_control.get_pixel(px,py).get_luminance()>.06:
				var warm_globe:=globe_warm_ambient.get_pixel(px,py)
				var cool_globe:=globe_cool_ambient.get_pixel(px,py)
				globe_ambient_error+=absf(warm_globe.r-cool_globe.r)+absf(warm_globe.g-cool_globe.g)+absf(warm_globe.b-cool_globe.b)
				globe_ambient_samples+=1
	print("PARTY OPTICS distant globe ambient error: ",globe_ambient_error/float(maxi(1,globe_ambient_samples)))
	check(globe_ambient_samples>=100 and globe_ambient_error/float(maxi(1,globe_ambient_samples))<.025,"fully distant globe retains geographic colors in contrasting ambient light")
	env.environment.ambient_light_source=globe_ambient_source
	env.environment.ambient_light_color=globe_ambient_color
	env.environment.ambient_light_energy=globe_ambient_energy
	earth.set_shader_parameter(&"surface_detail",1.0)
	earth.set_shader_parameter(&"palette_phase",.15)
	# Render the same decorative billboard shader used at every settlement.
	globe.hide()
	camera.far=2000.0
	camera.position=Vector3(70,25,140)
	camera.look_at(Vector3.ZERO)
	var burst:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(90,90)
	burst.mesh=quad
	var effect:=ShaderMaterial.new()
	effect.shader=preload("res://assets/party_celebration.gdshader")
	effect.set_shader_parameter(&"tint",Color(1.0,.5,.2))
	effect.set_shader_parameter(&"progress",.40)
	effect.set_shader_parameter(&"gain",1.0)
	burst.material_override=effect
	viewport.add_child(burst)
	burst.hide()
	var burst_control:=await capture()
	burst.show()
	var burst_frame:=await capture()
	var burst_energy:=0.0
	for y in range(0,burst_frame.get_height(),2):
		for x in range(0,burst_frame.get_width(),2):
			burst_energy+=maxf(0.0,burst_frame.get_pixel(x,y).get_luminance()-burst_control.get_pixel(x,y).get_luminance())
	print("PARTY OPTICS settlement celebration energy: ",burst_energy)
	check(burst_energy>1.0,"settlement starburst renders in an oblique camera")
	check(burst_frame.save_png(OUT+"06-settlement-celebration.png")==OK,"capture actual celebration shader")
	# Compare the optimized zero-contribution branches to the original
	# unconditional equations at launch, early flash and late burst.
	var old_equations:=Shader.new()
	var original_code: String=effect.shader.code
	var reference_code:=original_code
	reference_code=reference_code.replace("float trail=0.0;\n\t\tif (p.y>0.0 && p.y<.48) {\n\t\t\ttrail=gaussian(p.x/.023)*smoothstep(0.0,.06,p.y)*(1.0-smoothstep(.12,.48,p.y));\n\t\t}","float trail=gaussian(p.x/.023)*smoothstep(0.0,.06,p.y)*(1.0-smoothstep(.12,.48,p.y));")
	reference_code=reference_code.replace("float flash=0.0;\n\t\tif (burst_timing.w>0.0) {\n\t\t\tflash=exp(-dot(fall,fall)*100.0)*burst_timing.w;\n\t\t}","float flash=exp(-dot(fall,fall)*100.0)*burst_timing.w;")
	reference_code=reference_code.replace("float skirts=smoothstep(.13,.31,wr)*(1.0-smoothstep(wave*.62,wave*.62+.11,wr));\n\t\t\tink=flash;\n\t\t\tif (skirts>0.0) {\n\t\t\t\tfloat wa=atan(willow.y,willow.x);\n\t\t\t\tfloat spokes=.5+.5*cos(wa*15.0-wr*7.0);\n\t\t\t\tfloat spokes_squared=spokes*spokes;\n\t\t\t\tspokes=spokes_squared*spokes_squared;\n\t\t\t\tink=spokes*skirts*.82+flash;\n\t\t\t}","float wa=atan(willow.y,willow.x);\n\t\t\tfloat spokes=.5+.5*cos(wa*15.0-wr*7.0);\n\t\t\tfloat spokes_squared=spokes*spokes;\n\t\t\tspokes=spokes_squared*spokes_squared;\n\t\t\tfloat skirts=smoothstep(.13,.31,wr)*(1.0-smoothstep(wave*.62,wave*.62+.11,wr));\n\t\t\tink=spokes*skirts*.82+flash;")
	check(reference_code!=original_code,"reference uses the original unconditional equations")
	old_equations.code=reference_code
	var reference_effect:=effect.duplicate() as ShaderMaterial
	reference_effect.shader=old_equations
	reference_effect.set_shader_parameter(&"gain",1.0)
	reference_effect.set_shader_parameter(&"tint",Color(1.0,.5,.2))
	for phase: Vector2 in [Vector2(.12,0),Vector2(.29,1),Vector2(.47,1),Vector2(.80,3)]:
		for comparison_material: ShaderMaterial in [effect,reference_effect]:
			comparison_material.set_shader_parameter(&"progress",phase.x)
			comparison_material.set_shader_parameter(&"burst_style",int(phase.y))
		burst.material_override=reference_effect
		var reference_frame:=await capture()
		burst.material_override=effect
		var optimized_frame:=await capture()
		var max_delta:=0.0
		for y in range(0,optimized_frame.get_height(),2):
			for x in range(0,optimized_frame.get_width(),2):
				var a:=reference_frame.get_pixel(x,y)
				var b:=optimized_frame.get_pixel(x,y)
				max_delta=maxf(max_delta,maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b))))
		print("CELEBRATION ZERO CONTRIBUTION phase ",phase,": max RGB delta ",max_delta)
		check(max_delta<=1.0/255.0+.0001,"skip only zero-contribution shading")
	effect.set_shader_parameter(&"burst_style",0)
	# The launch core/trail must remain visible and balanced across its
	# vertical centerline, including negative Gaussian coordinates.
	effect.set_shader_parameter(&"progress",.12)
	var launch_frame:=await capture()
	var launch_center:=launch_frame.get_size()/2
	var launch_left:=0.0
	var launch_right:=0.0
	for y in range(launch_center.y-100,launch_center.y+100):
		for x in range(1,41):
			launch_left+=maxf(0.0,launch_frame.get_pixel(launch_center.x-x,y).get_luminance()-burst_control.get_pixel(launch_center.x-x,y).get_luminance())
			launch_right+=maxf(0.0,launch_frame.get_pixel(launch_center.x+x,y).get_luminance()-burst_control.get_pixel(launch_center.x+x,y).get_luminance())
	check(launch_left+launch_right>1.0,"launch core and trail remain visible")
	check(absf(launch_left-launch_right)/maxf(1.0,launch_left+launch_right)<.35,"launch glow is approximately symmetric")
	effect.set_shader_parameter(&"gain",0.0)
	var off_frame:=await capture()
	var off_energy:=0.0
	for y in range(0,off_frame.get_height(),4):
		for x in range(0,off_frame.get_width(),4):
			off_energy+=absf(off_frame.get_pixel(x,y).get_luminance()-burst_control.get_pixel(x,y).get_luminance())
	check(off_energy<.1,"settlement celebration fully disappears after fade")
	effect.set_shader_parameter(&"gain",1.0)
	effect.set_shader_parameter(&"progress",.99)
	var spent_frame:=await capture()
	var spent_energy:=0.0
	for y in range(0,spent_frame.get_height(),4):
		for x in range(0,spent_frame.get_width(),4):
			spent_energy+=absf(spent_frame.get_pixel(x,y).get_luminance()-burst_control.get_pixel(x,y).get_luminance())
	check(spent_energy<.1,"spent volley remains invisible before the next launch")
	# Check the enlarged, high burst at realistic cross-basin distance
	# with conservative camera settings. Only the cosmetic viewport
	# fixture is moved; this is not a guarantee through all terrain.
	camera.far=1760.0
	camera.position=Vector3(0,48,9200)
	burst.position=Vector3(0,560,0)
	quad.size=Vector2(340,340)
	burst.extra_cull_margin=50000.0
	camera.look_at(burst.position)
	effect.set_shader_parameter(&"effect_view_far",camera.far)
	burst.hide()
	var distant_background:=await capture()
	burst.show()
	effect.set_shader_parameter(&"gain",1.0)
	effect.set_shader_parameter(&"progress",.47)
	var first_pattern:Image
	for style in 4:
		effect.set_shader_parameter(&"burst_style",style)
		var frame:=await capture()
		var center:=frame.get_size()/2
		var changes:=0
		var different:=0
		for y in range(center.y-24,center.y+25):
			for x in range(center.x-24,center.x+25):
				var light:=frame.get_pixel(x,y).get_luminance()
				changes+=int(light>distant_background.get_pixel(x,y).get_luminance()+.025)
				if first_pattern!=null:
					different+=int(absf(light-first_pattern.get_pixel(x,y).get_luminance())>.025)
		print("PARTY OPTICS 9.2km firework style ",style,": ",changes," lit pixels, ",different," changed")
		check(changes>=6,"all four styles remain visible at 9.2 km with low clip")
		if style==0:
			first_pattern=frame
		else:
			check(different>=6,"the distant firework shape changes between styles")
		check(frame.save_png(OUT+"06b-distant-firework-"+str(style)+".png")==OK,"capture distant firework style")
	# Check both smaller ship fireworks and hull accents at the same
	# distance and normal low-detail far clip, not merely in the near view.
	quad.size=Vector2(195,195)
	effect.set_shader_parameter(&"effect_width",195.0)
	effect.set_shader_parameter(&"remote_min_angle",.052)
	effect.set_shader_parameter(&"burst_style",2)
	var ship_remote:=await capture()
	var ship_energy:=0.0
	var center:=ship_remote.get_size()/2
	for y in range(center.y-24,center.y+25):
		for x in range(center.x-24,center.x+25):
			ship_energy+=maxf(0.0,ship_remote.get_pixel(x,y).get_luminance()-distant_background.get_pixel(x,y).get_luminance())
	check(ship_energy>1.0,"the smaller Meridian firework is visible at 9.2 km")
	check(ship_remote.save_png(OUT+"07-meridian-firework.png")==OK,"capture distant ship fireworks")
	burst.hide()
	var trim_control:=await capture()
	var trim:=MeshInstance3D.new()
	var strip:=BoxMesh.new()
	strip.size=Vector3(110.0,12.0,12.0)
	trim.mesh=strip
	trim.extra_cull_margin=50000.0
	var accent:=ShaderMaterial.new()
	accent.shader=preload("res://assets/party_distant_trim.gdshader")
	accent.set_shader_parameter(&"clip_far",camera.far)
	accent.set_shader_parameter(&"show_gain",1.0)
	accent.set_shader_parameter(&"tint",Color(.28,.95,1.0))
	trim.material_override=accent
	viewport.add_child(trim)
	trim.position=burst.position
	var ship_trim:=await capture()
	var trim_energy:=0.0
	for y in range(center.y-3,center.y+4):
		for x in range(center.x-10,center.x+11):
			trim_energy+=maxf(0.0,ship_trim.get_pixel(x,y).get_luminance()-trim_control.get_pixel(x,y).get_luminance())
	print("PARTY OPTICS 9.2km hull trim energy: ",trim_energy)
	check(trim_energy>.20,"the real hull accent shader is visible at 9.2 km")
	check(ship_trim.save_png(OUT+"08-distant-ship-hull-trim.png")==OK,"capture distant Meridian hull lights")
	# The same trim should regain its natural thickness under narrow
	# optics rather than looking like a large rectangular beacon.
	var previous_fov:=camera.fov
	camera.fov=8.0
	trim.hide()
	var zoom_trim_control:=await capture()
	trim.show()
	var zoom_trim:=await capture()
	var trim_rows:=0
	var trim_center:=Vector2i(camera.unproject_position(trim.position))
	for row in range(trim_center.y-25,trim_center.y+26):
		var row_visible:=false
		for column in range(trim_center.x-5,trim_center.x+6):
			row_visible=row_visible or zoom_trim.get_pixel(column,row).get_luminance()-zoom_trim_control.get_pixel(column,row).get_luminance()>.035
		trim_rows+=int(row_visible)
	var natural_height:=absf(camera.unproject_position(trim.position+Vector3.UP*6.0).y-camera.unproject_position(trim.position-Vector3.UP*6.0).y)
	print("PARTY OPTICS magnified hull trim: ",trim_rows," rows, physical height ",natural_height)
	check(trim_rows>=2 and float(trim_rows)<=ceil(natural_height)+4.0,"magnified hull trim stays readable without inflated thickness")
	check(zoom_trim.save_png(OUT+"08b-magnified-hull-trim.png")==OK,"capture narrow-optics trim")
	# Use the same physical-width and opacity values as the actual hull.
	# The proxy must remain visible but lose the oversized magnified box.
	accent.set_shader_parameter(&"physical_width",.20)
	accent.set_shader_parameter(&"glow_opacity",.38)
	var fitted_trim:=await capture()
	var fitted_energy:=0.0
	var fitted_rows:=0
	for row in range(trim_center.y-25,trim_center.y+26):
		var row_seen:=false
		for column in range(trim_center.x-5,trim_center.x+6):
			var change:=maxf(0.0,fitted_trim.get_pixel(column,row).get_luminance()-zoom_trim_control.get_pixel(column,row).get_luminance())
			fitted_energy+=change
			row_seen=row_seen or change>.025
		fitted_rows+=int(row_seen)
	check(fitted_energy>.1 and fitted_rows<trim_rows,"physical hull strip stays visible without the bulky magnified box")
	check(fitted_trim.save_png(OUT+"08c-fitted-hull-trim.png")==OK,"capture corrected hull glow")
	camera.fov=previous_fov

	# Render the exact imported Kickstart show mesh and its real exhaust
	# material on the Compatibility renderer, with the same geometry in
	# both exposures to isolate the exhaust pixels.
	trim.hide()
	var exhaust_shader_code: String=preload("res://assets/meridian_chopper_exhaust.gdshader").code
	check(exhaust_shader_code.contains("wave_box_weight(dFdx(phase)*.5)*wave_box_weight(dFdy(phase)*.5)"),"decorative haze filters both axes of the pixel footprint")
	var chopper:=preload("res://scripts/meridian_kickstart_chopper.gd").new()
	viewport.add_child(chopper)
	chopper.build()
	camera.far=1700.0
	camera.position=Vector3(-184.0,140.0,810.0)
	camera.look_at(Vector3(0,116.0,0))
	chopper.show()
	chopper.tick(.53,.0)
	var deploy_shot:=await capture()
	check(deploy_shot.save_png(OUT+"09-kickstart-deploy.png")==OK,"capture Kickstart's deployed plates")
	chopper.tick(1.0,.39)
	chopper.smoke.hide()
	var clean:=await capture()
	chopper.smoke.show()
	var with_smoke:=await capture()
	var exhaust_energy:=0.0
	var prop_pixels:=0
	for y in range(0,with_smoke.get_height(),2):
		for x in range(0,with_smoke.get_width(),2):
			var plain:=clean.get_pixel(x,y).get_luminance()
			exhaust_energy+=maxf(0.0,with_smoke.get_pixel(x,y).get_luminance()-plain)
			prop_pixels+=int(plain>.10)
	print("PARTY OPTICS Kickstart: ",prop_pixels," lit chopper pixels; exhaust energy ",exhaust_energy)
	check(prop_pixels>120 and exhaust_energy>.25,"the assembled chopper and animated exhaust both render")
	check(with_smoke.save_png(OUT+"10-kickstart-chopper-exhaust.png")==OK,"capture the exhaust from both pipe mouths")

	# Real low-clip render of the entire enlarged show model at distance.
	chopper.smoke.hide()
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.fov=65.0
	camera.position=Vector3(0,116,9200)
	camera.look_at(Vector3(0,116,0))
	camera.far=1760.0
	chopper.set_party_view_distance(camera.far)
	chopper.hide()
	var remote_bg:=await capture()
	chopper.show()
	var remote_prop:=await capture()
	var remote_pixels:=0
	for y in range(remote_prop.get_height()):
		for x in range(remote_prop.get_width()):
			remote_pixels+=int(remote_prop.get_pixel(x,y).get_luminance()-remote_bg.get_pixel(x,y).get_luminance()>.035)
	check(remote_pixels>40,"enlarged show remains visible at 9.2km with a 1760m clip")
	check(remote_prop.save_png(OUT+"10b-distant-chopper.png")==OK,"capture distant show model")
	chopper.smoke.show()
	var remote_exhaust:=await capture()
	var exhaust_delta:=0.0
	for y in range(remote_prop.get_height()):
		for x in range(remote_prop.get_width()):
			var a:=remote_prop.get_pixel(x,y)
			var b:=remote_exhaust.get_pixel(x,y)
			exhaust_delta+=absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
	print("PARTY OPTICS distant exhaust difference: ",exhaust_delta)
	check(exhaust_delta>.025,"exhaust shares the motorcycle distant proxy instead of clipping away")
	check(remote_exhaust.save_png(OUT+"10c-distant-chopper-exhaust.png")==OK,"capture distant exhaust")
	# Exercise a magnified perspective view, as used by the field optics.
	# Changing only the far plane must not break the assembled silhouette.
	chopper.smoke.hide()
	camera.fov=8.0
	chopper.hide()
	var zoom_background:=await capture()
	chopper.show()
	var zoom_low:=await capture()
	camera.far=2400.0
	chopper.set_party_view_distance(camera.far)
	var zoom_high:=await capture()
	var zoom_pixels:=0
	var zoom_change:=0.0
	var zoom_samples:=0
	for py in range(0,zoom_low.get_height(),2):
		for px in range(0,zoom_low.get_width(),2):
			var low_color:=zoom_low.get_pixel(px,py)
			var high_color:=zoom_high.get_pixel(px,py)
			zoom_pixels+=int(low_color.get_luminance()-zoom_background.get_pixel(px,py).get_luminance()>.035)
			zoom_change+=absf(low_color.r-high_color.r)+absf(low_color.g-high_color.g)+absf(low_color.b-high_color.b)
			zoom_samples+=1
	check(zoom_pixels>1000,"magnified distant chopper retains a substantial visible silhouette")
	check(zoom_change/float(maxi(1,zoom_samples))<.015,"magnified distant display is stable when camera far plane changes")
	check(zoom_low.save_png(OUT+"10d-distant-chopper-magnified.png")==OK,"capture magnified far display")
	# Place a searchlight behind the entire opaque show at its actual
	# world depth. Matching compression must preserve that occlusion.
	var shared_extent:=4200.0
	chopper.set_shared_show_extent(shared_extent)
	var shared_clean:=await capture()
	beam.position=Vector3(0,1316,-1000)
	material.set_shader_parameter(&"beam_view_far",camera.far)
	material.set_shader_parameter(&"shared_proxy_extent",shared_extent)
	material.set_shader_parameter(&"shared_proxy_anchor",chopper.global_position)
	beam.show()
	var shared_lit:=await capture()
	var covered_pixels:=0
	var rear_light_error:=0.0
	var uncovered_light:=0.0
	for py in range(0,shared_clean.get_height(),2):
		for px in range(0,shared_clean.get_width(),2):
			var before:=shared_clean.get_pixel(px,py)
			var after:=shared_lit.get_pixel(px,py)
			if before.get_luminance()>.20 and absf(float(px)-480.0)<32.0:
				covered_pixels+=1
				rear_light_error+=absf(before.r-after.r)+absf(before.g-after.g)+absf(before.b-after.b)
			elif before.get_luminance()<.02:
				uncovered_light+=maxf(0.0,after.get_luminance()-before.get_luminance())
	check(covered_pixels>10 and rear_light_error/float(maxi(1,covered_pixels))<.04 and uncovered_light>.1,"shared distant projection preserves opaque motorcycle occlusion of rear light")
	check(shared_lit.save_png(OUT+"10e-shared-show-depth.png")==OK,"capture motorcycle and rear light together")
	beam.hide()
	beam.position=Vector3.ZERO
	material.set_shader_parameter(&"shared_proxy_extent",0.0)
	chopper.set_shared_show_extent(0.0)
	# Change only ambient illumination, not the camera or the rig.
	# A fully distant opaque finish must preserve its authored colors.
	var chopper_ambient_source:=env.environment.ambient_light_source
	var chopper_ambient_color:=env.environment.ambient_light_color
	var chopper_ambient_energy:=env.environment.ambient_light_energy
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color(1.0,.12,.08)
	env.environment.ambient_light_energy=2.0
	var chopper_warm_ambient:=await capture()
	env.environment.ambient_light_color=Color(.08,.18,1.0)
	var chopper_cool_ambient:=await capture()
	var chopper_ambient_error:=0.0
	var chopper_ambient_samples:=0
	for py in range(0,chopper_warm_ambient.get_height(),2):
		for px in range(0,chopper_warm_ambient.get_width(),2):
			if zoom_high.get_pixel(px,py).get_luminance()-zoom_background.get_pixel(px,py).get_luminance()>.035:
				var warm_pixel:=chopper_warm_ambient.get_pixel(px,py)
				var cool_pixel:=chopper_cool_ambient.get_pixel(px,py)
				chopper_ambient_error+=absf(warm_pixel.r-cool_pixel.r)+absf(warm_pixel.g-cool_pixel.g)+absf(warm_pixel.b-cool_pixel.b)
				chopper_ambient_samples+=1
	print("PARTY OPTICS distant chopper ambient error: ",chopper_ambient_error/float(maxi(1,chopper_ambient_samples)))
	check(chopper_ambient_samples>1000 and chopper_ambient_error/float(maxi(1,chopper_ambient_samples))<.025,"fully distant motorcycle paint stays stable under contrasting ambient light")
	env.environment.ambient_light_source=chopper_ambient_source
	env.environment.ambient_light_color=chopper_ambient_color
	env.environment.ambient_light_energy=chopper_ambient_energy
	camera.fov=65.0
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	# Isolate both authored pane windings against a bright background.
	# The actual vertex tags, geometry helper and shader are used here.
	chopper.hide()
	env.environment.background_color=Color.WHITE
	var dome_builder:=preload("res://scripts/meridian_twin_keels.gd").new()
	var dome_surface:SurfaceTool=dome_builder._surface()
	dome_builder._dome_patch(dome_surface,-.08,.22,.18,.47,true,false)
	dome_builder._dome_patch(dome_surface,-.08,.22,.18,.47,false,false)
	var pane:=MeshInstance3D.new()
	pane.mesh=dome_surface.commit()
	var pane_skin:=ShaderMaterial.new()
	pane_skin.shader=preload("res://assets/track_retractable_glass.gdshader")
	pane.material_override=pane_skin
	viewport.add_child(pane)
	dome_builder.free()
	camera.size=6.0
	var pane_center:=Vector3(cos(.071)*64.0*cos(.327),26.13+22.0*sin(.327),sin(.071)*64.0*cos(.327))
	var radial:=Vector3(cos(.071),0,sin(.071))
	camera.position=pane_center+radial*25.0
	camera.look_at(pane_center)
	pane.hide()
	var glass_bg:=await capture()
	pane.show()
	var outside_glass:=await capture()
	camera.position=pane_center-radial*25.0
	camera.look_at(pane_center)
	var inside_glass:=await capture()
	var witness:=Vector2(viewport.size)*.5
	var outside_loss:float=-sample(outside_glass,glass_bg,witness)
	var inside_loss:float=-sample(inside_glass,glass_bg,witness)
	print("PARTY OPTICS glass tint loss: outside ",outside_loss," inside ",inside_loss)
	check(outside_loss>.04 and inside_loss>.005 and outside_loss>inside_loss+.02 and outside_loss<.85,"both real pane faces transmit background, with stronger exterior tint")
	check(outside_glass.save_png(OUT+"11-dome-outside.png")==OK and inside_glass.save_png(OUT+"12-dome-inside.png")==OK,"capture both dome faces")
	if failures==0:
		print("CRACKSHOT PARTY OPTICS PASS")
	quit(int(failures>0))
