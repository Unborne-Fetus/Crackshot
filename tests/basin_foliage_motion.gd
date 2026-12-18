extends SceneTree
## Audits production meshes/transforms from streamed OpenWorld tiles. Actual
## render proof is optional on Compatibility; headless still checks mechanism,
## authored water eligibility, grounded geometry, and batching without GPU calls.
const Flora := preload("res://scripts/basin_flora.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const World := preload("res://scripts/open_world.gd")
const MotionShader := "res://shaders/basin_foliage_motion.gdshaderinc"
const OUTPUT := "res://build/foliage-render/"
var failures := 0

class RecordWorld extends "res://scripts/open_world.gd":
	var plant_batches: Array[Dictionary] = []
	func _batch(holder: Node3D,label: String,mesh: Mesh,instances: Array,colors: Array=[]) -> void:
		super._batch(holder,label,mesh,instances,colors)
		if instances.is_empty():
			return
		var mat := mesh.surface_get_material(0) as ShaderMaterial
		if mat==null or mat.shader==null or mat.shader.resource_path not in [
				"res://shaders/canopy_bark.gdshader","res://shaders/basin_understory.gdshader"]:
			return
		var is_canopy: bool = mat.shader.resource_path.ends_with("canopy_bark.gdshader")
		plant_batches.append({"name":label,"holder":holder,"mesh":mesh,"poses":instances.duplicate(),"colors":colors.duplicate(),"canopy":is_canopy})

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT FOLIAGE MOTION FAIL: ",label)

func _ripple(p: Vector2, seconds: float) -> Vector4:
	# Reference math from the existing visible water shader field.
	var slow := sin(p.dot(Vector2(.053,-.071))+seconds*.19)
	var drift := sin(p.dot(Vector2(.084,.064))-seconds*.22)
	var fw := Vector2(.78,.625)
	var cross_axis := Vector2(-.625,.78)
	var primary := p.dot(fw)*1.77+slow*.83+drift*.52-seconds*1.22
	var crossing := p.dot(cross_axis)*2.71+drift*.73+seconds*.91
	var grade := .029*cos(primary)+.013*cos(2.*primary+.48)
	var cross_grade := .014*cos(crossing)+.007*cos(crossing+primary)
	var slope := fw*grade+cross_axis*cross_grade
	return Vector4(slope.x,slope.y,.5+.5*(sin(primary)*.73+sin(primary*2.+.48)*.27),drift)

func _offset(p: Vector3, pose: Transform3D, wet: float, canopy: bool, flex: float, time: float) -> Vector3:
	# Same bounded terms as the spatial vertex stage, in world coordinates
	# before projection into the oriented nonuniform mesh basis.
	var hp := clampf((p.y-.075)/.66,0.,1.)
	var weight := hp*hp*(3.-2.*hp)*flex*smoothstep(.17,.45,Vector2(p.x,p.z).length()) if canopy else hp*hp*(3.-2.*hp)*flex
	var root_p := Vector2(pose.origin.x,pose.origin.z)
	var size := maxf(pose.basis.x.length(),pose.basis.z.length())
	var forward := .64*sin(root_p.dot(Vector2(.014,-.009))-time*.89)+.29*sin(root_p.dot(Vector2(.083,.073))+time*1.41+.61*p.y)
	var side := .39*sin(root_p.dot(Vector2(.061,-.073))-time*1.14+1.7*p.y)
	var amplitude := clampf(size*.042,.14,.61) if canopy else clampf(size*.23,.075,.31)
	var field := (Vector2(.89,.456)*forward+Vector2(-.456,.89)*side)*amplitude
	var lift := 0.
	if wet>.001:
		var wave := _ripple(root_p,time)
		var wet_flow := Vector2(wave.x,wave.y)*3.75+Vector2(.57,.82)*((wave.z-.5)*.072+wave.w*.018)
		field = field.lerp(wet_flow*(1.55 if canopy else 1.),wet)
		lift=wet*(wave.z-.5)*.025
	return Vector3(field.x,lift,field.y)*weight

func _capture() -> Image:
	for _i in 5:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _render_witness(world: Node3D, witness: Dictionary, label: String, camera: Camera3D) -> void:
	var pose: Transform3D=witness.pose
	var canopy: bool=witness.canopy
	var center := pose*Vector3(0.,.48 if canopy else .46,0.)
	var reach := clampf(pose.basis.y.length()*(1.10 if canopy else 1.8),1.4,21.0)
	camera.global_position=center+Vector3(.39,.12,.91)*reach
	var feet: Vector2=world._map(camera.global_position)
	if world.contains_position(camera.global_position):
		camera.global_position.y=maxf(world._rendered_height(feet)+.37,camera.global_position.y)
	camera.look_at(center)
	var mat: ShaderMaterial=witness.mesh.surface_get_material(0)
	mat.set_shader_parameter(&"flora_time",.55)
	var before := await _capture()
	mat.set_shader_parameter(&"flora_time",2.17)
	var after := await _capture()
	mat.set_shader_parameter(&"flora_time",.55)
	var changed := 0
	var stable := 0
	for y in range(12,before.get_height()-12,3):
		for x in range(12,before.get_width()-12,3):
			var a := before.get_pixel(x,y)
			var b := after.get_pixel(x,y)
			var diff := absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
			changed+=int(diff>.024)
			stable+=int(diff<.004)
	var saved := before.save_png(OUTPUT+label+"-phase-a.png")==OK and after.save_png(OUTPUT+label+"-phase-b.png")==OK
	check(changed>=12 and stable>=300 and saved,"real fixed-camera %s foliage moves; fixed scenery remains stable (%d changed, %d stable)"%[label,changed,stable])
	print("FOLIAGE MOTION RENDER ",label,": ",changed," moving samples / ",stable," still")

func _run() -> void:
	Catalog.apply_render_atlases()
	var world := RecordWorld.new()
	root.add_child(world)
	var tiles: Dictionary = {}
	for y: float in [300.0,1430.0,2930.0,4850.0,7260.0,9100.0]:
		for x: float in [-3350.0,-2650.0,3020.0]:
			tiles[world._cell(Vector2(x,y))]=true
	for y:float in [360.,500.,620.,740.,865.,1010.,1210.]:
		for x:float in [-World.HALF+6.,-World.HALF+58.,-World.HALF+112.]:
			tiles[world._cell(Vector2(x,y))]=true
	for y:float in [760.,1150.,1530.,1980.,2330.,2880.]:
		var rx:=115.0+sin(y/194.0)*96.0-maxf(0.0,y-1460.0)*.36
		tiles[world._cell(Vector2(rx,y))]=true
	for tile: Vector2i in tiles:
		world._ensure_chunk(tile)

	var motion_source := FileAccess.get_file_as_string(MotionShader)
	check(motion_source.contains("basin_ripple_field(root,seconds)") and not motion_source.contains("texture("),"motion shares water field and uses no texture fetch")
	var dry := 0
	var wet_count := 0
	var bad_wet := 0
	var batches := 0
	var land_tree: Dictionary = {}
	var land_blades: Dictionary = {}
	var wet_blades: Dictionary = {}
	var root_vertices := 0
	var checked_mesh: Dictionary = {}
	var moved_vertices := 0
	var peak := 0.
	for item: Dictionary in world.plant_batches:
		var mesh: Mesh = item.mesh
		var holder: Node3D = item.holder
		var canopy: bool = item.canopy
		var vis := holder.get_node(item.name) as MultiMeshInstance3D
		batches+=1
		check(vis.multimesh.mesh==mesh and vis.multimesh.instance_count==item.poses.size()
			and not vis.multimesh.use_custom_data and is_equal_approx(vis.extra_cull_margin,World.FOLIAGE_VIEW_BEND_MARGIN),
			"same foliage batches and instance counts, single preallocated tint flag")
		if not checked_mesh.has(mesh):
			checked_mesh[mesh]=true
			var unit_verts: PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var uv2: PackedVector2Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
			check(uv2.size()==unit_verts.size(),"actual mesh mask remains in one surface")
			if canopy:
				var kind:=Flora.LARGE_NAMES.map(func(n):return n.replace(" ","")).find(item.name)
				var uv: PackedVector2Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
				var bark := mesh.surface_get_material(0) as ShaderMaterial
				var tile: Texture2D=bark.get_shader_parameter(&"bark_relief")
				check(tile!=null and tile.get_width()==768 and tile.get_height()==512 and tile.get_image().has_mipmaps(),
					"actual canopy material uses the compact mipmapped six-profile relief atlas")
				var trunk_bark := 0
				var branch_bark := 0
				for k in uv.size():
					if uv[k].x<0.0: continue
					# Added field shoots use the same bark atlas and rigid
					# mask as the trunk; flexible leaves still use negative U.
					check(is_zero_approx(uv2[k].x) and is_equal_approx(uv2[k].y,float(kind)),
						"bark surface remains rigid and carries the authored profile")
					if k<288: trunk_bark+=1
					else: branch_bark+=1
				check(trunk_bark==(216 if kind==2 else 252),"wrapped trunk and tapered leaders keep original bark UVs")
				# Four added grove shoots per canopy, plus five original
				# woody staves in Veilwoods and Ribbonwoods respectively.
				var mapped_branches:=192+(240 if kind in [0,3] else 0)
				check(branch_bark==mapped_branches,"mapped branch ring count is separate from the rigid collision trunk")
				var proxy: PackedVector3Array=world._flora_species.trunks[kind]
				check(proxy.size()==288,"closed unmodified canopy collision proxy triangle count")
				var max_trunk_gap := 0.
				for i in range(proxy.size()):
					var separation := unit_verts[i].distance_to(proxy[i])
					if i>=216 and (i-216)%6==3 and kind!=2:
						# The twelve visual cone triangles use the exact old ring.
						# Only their central apex extends beyond solid collision.
						check(unit_verts[i].y>proxy[i].y and separation<.16,"visual leader extends from the unchanged collision cap")
					else:
						max_trunk_gap=maxf(max_trunk_gap,separation)
				check(max_trunk_gap<.00010,"displayed trunk walls, base and top rim still match the collision within mesh quantization")
				for i in range(proxy.size()):
					check(is_zero_approx(uv2[i].x),"authored collision trunk deformation mask must be zero")
					root_vertices+=1
			for i in range(unit_verts.size()):
				var v := unit_verts[i]
				var orient := Transform3D(Basis(Vector3.UP,.49).scaled(Vector3(17.,21.,17.)) if canopy
					else Basis(Vector3.UP,-.35).scaled(Vector3(1.52,2.3,1.52)),Vector3(-3210.4,World.WATER_LEVEL-.49,-2774.75))
				for phase: float in [0.0,.59,1.63,3.130,6.7,18.0]:
					var out := _offset(v,orient,0.0 if canopy else 1.0,canopy,uv2[i].x,phase)
					peak=maxf(peak,out.length())
					if (v.y<=.075 or (canopy and uv2[i].x==0.0)):
						check(out.is_zero_approx(),"root and collision mesh never move")
					if out.length()>.020:
						moved_vertices+=1
			if not canopy:
				for v: Vector3 in unit_verts:
					for width: float in [.6,1.4,2.9,4.1]:
						for seed: Vector2 in [Vector2.ZERO,Vector2(.08,.87),Vector2(.84,.16),Vector2.ONE]:
							var grow:=smoothstep(0.0,.78,maxf(0.0,v.y))
							var limit:=minf(1.0,.95/maxf(width,.18))
							var drift:= grow*limit*(Vector2(v.x,v.z)*(seed.y-.5)*.65+(seed-Vector2.ONE*.5)*.33)
							for height: float in [.52,1.0,2.05,2.90]:
								var vertical:=maxf(0.0,v.y)*grow*(seed.x-.52)*.86*minf(1.0,.49/maxf(height,.18))
								var spread:=Vector2(drift.length()*width+.31,absf(vertical)*height+.025).length()
								check(spread<World.FOLIAGE_VIEW_BEND_MARGIN,
									"static growth variability plus maximum wind stays inside existing draw bounds")
								if v.y<=0.0:
									check(drift.is_zero_approx() and is_zero_approx(vertical),"roots remain pinned across growth habits")
		for i in range(item.poses.size()):
			var t: Transform3D=holder.global_transform*item.poses[i]
			var pigment:Color=item.colors[i]
			var floor_q:Vector2 = world._map(t.origin)
			var depth := world._water_depth(floor_q,world._cell(floor_q))
			var h := world._rendered_height(floor_q)
			var w := 1.-pigment.a
			var wet := w>.001
			var witness := {"pose":t,"mesh":mesh,"canopy":canopy}
			if wet:
				bad_wet += int(depth<.199 or h>World.WATER_LEVEL+.0801 or world._in_tunnel(floor_q,18.0))
				wet_count+=1
				if not canopy and w>.40 and wet_blades.is_empty():
					wet_blades=witness
			else:
				dry+=1
				if canopy and land_tree.is_empty():
					land_tree=witness
				if not canopy and land_blades.is_empty():
					land_blades=witness
	check(bad_wet==0,"only approved shallows can be ripple-reactive; rejected %d"%bad_wet)
	check(dry>200 and wet_count>0 and not land_tree.is_empty() and not land_blades.is_empty() and not wet_blades.is_empty(),
		"coverage includes dry trees, wind-driven blades, and real shallow reeds")
	check(root_vertices==6*288 and peak<World.FOLIAGE_VIEW_BEND_MARGIN and moved_vertices>300,
		"pinned trunk/roots and bounded mesh displacement with clear visible witnesses")
	if DisplayServer.get_name()!="headless" and failures==0:
		root.size=Vector2i(900,580)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
		var rig := WorldEnvironment.new()
		rig.environment=Environment.new()
		rig.environment.background_mode=Environment.BG_COLOR
		rig.environment.background_color=Color("#bbd2e2")
		rig.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		rig.environment.ambient_light_color=Color("#e4e5e2")
		rig.environment.ambient_light_energy=.60
		root.add_child(rig)
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=Vector3(-42.,25.,0.)
		light.light_color=Color("#ffe7c3")
		light.light_energy=1.15
		root.add_child(light)
		for m: Mesh in checked_mesh:
			m.surface_get_material(0).set_shader_parameter(&"flora_time",.55)
		world._water_mat.set_shader_parameter(&"water_time",.55)
		var camera := Camera3D.new()
		root.add_child(camera)
		camera.far=620.
		camera.fov=55.
		camera.make_current()
		for pair: Array in [[land_tree,"land-canopy"],[land_blades,"land-blades"],[wet_blades,"shallow-reeds"]]:
			await _render_witness(world,pair[0],pair[1],camera)
		camera.free()
	if failures==0:
		print("CRACKSHOT FOLIAGE MOTION PASS: %d batched species instances, %d shallow, %d land; %d fixed trunk vertices, max %.3f m phase sweep" % [wet_count+dry,wet_count,dry,root_vertices,peak])
	else:
		printerr("FOLIAGE MOTION COVERAGE %d batches, %d meshes, %d shallow, %d land, %d roots, %.3f m peak" % [batches,checked_mesh.size(),wet_count,dry,root_vertices,peak])
	world.free()
	quit(1 if failures>0 else 0)
