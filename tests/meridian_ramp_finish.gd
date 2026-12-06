extends SceneTree
## A structural check headless; real Compatibility displays also compare the
## authored surface from two ordinary rider heights on the real station.
const Arena := preload("res://scripts/arena.gd")
const Hub := preload("res://scripts/meridian_twin_keels.gd")
const Look := preload("res://scripts/meridian_look.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const FRAME_SIZE := Vector2i(960,540)
const OUT := "res://build/meridian-ramp-render/"
var failures := 0

func _initialize() -> void:
	call_deferred("_verify")

func _check(passed:bool, reason:String) -> void:
	if not passed:
		failures+=1
		printerr("CRACKSHOT MERIDIAN RAMP FINISH FAIL: ",reason)

func _verify() -> void:
	var headless := DisplayServer.get_name()=="headless"
	if not headless:
		root.size=FRAME_SIZE
		_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))==OK,"capture directory")
	var arena := Arena.new()
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.set_outdoor_view(true)
	var base: Node3D = arena.open_world.base
	base.set_physics_process(false)
	var hub: Node3D = base._new_hub
	var ramp_mesh := hub.get_node_or_null("StarboardArrival/SlopingArrivalLane") as MeshInstance3D
	var foot: Vector3 = hub.dry_ramp_foot()
	var threshold: Vector3 = Hub.ARRIVAL_THRESHOLD
	var expected_up := (threshold-foot).cross(Vector3.RIGHT).normalized().y
	expected_up = absf(expected_up)
	_check(ramp_mesh!=null and ramp_mesh.mesh.get_surface_count()==1,"one continuous exterior ramp surface uses the finish")
	if ramp_mesh!=null:
		var bounds := ramp_mesh.mesh.get_aabb()
		var midpoint := (foot+threshold)*.5
		_check(bounds.get_center().is_equal_approx(Vector3.ZERO) and is_equal_approx(bounds.size.x,11.0),"traction shader receives centered local metres")
		_check(ramp_mesh.position.is_equal_approx(midpoint),"mesh retains original world position")
		var lane_body := hub.get_node("StarboardArrival/SlopingArrivalLaneBody") as StaticBody3D
		_check(lane_body.position.is_equal_approx(midpoint),"collision and rendered lane transforms match")
		var normals:PackedVector3Array=ramp_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		for normal:Vector3 in normals:
			_check(normal.y>.70,"traction mesh faces up; do not test the invisible back face")
	var soffit:=hub.get_node_or_null("StarboardArrival/ArrivalRampSoffit") as MeshInstance3D
	_check(soffit!=null and hub.get_node_or_null("StarboardArrival/ArrivalRampSoffitBody")==null,"arrival underside is a visible shell with no extra collider")
	if soffit!=null:
		var regular: Array = soffit.mesh.surface_get_arrays(0)
		var shell_faces: PackedVector3Array = regular[Mesh.ARRAY_VERTEX]
		_check(soffit.mesh.get_surface_count()==1 and shell_faces.size()==30,
			"underside, two outward sides and two flush caps share one original shell")
		var down := 0
		var left := 0
		var right := 0
		var ramp_axis := threshold-foot
		var midpoint := (foot+threshold)*.5
		for j in range(0,shell_faces.size(),3):
			var a := shell_faces[j]
			var b := shell_faces[j+1]
			var c := shell_faces[j+2]
			var normal := (c-a).cross(b-a).normalized()
			var center := (a+b+c)/3.0
			down += int(normal.y<-.70)
			left += int(normal.x<-.99 and center.x < -5.49)
			right += int(normal.x>.99 and center.x > 5.49)
		_check(down==2 and left==2 and right==2,
			"original underside faces down; both steel fascia faces are outward under culling")
		for p: Vector3 in shell_faces:
			var at := p+midpoint
			var t := (at.z-foot.z)/ramp_axis.z
			var grade := foot.y+ramp_axis.y*t
			_check(t>=-.001 and t<=1.001 and absf(absf(p.x)-5.5)<.002 and
				(at.y-grade)<.002 and (at.y-grade)>-.302,
				"shell is fixed to the real slope and never projects into the roadway")
	var shoulders:=hub.get_node("StarboardArrival").find_children("ArrivalRampMetalShoulder*","MeshInstance3D",false,false)
	_check(shoulders.size()==2,"both arrival ramp edges have a visible metal extension")
	for shoulder in shoulders:
		var span: AABB=shoulder.mesh.get_aabb()
		_check(is_equal_approx(span.size.x,1.1),"each shoulder extends metal width by 1.1m")
		_check(shoulder.get_parent().get_node_or_null(String(shoulder.name)+"Body")!=null,"each metal shoulder has matching collision")
	_check(ramp_mesh!=null and ramp_mesh.material_override==Look.kit("ramp"),"real visible ramp surface owns the candidate shader")
	_check(Look.kit("ramp").get_shader_parameter(&"ramp_plating")==true,"ramp uses modeled traction finish")
	var ramp_color: Color = Look.kit("ramp").get_shader_parameter(&"finish_color")
	var deck_color: Color = Look.kit("deck").get_shader_parameter(&"finish_color")
	_check(ramp_color.get_luminance() < deck_color.get_luminance() * .40 and ramp_color.s < .18,
		"arrival lane reads as neutral charcoal rather than the standard blue-grey deck")
	for stable: String in ["deck","tread","cladding","rail","trim"]:
		_check(Look.kit(stable).get_shader_parameter(&"ramp_plating")!=true,stable+" does not inherit traction finish")
	_check(Look.kit("ramp").get_shader_parameter(&"surface_atlas")==Look.kit("deck").get_shader_parameter(&"surface_atlas"),"same original texture")
	_check(Look.kit("ramp").get_shader_parameter(&"detail_normal")==Look.kit("deck").get_shader_parameter(&"detail_normal"),"same original relief texture")
	_check(Look.kit("ramp").get_shader_parameter(&"surface_material_id")==Catalog.id(&"ribbed_rubber"),"ramp reuses existing shared atlas and rubber detail")
	await physics_frame
	await physics_frame
	var space := base.get_world_3d().direct_space_state
	for t: float in [.15,.29,.41,.56,.68,.78,.90]:
		for x: float in [-3.40,-1.80,0.0,1.80,3.40]:
			var center: Vector3 = hub.to_global(threshold.lerp(foot,t)+Vector3(x,0,0))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(center+Vector3.UP*.25,center-Vector3.UP*.25,1))
			_check(not hit.is_empty() and String(hit.collider.name).begins_with("SlopingArrivalLane") and
				absf((hit.position as Vector3).y-center.y)<.025 and absf((hit.normal as Vector3).y-expected_up)<.025,
				"collision follows the rebuilt straight ramp at %.2f / %.1f" % [t,x])
	if not headless and failures==0:
		var camera := Camera3D.new()
		camera.fov=61.0
		camera.far=2800.0
		root.add_child(camera)
		camera.make_current()
		for sample: Array in [[.26,1.68,"foot"],[.60,1.33,"bike"]]:
			var start: Vector3 = threshold.lerp(foot,float(sample[0]))
			camera.global_position=hub.to_global(start+Vector3(0,float(sample[1]),0))
			camera.look_at(hub.to_global(foot+Vector3(0,.32,7.0)))
			await _pair(ramp_mesh,sample[2])
		for side: float in [-1.0,1.0]:
			var side_at: Vector3 = foot.lerp(threshold,.28)+Vector3(side*5.50,-.16,0.0)
			camera.global_position=hub.to_global(side_at+Vector3(side*8.2,-1.8,4.2))
			camera.look_at(hub.to_global(side_at))
			var fascia := await _capture()
			_check(fascia!=null and fascia.get_size()==FRAME_SIZE and
				fascia.save_png(OUT+("ramp-side-left.png" if side<0.0 else "ramp-side-right.png"))==OK,
				"capture each real exterior fascia without altering ramp shading")
		camera.free()
	arena.free()
	if failures==0:
		print("CRACKSHOT MERIDIAN RAMP FINISH SETUP PASS" if headless else "CRACKSHOT MERIDIAN RAMP FINISH RENDER PASS")
	quit(int(failures>0))

