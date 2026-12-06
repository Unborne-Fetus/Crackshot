extends SceneTree

const Base := preload("res://scripts/meridian_base.gd")
const Skyway := preload("res://scripts/meridian_racetrack.gd")
const Player := preload("res://scripts/player.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")

var failed := 0
var ram_speed := 0.0

func _initialize() -> void:
	call_deferred(&"_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		printerr("SKYWAY FAIL: ",message)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func ray(base: Node3D, at: Vector3, to: Vector3, mask: int = 1) -> Dictionary:
	return base.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(base.to_global(at),base.to_global(to),mask))

func _run() -> void:
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var base := Base.new()
	base.position = Vector3(312,16,-95)
	base.rotation.y = PI
	root.add_child(base)
	base.build(func(): return [])
	var track := base.get_node("MeridianSkyway")
	await ticks(2)

	var upper := Skyway.UPPER
	var lower := Skyway.LOWER
	var length := 0.0
	var lo := INF
	var hi := -INF
	for index in Skyway.COUNT:
		var center: Vector3 = track._point(index)
		var next_point: Vector3 = track._point(index+1)
		check(is_equal_approx(Vector2(center.x,center.z).length(),Skyway.TURN),"constant bowl radius at sample %d" % index)
		length += center.distance_to(next_point)
		lo = minf(center.y,lo)
		hi = maxf(center.y,hi)
		for band: float in [-13.2,-7.0,0.0,7.0,13.2]:
			var sample: Vector3 = track._point(index,band).lerp(track._point(index+1,band),.5)
			var impact := ray(base,sample+Vector3.UP,sample-Vector3.UP)
			check(not impact.is_empty() and absf(base.to_local(impact.get("position",Vector3.ZERO)).y-sample.y)<.005
				and (impact.normal as Vector3).y>.999,
				"each lane triangle is solid (segment %d, lane %.1f)" % [index,band])
	var visible_mesh := track.get_node("ElevatedTrackSurface") as MeshInstance3D
	var mesh_normals: PackedVector3Array = visible_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	check(mesh_normals[0].y>.96,"road front-face and lighting point upward")
	check(absf(length-TAU*Skyway.TURN)<.10 and absf(hi-lo)<.001 and is_equal_approx(lo,upper.y),"the entire loop is flat at the pit/apron level")
	# Count and inspect the actual generated underside and end faces.
	var rail_mesh := track.get_node("ContinuousGuardRails") as MeshInstance3D
	var rail_vertices: PackedVector3Array = rail_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rail_normals: PackedVector3Array = rail_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var spans := Skyway.COUNT*2-(Skyway.PIT_INLET_LAST-Skyway.PIT_INLET_FIRST)
	check(rail_vertices.size()==(spans*4+2)*6,"each rail span has four closed sides and two end caps")
	var bottom_vertices := 0
	var top_vertices := 0
	for i in rail_vertices.size():
		if is_equal_approx(rail_vertices[i].y,upper.y) and rail_normals[i].y<-.99:
			bottom_vertices+=1
		if is_equal_approx(rail_vertices[i].y,upper.y+1.38) and rail_normals[i].y>.99:
			top_vertices+=1
	check(bottom_vertices==spans*6,"all guardrail underside faces point down")
	check(top_vertices==spans*6,"all guardrail top faces point up with hard edges")
	for cut: int in [Skyway.PIT_INLET_FIRST,Skyway.PIT_INLET_LAST]:
		var end_at: Vector3 = track._point(cut,-Skyway.HALF_LANE)
		var cap_vertices := 0
		for i in rail_vertices.size():
			var radial := Vector3(end_at.x,0.0,end_at.z).normalized()
			var outward := Vector3(-radial.z,0.0,radial.x)
			if cut==Skyway.PIT_INLET_LAST:
				outward = -outward
			if absf((rail_vertices[i]-end_at).dot(outward))<.001 and rail_normals[i].dot(outward)>.99:
				cap_vertices+=1
		check(cap_vertices==6,"exposed pit rail end has a complete cap at %d"%cut)
	var outside := Skyway.TURN+Skyway.HALF_LANE
	for old_position: Vector3 in [Vector3(104,upper.y+.06,0),Vector3(-104,upper.y+.06,0),Vector3(35,upper.y+.06,-6),upper]:
		var recovered: Vector3 = base.to_local(track.recover_legacy_checkpoint(base.to_global(old_position)))
		check(recovered.distance_to(old_position)>1.0 and
			ray(base,recovered+Vector3.UP*.12,recovered-Vector3.UP*.24).get("collider")==track._road_collision,
			"retired stadium position migrates to a physically supported landing: %s" % [old_position])
	for safe: Vector3 in [track._point(42),upper+Vector3(0,0,4),Vector3(104,9.0,0)]:
		check(track.recover_legacy_checkpoint(base.to_global(safe)).is_equal_approx(base.to_global(safe)),
			"valid track, lift and lower-deck checkpoints do not move: %s" % [safe])
	var pit_ray_x: float = Skyway.UPPER.x
	var pit_edge := -sqrt(pow(Skyway.TURN-Skyway.HALF_LANE,2)-pit_ray_x*pit_ray_x)
	check(Skyway.HALF_LANE*2.0>=29.5 and not ray(base,Vector3(4,upper.y+.4,-outside+1),Vector3(4,upper.y+.4,-outside-2)).is_empty(),
		"wider track retains a solid guard rail beyond the wider lane")
	check(ray(base,Vector3(pit_ray_x,upper.y+.4,pit_edge-1),Vector3(pit_ray_x,upper.y+.4,pit_edge+1)).is_empty(),"pit opening has no hidden blocker")
	for cut: int in [Skyway.PIT_INLET_FIRST,Skyway.PIT_INLET_LAST]:
		var join: Vector3 = track._point(cut,-Skyway.HALF_LANE)
		for height: float in [.22,.96,1.27]:
			var seam := ray(base,join+Vector3(-.45,height,.20),join+Vector3(.45,height,.20))
			check(seam.get("collider")==track._road_collision,
				"pit/race rail return has no physical slit at %s and %.2f m" % [cut,height])

	check(not ray(base,Vector3(pit_ray_x,upper.y+1,-30),Vector3(pit_ray_x,upper.y-1,-30)).is_empty(),"pit apron joins main lane")
	check(ray(base,lower+Vector3.UP*8,lower+Vector3.UP*12).is_empty(),"atrium roof has a shaft opening")
	var lower_front := lower+Vector3(0,1.07,3.47)
	var lower_back := lower+Vector3(0,1.07,1.73)
	check(absf((lower.z+2.29)-(Base.ATRIUM_BACK_WALL_Z+.29))<.015
		and ray(base,lower_front,lower_back).is_empty(),
		"open lower entrance is passable and on the existing Atrium wall face")
	check(ray(base,lower+Vector3(0,3.31,3.5),lower+Vector3(0,3.58,1.75)).get("collider")==track._road_collision,
		"opaque fixed header prevents viewing or jumping up the shaft")
	check(ray(base,lower+Vector3(.1,2.63,0),lower+Vector3(.1,3.56,0)).get("collider")==track._lift,
		"the visible car roof has its own real collision")
	check(ray(base,lower+Vector3(2.28,4.0,2.68),lower+Vector3(2.28,4.0,1.97)).get("collider")==track._road_collision,
		"physical black guide beam matches its visible position")
	check(ray(base,lower+Vector3(2.38,4.0,2.68),lower+Vector3(2.38,4.0,2.24)).get("collider")==track._road_collision,
		"the thin blue guide rail is physical without intruding into the moving car")

	check(not base.is_racetrack_at(base.to_global(lower)) and base.is_racetrack_at(base.to_global(upper)),"elevated zone does not replace atrium")
	var gate_a := upper+Vector3(0,.60,1.88)
	var gate_b := upper+Vector3(0,.60,2.55)
	check(ray(base,gate_a,gate_b).get("collider")==track._upper_gate,"upper shaft gate stays physically closed without the car")

	# The raised enclosure follows the level road instead of filling the
	# giant infield. Confirm room for jumps, walls at window height, and the
	# full-width pit opening all the way from its apron to the track.
	const COVER := 15.2
	var outer_wall := Skyway.HALF_LANE+.55
	for i in [4,16,32,48,65,78,96,111,125]:
		for band: float in [-13.0,0.0,13.0]:
			var lane: Vector3 = track._point(i,band).lerp(track._point(i+1,band),.5)
			var overhead := ray(base,lane+Vector3.UP*16.3,lane+Vector3.UP*13)
			check(overhead.get("collider")==track._road_collision
				and absf(base.to_local(overhead.position).y-lane.y-COVER)<.12,
				"continuous canopy stands over fifteen meters clear at track segment %d" % i)
		var inner: Vector3 = track._point(i,outer_wall-.8).lerp(track._point(i+1,outer_wall-.8),.5)+Vector3.UP*4.2
		var beyond: Vector3 = track._point(i,outer_wall+.8).lerp(track._point(i+1,outer_wall+.8),.5)+Vector3.UP*4.2
		check(ray(base,inner,beyond).get("collider")==track._road_collision,
			"glazed outer walls are continuous and physical at track segment %d" % i)
	check(ray(base,Vector3(pit_ray_x,upper.y+4,pit_edge-2),Vector3(pit_ray_x,upper.y+4,pit_edge+3)).is_empty(),
		"the tall enclosed pit doorway remains unobstructed")
	var lift_cover := ray(base,upper+Vector3.UP*16.3,upper+Vector3.UP*13)
	check(lift_cover.get("collider")==track._road_collision and absf(base.to_local(lift_cover.position).y-upper.y-COVER)<.02,
		"the pit and elevator arrival are enclosed too")
	var pit_wall := ray(base,Vector3(pit_ray_x,upper.y+4,-5),Vector3(pit_ray_x,upper.y+4,-3))
	check(pit_wall.get("collider")==track._road_collision,"pit facade closes the full flight deck")
	check(ray(base,Vector3(-20,upper.y+12,0),Vector3(-20,upper.y+4,0)).is_empty(),
		"the original inner enclosure leaves headroom above the center court")
	var roof_ray := ray(base,Vector3(-20,60,0),Vector3(-20,51,0))
	check(roof_ray.get("collider")==track._road_collision and absf(base.to_local(roof_ray.position).y-Skyway.HANGAR_RIDGE)<.05,
		"the new outer envelope closes the roof across the full central court")
	var under_ray := ray(base,Vector3(22,31,9),Vector3(22,27,9))
	check(under_ray.get("collider")==track._road_collision and absf(base.to_local(under_ray.position).y-Skyway.HANGAR_BASE)<.05,
		"the outer belly is contiguous above Meridian")
	check(ray(base,Vector3(lower.x,27,lower.z),Vector3(lower.x,31,lower.z)).is_empty(),
		"the elevator keeps its full service slot through the sealed belly")
	for axis: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		for height: float in [30.4,41.0,53.35]:
			var margin := Skyway.HANGAR_HALF.x if absf(axis.x)>.5 else Skyway.HANGAR_HALF.y
			var center := Vector3(0,height,0)
			check(ray(base,center+axis*(margin+2),center+axis*(margin-2)).get("collider")==track._road_collision,
				"the outer shell has no exposed side at %s %.1f" % [axis,height])
	# Removed stadium corners stay open to the sky; every diagonal chord of
	# the new footprint still physically encloses the 75 m race-lane radius.
	for i in Skyway.HANGAR_PLAN.size():
		var edge: Vector2 = (Skyway.HANGAR_PLAN[i]+Skyway.HANGAR_PLAN[(i+1)%Skyway.HANGAR_PLAN.size()])*.5
		var delta := Vector3(edge.x,0,edge.y).normalized()
		var center := Vector3(edge.x,42,edge.y)
		check(edge.length()>Skyway.TURN+Skyway.HALF_LANE+4.0,"rounded hull stays outside the driving lane")
		check(ray(base,center+delta*2,center-delta*2).get("collider")==track._road_collision,"every glass bay physically seals")
	check(ray(base,Vector3(109,61,65),Vector3(109,30,65)).get("collider")!=track._road_collision,
		"retired stadium corner no longer blocks open sky")
	var canopy_mesh := track.get_node_or_null("FlightDeckCanopy") as MeshInstance3D
	var frame_mesh := track.get_node_or_null("FlightDeckWindowFrames") as MeshInstance3D
	var glass_mesh := track.get_node_or_null("FlightDeckGlazing") as MeshInstance3D
	var pane := glass_mesh.material_override as StandardMaterial3D if glass_mesh else null
	var panel := canopy_mesh.material_override as StandardMaterial3D if canopy_mesh else null
	var original_glass := base._materials[&"glass"] as StandardMaterial3D
	check(pane!=null and pane.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA
		and pane.cull_mode==BaseMaterial3D.CULL_DISABLED
		and pane.albedo_color==original_glass.albedo_color and pane.albedo_color.a<.25,
		"actual glazing matches the Atrium window tint and is visibly transparent, not opaque")
	check(panel!=null and frame_mesh!=null and panel==frame_mesh.material_override
		and panel.albedo_color==Color("#68747a") and is_equal_approx(panel.roughness,.73)
		and panel.cull_mode==BaseMaterial3D.CULL_DISABLED,
		"double-sided canopy and mullions share Meridian cladding tint and finish")
	var enclosure_vertices := 0
	for name in ["FlightDeckCanopy","FlightDeckWindowFrames","FlightDeckGlazing","FlightDeckCeilingGuide"]:
		var cover := track.get_node_or_null(name) as MeshInstance3D
		check(cover!=null and cover.mesh.get_surface_count()==1,"enclosure uses one bounded draw for "+name)
		if cover!=null:
			enclosure_vertices += cover.mesh.surface_get_array_len(0)
	check(enclosure_vertices>0 and enclosure_vertices<8500,"outlining the entire track stays below the enclosure vertex budget")

	var hangar := track.get_node_or_null("SkywayHangarSteel") as MultiMeshInstance3D
	var hangar_glass := track.get_node_or_null("SkywayHangarGlazing") as MeshInstance3D
	check(hangar!=null and hangar.multimesh.instance_count<=80 and hangar.get_child_count()==0
		and hangar_glass!=null and hangar_glass.mesh.get_surface_count()==1
		and hangar_glass.material_override==track._hangar_glass and hangar_glass.material_override!=pane,
		"outer glazing has independent visibility without increasing the draw budget")
	if hangar and hangar_glass:
		var bounds := hangar_glass.mesh.get_aabb()
		check(is_equal_approx(bounds.size.x,Skyway.HANGAR_HALF.x*2.0) and is_equal_approx(bounds.size.z,Skyway.HANGAR_HALF.y*2.0) and bounds.size.y<14.0,
			"the glass ribbon visibly surrounds all bends")
		var outer_pane := hangar_glass.material_override as StandardMaterial3D
		var original_tint := original_glass.albedo_color
		var original_roughness := original_glass.roughness
		for eye: Vector3 in [Vector3(140,42,0),Vector3(-140,42,0),Vector3(0,42,90),Vector3(0,42,-90),Vector3(0,60,0),Vector3(0,56,76),Vector3(78,42,70)]:
			base.update_exterior_glazing(base.to_global(eye))
			check(outer_pane.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and original_glass.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,
				"external view blocks the real hangar and Atrium glazing: %s"%eye)
			check(not base.is_racetrack_at(base.to_global(eye)), "exterior and sloped roof are not racetrack interior")
		for eye: Vector3 in [Vector3(0,42,0),Vector3(Skyway.HANGAR_HALF.x-3,40,0),Vector3(0,40,76)]:
			base.update_exterior_glazing(base.to_global(eye))
			check(outer_pane.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and base.is_racetrack_at(base.to_global(eye)),
				"interior hangar retains outward views and consistent zone classification")
		base.update_exterior_glazing(base.to_global(Vector3(0,10.7,0)))
		check(original_glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and original_glass.albedo_color==original_tint
			and original_glass.roughness==original_roughness and pane.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,
			"returning inside restores transparent Atrium glazing without changing its finish or the inner track panes")

	var mounted := track.get_node_or_null("SkywayAtriumRootShoes") as MultiMeshInstance3D
	var mounted_braces := track.get_node_or_null("SkywayAtriumLoadChords") as MeshInstance3D
	check(mounted!=null and mounted_braces!=null and mounted.multimesh.instance_count==24
		and mounted_braces.get_meta(&"chord_count",0)==12 and mounted_braces.mesh.get_surface_count()==1
		and mounted_braces.get_child_count()==0 and mounted_braces.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"all four complete airframe-to-hangar load paths stay batched")
	if mounted and mounted_braces:
		var shell_vertices := mounted_braces.mesh.get_faces()
		var lowest := INF
		for vertex in shell_vertices:
			lowest = minf(lowest,vertex.y)
		check(lowest>=Base.ATRIUM_CEILING+.024 and lowest<=Base.ATRIUM_CEILING+.026,
			"only the protective buried roof clearance trims the structural roots")
		var marked_eye := Vector3(11.86,10.65,11.80)
		# Two sampled rays from the report view where the brace used to
		# appear in front of the interior wall/ceiling, not behind it.
		for expected: Vector3 in [
				Vector3(20.70685,Base.ATRIUM_CEILING,17.730),
				Vector3(20.38243,Base.ATRIUM_CEILING,17.557)]:
			var ceiling := ray(base,marked_eye,expected+(expected-marked_eye).normalized()*.2)
			check(ceiling.get("collider")==base._body
				and base.to_local(ceiling.position).distance_to(expected)<.009,
				"the marked Atrium ceiling collision is still at its original position")
			var protrusion := false
			for k in range(0,shell_vertices.size(),3):
				protrusion = protrusion or Geometry3D.segment_intersects_triangle(marked_eye,expected,
					shell_vertices[k],shell_vertices[k+1],shell_vertices[k+2])!=null
			check(not protrusion,"marked view reaches the collidable ceiling before any support metal")
		for i in 4:
			var foot: Vector3 = mounted_braces.get_meta(&"roof_bearings")[i]
			var bearing := ray(base,foot+Vector3.UP*3.0,foot-Vector3.UP*1.3)
			check(foot.y<Base.ATRIUM_ROOF_Y+Base.ATRIUM_ROOF_THICKNESS*.5+.59
				and bearing.get("collider")==base._body,
				"support %d physically seats inside the actual Atrium roof deck" % i)
	var support_frame := track.get_node_or_null("CanopyLoadFrames") as MultiMeshInstance3D
	var support_braces := track.get_node_or_null("SuspensionTrussBraces") as MultiMeshInstance3D
	check(support_frame!=null and support_braces!=null and support_frame.multimesh.instance_count==24
		and support_braces.multimesh.instance_count==68,
		"ring, pod braces and Atrium roof roots use two bounded support draws")
	if support_frame and support_braces:
		check(support_frame.get_child_count()==0 and support_braces.get_child_count()==0
			and support_frame.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			and support_braces.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"support meshes add neither collision nodes nor shadow passes")

	var ceiling := track._lift.get_node_or_null("CabinCeiling") as MeshInstance3D
	var rear := track._lift.get_node_or_null("CabinRearCladding") as MeshInstance3D
	for side: String in ["Atrium","Skyway"]:
		var portal: Node3D = track.get_node(side+"FlushElevatorWall")
		var plate: MeshInstance3D = portal.get_node("StationPlaque")
		var floor_number: Label3D = portal.get_node("FloorNumber")
		var destination: Label3D = portal.get_node("Destination")
		var arrow: Node3D = portal.get_node("LandingDirection")
		check(floor_number.text==("02" if side=="Atrium" else "01")
			and destination.text==("SKYWAY" if side=="Atrium" else "ATRIUM"),"lower/upper sign text is separated into the correct panel slots")
		check(absf(floor_number.position.x-plate.position.x)<1.56 and absf(destination.position.x-plate.position.x)<.15
			and absf(arrow.position.x-plate.position.x)<1.66 and floor_number.outline_size==3,
			"fixed-width sign keeps the digits and arrow inset from the plaque")
	var moving_sides := 0
	for part in track._lift.get_children():
		if part is MeshInstance3D and String(part.name).begins_with("CabinSideCladding"):
			moving_sides+=1
	check(ceiling!=null and rear!=null and moving_sides==2,
		"roof, rear and both side walls belong to the moving car, not the track shell")
	if ceiling!=null and rear!=null:
		check(ceiling.get_aabb().size.x>=4.35 and rear.position.y-rear.get_aabb().size.y*.5<.55,
			"cab shielding spans the whole car and overlaps its original guard frame")
	check(track._cabin_doors.size()==2 and not track._cabin_doors[0].visible and not track._cabin_doors[1].visible,
		"doors are completely retracted on the lower landing")

	for leaf: MeshInstance3D in track._cabin_doors:
		var joints := leaf.find_children("DoorJoint*","MeshInstance3D",false,false)
		var edges := leaf.find_children("DoorEdge*","MeshInstance3D",false,false)
		check(joints.size()==2 and edges.size()==2,"both sides of each moving leaf have visible seam trim")
		for surface_side: String in ["Inside","Outside"]:
			var joint := leaf.get_node_or_null("DoorJoint"+surface_side) as MeshInstance3D
			var edge := leaf.get_node_or_null("DoorEdge"+surface_side) as MeshInstance3D
			var sign_z := -1.0 if surface_side=="Inside" else 1.0
			check(joint!=null and edge!=null and joint.position.z*sign_z>.05 and edge.position.z*sign_z>.05,
				"named seam and lip occupy the correct face of the moving leaf")
	var interior_materials := 0
	for part in track._lift.get_children():
		if part is MeshInstance3D:
			var stable := part.material_override as ShaderMaterial
			if stable!=null and stable.shader.resource_path=="res://shaders/skyway_cabin.gdshader":
				interior_materials+=1
				check(stable.shader.code.contains("unshaded") and stable.shader.code.contains("fog_disabled"),
					"car lighting does not inherit a different rendering environment between floors")
	check(interior_materials==17,"all cabin surfaces consistently use lighting baked into the moving car")
	check(track._lift.find_children("CabinCeilingLight*","MeshInstance3D",false,false).is_empty() and track._lift.find_children("FloorGlow*","MeshInstance3D",false,false).size()==2,"overhead lights replaced by two floor glow strips")
	# Both floor strips share the attenuated material, not the brighter rail
	# finish. Check endpoints, midpoint, restored day, and stable steel.
	for phase: float in [0.0,.25,.5,.75,1.0,.5,0.0]:
		track.set_cabin_night(phase)
		var blend := smoothstep(0.0,1.0,phase)
		var expected_gain := lerpf(Skyway.FLOOR_STRIP_DAY_GAIN,Skyway.FLOOR_STRIP_NIGHT_GAIN,blend)
		var actual_gain := float(track._cabin_floor_strip.get_shader_parameter(&"strip_gain"))
		check(is_equal_approx(actual_gain,expected_gain) and actual_gain>=.30-.001 and actual_gain<=.40+.001,"floor guide is readable but no more than forty percent of the full powered gain")
		check(is_equal_approx(float(track._cabin_side_finish.get_shader_parameter(&"strip_gain")),1.0),"handrail lights remain at their original gain")
		check(is_equal_approx(float(track._cabin_floor_finish.get_shader_parameter(&"powered_strip")),0.0),"floor plate retains baked steel lighting")
		for suffix: String in ["Left","Right"]:
			var guide := track._lift.get_node("FloorGlow"+suffix) as MeshInstance3D
			check(guide.material_override==track._cabin_floor_strip,"both floor guides use the same softened finish")
	var rear_sign := track._lift.get_node("CabinIdentification") as Label3D
	var rear_area: Vector2 = rear_sign.get_meta(&"sign_safe_area",Vector2.ZERO)
	var rear_size: Vector2 = SignFit.dimensions(rear_sign)
	check(rear_area==Vector2(1.88,.43) and rear_size.x<=rear_area.x+.001 and rear_size.y<=rear_area.y+.001,"cabin plaque copy and outline remain inside the sign")
	var floor_panel := track._lift.get_node("CarriageMat") as MeshInstance3D
	var floor_finish := floor_panel.material_override as ShaderMaterial
	var strip := (track._lift.get_node("FloorGlowLeft") as MeshInstance3D).material_override as ShaderMaterial
	var ceiling_finish := ceiling.material_override as ShaderMaterial
	var neutral_tint: Color = ceiling_finish.get_shader_parameter(&"steel_tint")
	base.set_atrium_night(0.0)
	var day_tint: Color = floor_finish.get_shader_parameter(&"steel_tint")
	var day_strip: Color = strip.get_shader_parameter(&"steel_tint")
	base.set_atrium_night(1.0)
	var night_tint: Color = floor_finish.get_shader_parameter(&"steel_tint")
	var night_strip: Color = strip.get_shader_parameter(&"steel_tint")
	check(track._cabin_side_finish.get_shader_parameter(&"steel_tint")==Color("#ffce94") and track._signal.emission.is_equal_approx(Color("#ffad62")),"cabin side and landing signal lighting follow night phase")
	base.set_atrium_night(.5)
	var middle_tint: Color = floor_finish.get_shader_parameter(&"steel_tint")
	check(day_tint.is_equal_approx(Color("#485b61")) and night_tint.is_equal_approx(Color("#51463b"))
		and middle_tint.is_equal_approx(day_tint.lerp(night_tint,.5))
		and is_zero_approx(float(floor_finish.get_shader_parameter(&"powered_strip")))
		and not is_same(strip,floor_finish)
		and day_strip.is_equal_approx(Color("#54a6a0")) and night_strip.is_equal_approx(Color("#b78753"))
		and (strip.get_shader_parameter(&"steel_tint") as Color).is_equal_approx(day_strip.lerp(night_strip,.5))
		and is_equal_approx(float(strip.get_shader_parameter(&"powered_strip")),1.0)
		and ceiling_finish.get_shader_parameter(&"steel_tint")==neutral_tint,
		"muted lift floor and distinct narrow powered strips fade with time while ceiling stays stable")
	base.set_atrium_night(0.0)

	var actor := Player.new()
	root.add_child(actor)
	actor.global_position = base.to_global(lower+Vector3.UP*.1)
	actor.health = 73.0
	actor._regen_wait = 100.0
	# Allow gravity to actually settle the actor onto the clean carriage.
	await ticks(14)
	check(actor.is_on_floor(),"elevator floor supports a live player")
	check(base.call_racetrack_lift(actor) and base.racetrack_lift_in_transit() and actor.active,"boarding starts the ascent without taking away controls")
	await ticks(140)
	check(track._cabin_doors[0].visible and track._cabin_doors[1].visible
		and is_equal_approx(track._cabin_doors[0].scale.x,1.0) and is_equal_approx(track._cabin_doors[1].scale.x,1.0),
		"full-height front panels close the cabin during travel")
	check(base.to_local(actor.global_position).y > lower.y+10.0 and base.to_local(actor.global_position).y < upper.y-4.0 and actor.active,"player visibly travels mid shaft with live controls")
	check(actor.camera.global_position.distance_to(actor.global_position)<2.3,"camera travels in the elevator with the body")
	await ticks(170)
	check(not base.racetrack_lift_in_transit() and actor.active and absf(base.to_local(actor.global_position).y-upper.y)<.2,"lift arrives at the upper deck with control intact")
	check(ray(base,gate_a,gate_b).is_empty() and not track._cabin_doors[0].visible and not track._cabin_doors[1].visible,
		"docked upper car removes the gate collision and retracts the cabin doors")
	var dummies: Array = base.racetrack_enemies()
	check(dummies.size()==8,"practice loop keeps eight spaced, colliding ramming stations, not fifteen")
	for index in dummies.size():
		var item: CharacterBody3D = dummies[index]
		var adjacent: CharacterBody3D = dummies[(index+1)%dummies.size()]
		check(item.global_position.distance_to(adjacent.global_position)>35.0,
			"neighboring dummies are far enough apart to take another line")
		check(item is CharacterBody3D and item.is_in_group("arena_enemy") and item.enabled and not item.active,"dummy can be rammed but does not aggro")
		var dummy_at := base.to_local(item.global_position)
		check(ray(base,dummy_at+Vector3.UP*0.6+Vector3.RIGHT,dummy_at+Vector3.UP*.60-Vector3.RIGHT,2).get("collider")==item,"dummy has actual body collision")
	# The closed circular lane is drivable at full throttle in either
	# direction, including the seam and pit inlet. Dummies leave its center clear.
	for side: float in [-1.0,1.0]:
		var start: Vector3 = track._point(Skyway.NORTH_SAMPLE)
		actor.reset_player(base.to_global(start+Vector3.UP*.07))
		actor.rotation.y = base.rotation.y-side*PI*.5
		actor.set_traversal_mode(&"motorcycle")
		await ticks(12)
		check(actor.use_traversal(),"motorcycle mounts on the circular lane")
		actor.velocity = -actor.global_basis.z*Player.MOTORCYCLE_SPEED
		var steering := &"move_right" if side>0.0 else &"move_left"
		Input.action_press(&"move_forward")
		Input.action_press(steering,Player.MOTORCYCLE_SPEED/(Skyway.TURN*1.42))
		var grounded_ticks := 0
		var total_angle := 0.0
		var last_angle := 0.0
		for frame in 327:
			await ticks(1)
			var at := base.to_local(actor.global_position)
			var angle := atan2(at.x,-at.z)
			total_angle += wrapf(angle-last_angle,-PI,PI)
			last_angle = angle
			if actor.is_on_floor():
				grounded_ticks += 1
		Input.action_release(steering)
		Input.action_release(&"move_forward")
		check(total_angle*side>TAU and grounded_ticks==327 and actor.motorcycle_speed()>68.0,
			"uninterrupted full-speed lap %s: %s rad, %s grounded ticks, %.1f m/s" %
			[side,total_angle,grounded_ticks,actor.motorcycle_speed()])
		check(actor.use_traversal(),"motorcycle dismounts after full lap")
	var first_at := base.to_local(dummies[0].global_position)
	var ahead: Vector3 = (track._point(6)-track._point(5)).normalized()
	actor.relocate_player(base.to_global(first_at-ahead*8.5))
	actor.rotation.y = base.rotation.y+atan2(-ahead.x,-ahead.z)
	actor.set_traversal_mode(&"motorcycle")
	actor.motorcycle_impact.connect(func(speed: float): ram_speed = speed)
	await ticks(4)
	check(actor.use_traversal(),"motorcycle mounts on the course")
	Input.action_press(&"move_forward")
	for frame in 160:
		await ticks(1)
		if ram_speed > 0.0:
			break
	Input.action_release(&"move_forward")
	check(ram_speed>2.0 and not dummies[0].enabled and is_equal_approx(actor.motorcycle_speed(),ram_speed*.75),
		"live motorcycle sweep defeats a target and retains 75% of speed")
	check(actor.use_traversal(),"motorcycle dismounts after a ram")
	actor.relocate_player(base.to_global(upper+Vector3.UP*.1))
	actor.health = 73.0
	actor._regen_wait = 100.0
	await ticks(2)
	check(base.call_racetrack_lift(actor),"ride can return to atrium")
	await ticks(32)
	actor.active = false # Simulate closing the game menu over the active ride.
	await ticks(278)
	check(not actor.active and absf(base.to_local(actor.global_position).y-lower.y)<.2 and is_equal_approx(actor.health,73.0),
		"rides down without healing or overriding menu/focus lock")
	# Replay the marked lower-bay approach after leaving the car on the
	# Skyway, then summon it from outside and step underneath it.
	track._move_to(upper)
	await ticks(315)
	actor.reset_player(base.to_global(lower+Vector3(-1.11,.07,4.01)))
	actor.rotation.y = base.rotation.y
	await ticks(10)
	check(base.call_racetrack_lift(actor), "empty Skyway car can be called down from the marked approach")
	check(ray(base,lower_front,lower_back).get("collider")==track._lower_gate,
		"closed lower landing prevents a real walk into the empty shaft")
	Input.action_press(&"move_forward")
	await ticks(55)
	Input.action_release(&"move_forward")
	check(base.to_local(actor.global_position).z>lower.z+2.40,
		"a live player cannot walk through the absent carriage door")
	# Inject an occupant to exercise the independent obstruction interlock,
	# e.g. if someone lands inside while the door is closing.
	actor.relocate_player(base.to_global(lower+Vector3(-1.11,.07,.4)))
	await ticks(310)
	var occupied_at := base.to_local(actor.global_position)
	check(absf(occupied_at.x-lower.x)<1.3 and absf(occupied_at.z-lower.z)<.65
		and occupied_at.y>=lower.y-.05 and actor.is_on_floor(),
		"descending car cannot press the caller through the Atrium floor")
	check(base.racetrack_lift_in_transit() and actor.active
		and base.racetrack_lift_prompt(actor.global_position)=="Step clear of the lower lift bay",
		"empty lift pauses safely above the bay and tells the player how to clear it")
	Input.action_press(&"crouch")
	await ticks(15)
	Input.action_release(&"crouch")
	check(base.to_local(actor.global_position).y>=lower.y-.05,
		"crouching in the marked spot still cannot clip through the deck")
	actor.relocate_player(base.to_global(lower+Vector3(0,.07,4.01)))
	await ticks(8)
	await ticks(145)
	check(not base.racetrack_lift_in_transit() and track._lift.position.is_equal_approx(lower)
		and actor.active and actor.is_on_floor(),"backing out resumes the empty lift's normal arrival")
	base.reset_racetrack()
	check(dummies[0].enabled,"killed dummies can be reset")
	if failed == 0:
		print("MERIDIAN SKYWAY PASS: %.0f m circuit, %.1f m relief, %d colliding practice dummies, and reversible carriage." % [length,hi-lo,dummies.size()])
	quit(failed)