func _pair(fixture: MeshInstance3D, label: String) -> void:
	fixture.material_override=Look.kit("ramp")
	var initial := await _capture()
	fixture.material_override=Look.kit("deck")
	var before := await _capture()
	fixture.material_override=Look.kit("ramp")
	var after := await _capture()
	if before==null or after==null or initial==null or before.get_size()!=FRAME_SIZE or after.get_size()!=FRAME_SIZE or initial.get_size()!=FRAME_SIZE:
		_check(false,label+" requires three real same-size frames")
		return
	_check(before.save_png(OUT+label+"-before.png")==OK and after.save_png(OUT+label+"-after.png")==OK,label+" saves real viewport frames")
	var visible := 0
	var unchanged := 0
	for y in range(14,FRAME_SIZE.y-12,4):
		for x in range(16,FRAME_SIZE.x-16,4):
			var a := after.get_pixel(x,y)
			var b := before.get_pixel(x,y)
			var c := initial.get_pixel(x,y)
			var change := absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
			var drift := absf(a.r-c.r)+absf(a.g-c.g)+absf(a.b-c.b)
			if change>.024 and change>2.1*drift+.004:
				visible+=1
			elif change<.009:
				unchanged+=1
	print("MERIDIAN RAMP ",label,": ",visible," confirmed samples, ",unchanged," unchanged")
	_check(visible>=60 and unchanged>=1000,label+" must improve a clearly visible surface while preserving the surroundings")

func _capture() -> Image:
	for _i in range(4):
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
