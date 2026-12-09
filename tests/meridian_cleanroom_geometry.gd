extends SceneTree
const Hub := preload("res://scenes/meridian_twin_keels.tscn")
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool,label: String) -> void:
	if not ok:
		printerr("TWIN KEELS FAIL: ",label)
		fails+=1
func cast(a:Vector3,b:Vector3,exclude:Array[RID]=[]) -> Dictionary:
	return root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,0xffffffff,exclude))
func _floor(at:Vector3, tolerance:=.12) -> bool:
	var hit:=cast(at+Vector3.UP*.34,at-Vector3.UP*.3)
	return hit.has("position") and absf((hit["position"] as Vector3).y-at.y)<tolerance
func _trace(a:Vector3,b:Vector3,points:int,label:String) -> void:
	for i in points+1:
		var p:=a.lerp(b,float(i)/points)
		_check(_floor(p),label+" floor "+str(i)+" "+str(p))
	_check(cast(a+Vector3.UP*1.0,b+Vector3.UP*1.0).is_empty(),label+" clear at walking height")
	_check(cast(b+Vector3.UP*1.0,a+Vector3.UP*1.0).is_empty(),label+" clear in reverse")
func _check_roof_slab(parent:Node3D,top_label:String,soffit_label:String) -> void:
	var upper:=parent.get_node(top_label) as MeshInstance3D
	var lower:=parent.get_node(soffit_label) as MeshInstance3D
	var body:=parent.get_node(top_label+"Body") as StaticBody3D
	var shape:=body.get_child(0) as CollisionShape3D
	var collision:=shape.shape as ConcavePolygonShape3D
	_check(absf(upper.get_aabb().position.y-lower.get_aabb().position.y-.24)<.002,"24cm roof section: "+top_label)
	_check(lower.mesh.get_faces().size()==30,"underside plus four closed fascia faces: "+top_label)
	_check(collision!=null and collision.get_faces().size()==upper.mesh.get_faces().size()+lower.mesh.get_faces().size(),"all roof surfaces share a single collision owner: "+top_label)
	_check(not parent.has_node(soffit_label+"Body"),"no duplicate soffit collider: "+top_label)

# Every welded triangle edge must have exactly two incident faces.
# Quantize only for floating-point roundoff at a shared miter.
func _check_matching_frame_solids(parent:Node3D, family:String, expected:int) -> void:
	var meshes:=parent.find_children(family+"*","MeshInstance3D",false,false)
	var bodies:=parent.find_children(family+"*","StaticBody3D",false,false)
	_check(meshes.size()==expected and bodies.size()==expected,"one physical solid per visible "+family)
	for mesh:MeshInstance3D in meshes:
		var matching:=0
		for body:StaticBody3D in bodies:
			if not body.position.is_equal_approx(mesh.position) or not body.basis.is_equal_approx(mesh.basis):
				continue
			var shape_node:=body.get_child(0) as CollisionShape3D
			var shape:=shape_node.shape as BoxShape3D
			if shape!=null and shape.size.is_equal_approx(mesh.get_aabb().size) and not shape_node.disabled and body.collision_layer==1:
				matching+=1
		_check(matching==1,"exact physical profile: "+String(mesh.name))

func _closed_mesh(mesh:Mesh) -> bool:
	var faces:=mesh.get_faces()
	var edges:Dictionary={}
	for i in range(0,faces.size(),3):
		for j in 3:
			var a:=str(faces[i+j].snapped(Vector3.ONE*.0001))
			var b:=str(faces[i+(j+1)%3].snapped(Vector3.ONE*.0001))
			if a==b:
				return false
			var key:=a+"|"+b if a<b else b+"|"+a
			edges[key]=int(edges.get(key,0))+1
	for count in edges.values():
		if count!=2:
			return false
	return not edges.is_empty()

func _run() -> void:
	var n:=Hub.instantiate()
	root.add_child(n)
	await physics_frame
	await physics_frame
	for keel_name: String in ["PortKeel","StarboardKeel"]:
		var keel: Node3D=n.get_node(keel_name)
		var rim_mesh:=keel.get_node("RecessedDeckRim") as MeshInstance3D
		var trim_mesh:=keel.get_node("WarmRim") as MeshInstance3D
		var rim_body:=keel.get_node("RecessedDeckRimBody") as StaticBody3D
		var expected_sections:=10
		var expected_faces:=264
		_check(rim_mesh.mesh.get_faces().size()==expected_faces and trim_mesh.mesh.get_faces().size()==expected_faces,"all original rim spans plus transit cut caps retained: "+keel_name)
		_check(_closed_mesh(rim_mesh.mesh) and _closed_mesh(trim_mesh.mesh),"rim and light have welded watertight mitered corners: "+keel_name)
		_check(rim_body.get_child_count()==expected_sections,"one convex solid per retained rim span: "+keel_name)
		var visual_vertices:=rim_mesh.mesh.get_faces()
		for child:Node in rim_body.get_children():
			var shape:ConvexPolygonShape3D=(child as CollisionShape3D).shape
			_check(shape.points.size()==8,"solid section has eight authored profile corners")
			for point:Vector3 in shape.points:
				var matches:=false
				for visual:Vector3 in visual_vertices:
					if visual.is_equal_approx(point):
						matches=true
						break
				_check(matches,"solid vertex matches visual miter")
		_check(absf(rim_mesh.get_aabb().end.y-12.13)<.001 and absf(trim_mesh.get_aabb().end.y-12.19)<.001,"rim and trim preserve original vertical datums: "+keel_name)
		_check(not keel.has_node("WarmRimBody"),"decorative trim adds no collision")
		var sign_x:float=-1.0 if keel_name=="PortKeel" else 1.0
		# Query just the rim collider, because roofs and the route itself can
		# also cross a long ray. All eight actual corner centres remain solid.
		for corner:Vector2 in n._keel_footprint:
			var at:=Vector3(sign_x*corner.x,12.16,corner.y)
			# Avoid rays coincident with the zero-width shared convex edge.
			var supported:=0
			for delta:Vector3 in [Vector3(.06,0,.06),Vector3(-.06,0,.06),Vector3(.06,0,-.06),Vector3(-.06,0,-.06)]:
				var hit:=cast(at+delta,at+delta-Vector3.UP*.20)
				if hit.get("collider")==rim_body:
					supported+=1
			_check(supported>=2,"corner join remains solid across nearby samples: "+str(at))
		for part:String in ["ThrusterHousing","ThrusterCore"]:
			var meshes:=keel.find_children(part+"*","MeshInstance3D",false,false)
			var bodies:=keel.find_children(part+"*","StaticBody3D",false,false)
			_check(meshes.size()==4 and bodies.size()==4,"all four "+part+" solids per keel")
			for i in mini(meshes.size(),bodies.size()):
				var mesh:=meshes[i] as MeshInstance3D
				var body:=bodies[i] as StaticBody3D
				_check(body.position.is_equal_approx(mesh.position) and (body.get_child(0).shape as BoxShape3D).size.is_equal_approx((mesh.mesh as BoxMesh).size),"matching static collision: "+part)
		_check(keel.find_children("ThrusterPlume*","StaticBody3D",false,false).is_empty(),"decorative exhaust remains non-solid")
		var outlets:=keel.find_children("ThrusterExhaust*","MeshInstance3D",false,false)
		_check(outlets.size()==4,"four visible exhaust outlets per keel")
		var plumes:=keel.find_children("ThrusterPlume*","MeshInstance3D",false,false)
		_check(plumes.size()==4,"four visible exhaust plumes per keel")
		for child in plumes:
			var plume:=child as MeshInstance3D
			_check(plume.mesh is ArrayMesh and plume.get_aabb().size.y>13.0,"long irregular modeled exhaust replaces cone")
			var finish:=plume.material_override as StandardMaterial3D
			_check(finish.vertex_color_use_as_albedo and finish.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"plume uses the submitted opacity gradient")
			var arrays:=plume.mesh.surface_get_arrays(0)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
			_check(vertices.size()==colors.size() and not colors.is_empty(),"every exhaust vertex has a fade value")
			if vertices.size()==colors.size():
				var root_count:=0
				var tip_count:=0
				for i in vertices.size():
					var depth:=clampf((-vertices[i].y-.76)/14.0,0.0,1.0)
					_check(absf(colors[i].a-(1.0-smoothstep(.20,1.0,depth)))<.008,"exhaust alpha follows axial fade")
					_check(colors[i].r>.99 and colors[i].g>.99 and colors[i].b>.99,"neutral fade preserves dynamic exhaust tint")
					if depth<.01 and colors[i].a>.99:
						root_count+=1
					if depth>.99 and colors[i].a<.01:
						tip_count+=1
				_check(root_count>0 and tip_count>0,"exhaust root remains visible and tip fades out")
		_check(keel.find_children("ThrusterVane*","MeshInstance3D",false,false).is_empty(),"old grate louvers removed")
		var bells:=keel.find_children("ThrusterNozzle*","MeshInstance3D",false,false)
		_check(bells.size()==4,"four tapered nozzle bells per keel")
		for bell in bells:
			var shape:=bell.mesh as CylinderMesh
			_check(shape!=null and not shape.cap_bottom and shape.bottom_radius>shape.top_radius,"open nozzle expands downward")
		# Cosmetic collars are continuous outside the physical nozzle and
		# finish inside its existing rim envelope without capping the outlet.
		var previous_bottom:=INF
		var previous_radius:=INF
		var seen_finishes:Array[Material]=[]
		for family:String in ["CyberBellSteel","CyberBellRail","CyberBellSignal"]:
			var bands:=keel.find_children(family+"*","MeshInstance3D",false,false)
			_check(bands.size()==4 and keel.find_children(family+"*","StaticBody3D",false,false).is_empty(),"four cosmetic bands only: "+family)
			for band:MeshInstance3D in bands:
				var shape:=band.mesh as CylinderMesh
				var top:=band.position.y+shape.height*.5
				var bottom:=band.position.y-shape.height*.5
				var original_top:=lerpf(2.18,3.25,(.745-top)/1.45)
				var original_bottom:=lerpf(2.18,3.25,(.745-bottom)/1.45)
				_check(not shape.cap_top and not shape.cap_bottom and shape.top_radius>original_top and shape.bottom_radius>original_bottom,"external collar leaves the original bore open: "+family)
				_check(shape.bottom_radius<=3.26 and bottom>=-.65,"collar remains within the original lip envelope: "+family)
				_check(is_inf(previous_bottom) or (is_equal_approx(previous_bottom,top) and is_equal_approx(previous_radius,shape.top_radius)),"aligned collar seams: "+family)
				_check((band.material_override as StandardMaterial3D).emission_enabled==false,"no new lighting from trim")
				_check(bells.any(func(bell:MeshInstance3D)->bool: return is_equal_approx(bell.position.x,band.position.x) and is_equal_approx(bell.position.z,band.position.z)),"collar shares nozzle axis: "+family)
			if not bands.is_empty():
				var band:=bands[0] as MeshInstance3D
				var shape:=band.mesh as CylinderMesh
				previous_bottom=band.position.y-shape.height*.5
				previous_radius=shape.bottom_radius
				_check(not seen_finishes.has(band.material_override),"distinct finish for each collar: "+family)
				seen_finishes.append(band.material_override)
		_check(keel.find_children("ThrusterLip*","MeshInstance3D",false,false).size()==4,"four finished nozzle rims per keel")
		for family:String in ["ThrusterNozzle","ThrusterLip"]:
			var profiles:=keel.find_children(family+"*","MeshInstance3D",false,false)
			var owners:=keel.find_children(family+"*","StaticBody3D",false,false)
			_check(profiles.size()==4 and owners.size()==4,"four matching physical "+family+" profiles")
			for profile:MeshInstance3D in profiles:
				var matched:=0
				for owner:StaticBody3D in owners:
					if not owner.position.is_equal_approx(profile.position):
						continue
					var physical:=owner.get_child(0) as CollisionShape3D
					var surface:=physical.shape as ConcavePolygonShape3D
					if surface!=null and surface.backface_collision and not physical.disabled and owner.collision_layer==1 and surface.get_faces().size()==profile.mesh.get_faces().size():
						matched+=1
					var point:=profile.global_position
					if family=="ThrusterLip":
						point.y-=.055
					var outer:=point+Vector3.RIGHT*3.8
					var inner:=point+Vector3.RIGHT*2.0
					_check(cast(outer,inner).get("collider")==owner,"exterior shell blocks crossing")
					_check(cast(inner,outer).get("collider")==owner,"interior shell blocks crossing")
				_check(matched==1,"one exact collision surface for "+String(profile.name))
		for bell:MeshInstance3D in bells:
			var axis:=bell.global_position
			_check(cast(axis-Vector3.UP*1.1,axis+Vector3.UP*.35).is_empty(),"open throat remains unobstructed below core")
		_check(keel.find_children("ThrusterExhaust*","StaticBody3D",false,false).is_empty(),"glowing exhaust remains cosmetic")
		for outlet: Node in outlets:
			var mesh:=outlet as MeshInstance3D
			var finish:=mesh.material_override as StandardMaterial3D
			_check(mesh.position.y<1.0 and finish!=null and finish.emission_enabled,"underside exhaust is luminous and below the hull")
	for keel_name: String in ["PortKeel","StarboardKeel"]:
		var keel: Node3D=n.get_node(keel_name)
		for part: String in ["ChamferedPlating","ShadowChine"]:
			var body:=keel.get_node_or_null(NodePath(part+"Body")) as StaticBody3D
			_check(body!=null and body.get_child_count()==1 and body.get_child(0).shape is ConcavePolygonShape3D,"structural collision matches "+keel_name+"/"+part)
	# Exercise the exact visual clock boundary. A wrapping pulse must not
	# pop to a different scale merely because the clock was bounded.
	var saved_exhaust_phase:float=n._exhaust_phase
	n._exhaust_phase=n.EXHAUST_PHASE_PERIOD-.0015
	n.set_underside_rainbow(false,.001)
	var exhaust_scales:Array[Vector3]=[]
	for plume:MeshInstance3D in n._exhaust_meshes:
		exhaust_scales.append(plume.scale)
	n.set_underside_rainbow(false,.001)
	_check(n._exhaust_phase<.001,"exhaust visual clock wraps at its shared period")
	for i in n._exhaust_meshes.size():
		_check(n._exhaust_meshes[i].scale.distance_to(exhaust_scales[i])<.001,"each plume pulse is continuous across the clock wrap")
	for phase_sample in 24:
		n._exhaust_phase=float(phase_sample)*n.EXHAUST_PHASE_PERIOD/24.0
		n.set_underside_rainbow(false,.01)
		for plume:MeshInstance3D in n._exhaust_meshes:
			var root_y:float=plume.position.y+plume.get_aabb().end.y*plume.scale.y
			_check(absf(root_y-(float(plume.get_meta(&"exhaust_center_y"))+n.EXHAUST_ROOT_Y))<.001,"pulsing plume remains anchored at the nozzle opening")
	n._exhaust_phase=saved_exhaust_phase
	# Test the real underside from both sides, away from all eight nozzle
	# housings. The older exterior collision reports concern the carrier
	# itself, not the deliberately non-solid exhaust decorations.
	for side:float in [-1.0,1.0]:
		var keel:=n.get_node("PortKeel" if side<0.0 else "StarboardKeel")
		var underside:=keel.get_node("ShadowChineBody") as StaticBody3D
		for x:float in [80.0,102.0]:
			for z:float in [-34.0,4.0,41.0]:
				var low:=Vector3(side*x,2.7,z)
				var high:=Vector3(side*x,3.3,z)
				for hit:Dictionary in [cast(low,high),cast(high,low)]:
					_check(hit.get("collider")==underside and absf((hit.get("position",Vector3.ZERO) as Vector3).y-3.0)<.002,"lower hull physically seals at "+str([side*x,z]))
	for side:float in [-1.0,1.0]:
		var hit:=cast(Vector3(side*125,9,30),Vector3(side*100,9,30))
		_check(not hit.is_empty() and String(hit.collider.name).begins_with("ChamferedPlating"),"outer keel plating blocks passage from the exterior")
	n.set_cabin_night(1.0)
	_check(n._rainbow_exhausts[0].emission.r>n._rainbow_exhausts[0].emission.b,"night exhaust is orange")
	n.set_cabin_night(0.0)
	_check(n._rainbow_exhausts[0].emission.b>n._rainbow_exhausts[0].emission.r,"day exhaust is teal")
	var north_mount := n.get_node("StarboardArrival")
	var rim_ends := north_mount.find_children("RoadGuardJoin*","MeshInstance3D",false,false)
	var light_ends := north_mount.find_children("RoadEdgeLightJoin*","MeshInstance3D",false,false)
	_check(rim_ends.size()==2 and light_ends.size()==2,"each visible ramp rail and its light connect to the bow rim")
	for part: MeshInstance3D in rim_ends+light_ends:
		var bounds: AABB = part.transform*part.mesh.get_aabb()
		var lower_x := minf(absf(bounds.position.x-91.0),absf(bounds.end.x-91.0))
		_check(bounds.position.z<96.035 and bounds.end.z>96.03 and lower_x>5.25
			and (part.mesh as BoxMesh).size.y>.44,
			"rail neck spans the real gap without entering the drive lane")
	_check_matching_frame_solids(north_mount,"RoadGuardJoin",2)
	_check(north_mount.find_children("RoadEdgeLightJoin*","StaticBody3D",false,false).is_empty(),
		"thin luminous accents remain decorative; structural rail connectors are solid")
	for x:float in [86.5,91.0,95.5]:
		_check(cast(Vector3(x,11.8,94.8),Vector3(x,11.8,97.2)).is_empty(),"starboard ramp threshold keeps its driving lanes clear")
	var glazing: StandardMaterial3D=n._colors["glass"]
	_check(is_equal_approx(glazing.albedo_color.a,.29*.25),"initial glazing tint reduced by 75 percent")
	_check(is_equal_approx(glazing.albedo_color.r,glazing.albedo_color.b),"initial glazing has neutral white tint")
	n.update_finish_wear(1.0)
	_check(is_equal_approx(glazing.albedo_color.a,Color("#d8d8d858").a*.25),"worn glazing retains reduced tint")
	_check(is_equal_approx(glazing.albedo_color.r,glazing.albedo_color.b),"worn glazing remains neutral")
	n.update_finish_wear(0.0)
	_check(is_equal_approx(glazing.albedo_color.a,Color("#eeeeee4a").a*.25),"cleaned glazing retains reduced tint")
	_check(is_equal_approx(glazing.albedo_color.r,glazing.albedo_color.b),"cleaned glazing remains neutral")
	_trace(Vector3(91,0,150.9),Vector3(91,11.,95.99),35,"arrival ramp")
	for lane:float in [-3.8,0.0,3.8]:
		_trace(Vector3(-91+lane,0,165.9),Vector3(-91+lane,11,95.99),35,"independent port ramp")
		_check(cast(Vector3(-91+lane,12.0,93.0),Vector3(-91+lane,12.0,97.0)).is_empty(),"port hull rim opening clears the actual deck")
	for side:float in [-91.0,91.0]:
		var foot_z:float=166.0 if side<0.0 else 151.0
		for step:int in range(1,10):
			var ratio:=float(step)/10.0
			var at:=Vector3(side,lerpf(11.0,0.0,ratio),lerpf(96.0,foot_z,ratio))
			_check(n.arrival_supports_travel(n.to_global(at)),"authored ramp recognized as paved")
			_check(not n.arrival_supports_travel(n.to_global(at-Vector3.UP*2.0)),"underlying terrain is not the ramp")
			_check(not n.arrival_supports_travel(n.to_global(at+Vector3.RIGHT*6.5)),"outside guard is not paved ramp")
	_check(glazing.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"new hub glazing starts with optical transmission")
	var port_arrival:=n.get_node("PortArrival")
	_check(not port_arrival.has_node("PortRampLanding") and not port_arrival.has_node("PortRampLandingBody"),
		"no pavement mesh or collider extends beyond the port ramp foot")
	for x:float in [-94.8,-91.,-87.2]:
		_check(cast(Vector3(x,.4,171.),Vector3(x,-.4,171.)).is_empty(),"no invisible standalone ramp collider after the foot")
	var port_shell:=port_arrival.get_node("PortArrivalRampSoffit") as MeshInstance3D
	_check(port_shell.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"port ramp shell matches starboard shadow behavior")
	_check(port_arrival.find_children("PortRoadGuard*","StaticBody3D",false,false).size()==4,"port access has two physical side rails and two matching end connectors")
	_check_matching_frame_solids(port_arrival,"PortRoadGuardJoin",2)
	for x:float in [-95.5,-91.0,-86.5]:
		_check(cast(Vector3(x,11.8,94.8),Vector3(x,11.8,97.2)).is_empty(),"port ramp threshold keeps its driving lanes clear")
	_check(n.layout_zone(Vector3(-91,6.5,130))==&"arrival_ramp","port ramp shares arrival-zone semantics")
	var arrival:=n.get_node("StarboardArrival")
	for ramp:Array in [[arrival,"SlopingArrivalLane","ArrivalRampSoffit",91.0,151.0],[port_arrival,"PortSlopingArrivalLane","PortArrivalRampSoffit",-91.0,166.0]]:
		var parent:Node3D=ramp[0]
		var pavement:=parent.get_node(ramp[1]) as MeshInstance3D
		var shell_mesh:=parent.get_node(ramp[2]) as MeshInstance3D
		var owner:=parent.get_node(String(ramp[1])+"Body") as StaticBody3D
		var physical:=owner.get_child(0) as CollisionShape3D
		var shape:=physical.shape as ConcavePolygonShape3D
		_check(owner.get_child_count()==1 and not parent.has_node(String(ramp[2])+"Body"),"one authoritative collision body per ramp")
		_check(shape.get_faces().size()==pavement.mesh.get_faces().size()+shell_mesh.mesh.get_faces().size(),"ramp physical faces match top and full steel shell")
		_check(pavement.position.is_equal_approx(shell_mesh.position) and owner.position.is_equal_approx(pavement.position),"ramp shell shares pavement origin")
		for ratio:float in [.25,.5,.75]:
			var at:=Vector3(float(ramp[3]),lerpf(11.0,0.0,ratio),lerpf(96.0,float(ramp[4]),ratio))
			var upper_hit:=cast(at+Vector3.UP*.6,at-Vector3.UP*.6)
			var lower_hit:=cast(at-Vector3.UP*.6,at+Vector3.UP*.6)
			_check(upper_hit.get("collider")==owner and lower_hit.get("collider")==owner,"ramp section supports both top and underside")
			_check(absf((upper_hit.get("position",Vector3.ZERO) as Vector3).y-(lower_hit.get("position",Vector3.ZERO) as Vector3).y-.30)<.01,"physical ramp thickness matches visible 30cm section")
	_check_roof_slab(arrival,"IntegratedBowOverhang","IntegratedBowSoffit")
	var bow_body:=arrival.get_node("IntegratedBowOverhangBody")
	var bow_below:=cast(Vector3(91,17.35,79),Vector3(91,18.15,79))
	var bow_above:=cast(Vector3(91,18.15,79),Vector3(91,17.35,79))
	_check(bow_below.get("collider")==bow_body and bow_above.get("collider")==bow_body,"bow roof is solid in both directions")
	_check(absf((bow_above.get("position",Vector3.ZERO) as Vector3).y-(bow_below.get("position",Vector3.ZERO) as Vector3).y-.24)<.01,"bow roof has a true collision thickness")
	var canopy_ribs:=arrival.find_children("BowCanopyCrossbeam*","MeshInstance3D",false,false)
	_check(canopy_ribs.size()==3,"arrival canopy continues museum ceiling rhythm")
	for rib:MeshInstance3D in canopy_ribs:
		var bounds:=rib.get_aabb()
		_check(absf(rib.position.y+bounds.end.y-17.61)<.002,"bow rib meets the roof soffit")
		_check(rib.position.y+bounds.position.y>17.20,"arrival keeps ample pedestrian clearance")
		for offset:float in [-.13,.13]:
			var hit:=cast(Vector3(91,16.9,rib.position.z+offset),Vector3(91,17.45,rib.position.z+offset))
			_check(not hit.is_empty() and String(hit.collider.name).begins_with("BowCanopyCrossbeam"),"structural rib has matching collision beside the diffuser")
	var diffusers:=arrival.find_children("BowCanopyDiffuser*","MeshInstance3D",false,false)
	_check(diffusers.size()==3,"arrival canopy has matching recessed light rhythm")
	for diffuser:MeshInstance3D in diffusers:
		var bounds:=diffuser.transform*diffuser.get_aabb()
		var hit:=cast(Vector3(bounds.get_center().x,bounds.position.y-.10,bounds.get_center().z),
			Vector3(bounds.get_center().x,bounds.end.y+.10,bounds.get_center().z))
		_check(not hit.is_empty() and String(hit.collider.name).begins_with("BowCanopyDiffuserBody") and
			absf((hit.position as Vector3).y-bounds.position.y)<.005,"arrival light collision matches its visible underside")
	var headers:=arrival.find_children("BowWindowHeader*","MeshInstance3D",false,false)
	var panes:=arrival.find_children("HubGlazedWing*","MeshInstance3D",false,false)
	_check(headers.size()==2 and panes.size()==2,"both bow panes have upper framing")
	for i in mini(headers.size(),panes.size()):
		var header:=headers[i] as MeshInstance3D
		var pane:=panes[i] as MeshInstance3D
		_check(header.basis.is_equal_approx(pane.basis) and Vector2(header.position.x,header.position.z).is_equal_approx(Vector2(pane.position.x,pane.position.z)),"bow header aligned with actual glass")
		_check(header.mesh.get_faces().size()==30,"bow header uses five faces, open only at shared miter")
		_check(header.get_aabb().size.z>=pane.get_aabb().size.z-.001,"header spans complete pane")
		var opposite_name:="PortPortalTransomHeader" if header.position.x<91.0 else "PortalReturnHeader"
		var return_header:=arrival.get_node(opposite_name) as MeshInstance3D
		_check(return_header.mesh.get_faces().size()==30,"return header uses five faces, open only at shared miter")
		var shared_vertices:Dictionary={}
		for corner_vertex:Vector3 in header.mesh.get_faces():
			var shared_at:Vector3=header.transform*corner_vertex
			for return_vertex:Vector3 in return_header.mesh.get_faces():
				if shared_at.distance_to(return_header.transform*return_vertex)<.001:
					shared_vertices[Vector3i((shared_at*1000.0).round())]=true
		_check(shared_vertices.size()==4,"four identical miter vertices join the bow and return header")
		# The exposed header is wider than the glazing. Verify its actual
		# eight-point miter profile, not a larger enclosing box.
		for profile:MeshInstance3D in [header,return_header]:
			var family:String="BowWindowHeader" if profile==header else opposite_name
			var matching_solids:=0
			for solid:StaticBody3D in arrival.find_children(family+"Body*","StaticBody3D",false,false):
				if not solid.transform.is_equal_approx(profile.transform) or solid.get_child_count()!=1:
					continue
				var shape_node:=solid.get_child(0) as CollisionShape3D
				var convex:=shape_node.shape as ConvexPolygonShape3D
				if convex==null or convex.points.size()!=8 or shape_node.disabled or solid.collision_layer!=1:
					continue
				var vertices_match:=true
				for point:Vector3 in convex.points:
					var found:=false
					for vertex:Vector3 in profile.mesh.get_faces():
						if vertex.distance_to(point)<.001:
							found=true
							break
					vertices_match=vertices_match and found
				if vertices_match:
					matching_solids+=1
			_check(matching_solids==1,"header has one exact convex miter collider: "+family)
	var bow_frame_exclusions:Array[RID]=[]
	for family:String in ["BowWindowMullion","BowCornerMullion","PortalReturnMullion"]:
		_check_matching_frame_solids(arrival,family,4 if family=="BowWindowMullion" else 2)
		for body:StaticBody3D in arrival.find_children(family+"*","StaticBody3D",false,false):
			bow_frame_exclusions.append(body.get_rid())
	var glass_return:=arrival.get_node("PortalGlazingReturn") as MeshInstance3D
	for wing:MeshInstance3D in panes:
		if wing.position.x<91.0:
			var pane_bounds:=wing.transform*wing.get_aabb()
			_check(wing.mesh is BoxMesh and absf(pane_bounds.position.y-n.DECK_Y)<.001
				and absf(pane_bounds.end.y-17.85)<.001,"port wing uses the same deck and roof datums as its counterpart")
			var sill_body:=arrival.get_node("HubLowerGlazingSillBody") as StaticBody3D
			var pane_body:=arrival.get_node("HubGlazedWingBody") as StaticBody3D
			var unobscured:=bow_frame_exclusions.duplicate()
			unobscured.append(sill_body.get_rid())
			var width:=wing.get_aabb().size.z
			for fraction:float in [-.37,-.18,.17,.36]:
				var p:=Vector3(wing.position.x,n.DECK_Y+.002,wing.position.z)+wing.basis.z*width*fraction
				var cross:=wing.basis.x*.6
				_check(cast(p-cross,p+cross).get("collider")==sill_body
					and cast(p+cross,p-cross).get("collider")==sill_body,"no open seam beneath the port sill")
				_check(cast(p-cross,p+cross,unobscured).get("collider")==pane_body
					and cast(p+cross,p-cross,unobscured).get("collider")==pane_body,"the port glass itself reaches the floor on both faces")
			continue
		var seam_points:Dictionary={}
		for vertex:Vector3 in wing.mesh.get_faces():
			var at:Vector3=wing.transform*vertex
			for other:Vector3 in glass_return.mesh.get_faces():
				if at.distance_to(glass_return.transform*other)<.001:
					seam_points[Vector3i((at*1000.0).round())]=true
		_check(wing.mesh.get_faces().size()==30 and glass_return.mesh.get_faces().size()==30,"both glass spans omit their internal cap")
		_check(seam_points.size()==4,"four shared vertices form the exact full-height glazing seam")
		_check(wing.material_override==glass_return.material_override,"both fitted panes retain identical glass finish")
		for part:MeshInstance3D in [wing,glass_return]:
			var datum:Vector3=part.get_meta(&"glazing_datum_size",Vector3.ZERO)
			_check(absf(datum.x-.24)<.001 and absf(datum.y-6.85)<.001 and datum.z>0.0,"fitted glazing carries its nominal fitting envelope")
			var pane_bounds:=part.transform*part.get_aabb()
			_check(absf(pane_bounds.position.y-11.0)<.001 and absf(pane_bounds.end.y-17.85)<.001,"starboard glazing reaches the deck without moving the roof")
			_check(absf(part.get_aabb().size.x-datum.x)<.002 and absf(part.get_aabb().size.y-datum.y)<.002,"nominal thickness and height agree with the constructed mesh")
			var cross:=part.basis.x*.8
			for altitude:float in [12.6,14.5,16.8]:
				for fraction:float in [-.35,0.0,.35]:
					var point:=Vector3(part.position.x,altitude,part.position.z)+part.basis.z*datum.z*fraction
					var contact:=cast(point-cross,point+cross,bow_frame_exclusions)
					_check(not contact.is_empty() and String(contact.collider.name).begins_with("HubGlazedWing" if part==wing else "PortalGlazingReturn"),"fitted pane retains physical obstruction")
					var reverse:=cast(point+cross,point-cross,bow_frame_exclusions)
					_check(not reverse.is_empty() and reverse.get("collider")==contact.get("collider"),"fitted pane remains solid in both directions")
					if not contact.is_empty() and not reverse.is_empty():
						_check(absf((Vector3(reverse.position)-Vector3(contact.position)).length()-.24)<.002,"fitted glazing keeps original thickness")
	var bow_sills:=arrival.find_children("HubLowerGlazingSill*","MeshInstance3D",false,false)
	_check(bow_sills.size()==2,"both bow sill runs retained")
	var return_sill:=arrival.get_node("PortalGlazingReturnSill") as MeshInstance3D
	for sill:MeshInstance3D in bow_sills:
		if sill.position.x<91.0:
			var sill_bounds:=sill.transform*sill.get_aabb()
			_check(sill.mesh is BoxMesh and sill_bounds.position.y<n.DECK_Y
				and absf(sill_bounds.end.y-11.735)<.001,"port sill sits in the deck without changing its visible top")
			continue
		_check(sill.mesh.get_faces().size()==30 and return_sill.mesh.get_faces().size()==30,"sill sections omit the shared internal cap")
		var joint_vertices:Dictionary={}
		for vtx:Vector3 in sill.mesh.get_faces():
			var at:Vector3=sill.transform*vtx
			for other:Vector3 in return_sill.mesh.get_faces():
				if at.distance_to(return_sill.transform*other)<.001:
					joint_vertices[Vector3i((at*1000.0).round())]=true
		_check(joint_vertices.size()==4,"starboard sill shares four exact miter vertices")
		for part:MeshInstance3D in [sill,return_sill]:
			var center:=part.position
			var outside:=part.basis.x*.55
			var hit:=cast(center+outside,center-outside)
			_check(not hit.is_empty() and String(hit.collider.name).begins_with("HubLowerGlazingSill" if part==sill else "PortalGlazingReturnSill"),"fitted sill retains physical lateral obstruction")
	var corner_profiles:=arrival.find_children("BowCornerMullion*","MeshInstance3D",false,false)
	_check(corner_profiles.size()==2,"single common corner profile on each bow glazing wing")
	for side:float in [-1.0,1.0]:
		var shoulder:PackedVector3Array=n._bow_shoulder_profile(side)
		var endpoint:Vector3=shoulder[0].lerp(shoulder[1],n.BOW_GLAZING_FAR_T)
		var forward:Vector3=(shoulder[1]-shoulder[0]).normalized()
		var toward_pillar:Vector3=(Vector3(91.0+side*7.2,17.60,89.0)-endpoint).normalized()
		var expected_axis:Vector3=(forward+toward_pillar).normalized()
		var matching:=0
		for profile:MeshInstance3D in corner_profiles:
			if Vector2(profile.position.x,profile.position.z).distance_to(Vector2(endpoint.x,endpoint.z))<.001:
				matching+=1
				_check(profile.basis.z.dot(expected_axis)>.999,"corner frame follows both pane directions")
				_check(is_equal_approx((profile.mesh as BoxMesh).size.y,17.52-11.735),"corner frame fits between glazing head and sill")
		_check(matching==1,"exactly one frame at each glass bend")
	var bow_frame_profiles:Array[Node]=[]
	for family:String in ["BowWindowMullion","BowCornerMullion","PortalReturnMullion"]:
		bow_frame_profiles.append_array(arrival.find_children(family+"*","MeshInstance3D",false,false))
	_check(bow_frame_profiles.size()==8,"all eight bow window profiles retained")
	for bow_frame:MeshInstance3D in bow_frame_profiles:
		_check(absf(bow_frame.position.y+bow_frame.get_aabb().position.y-11.735)<.001
			and absf(bow_frame.position.y+bow_frame.get_aabb().end.y-17.52)<.001,"bow mullion fits exactly between its rails")
	var transom:=arrival.get_node("PortPortalTransom") as MeshInstance3D
	var transom_body:=arrival.get_node("PortPortalTransomBody") as StaticBody3D
	var transom_center:=transom.position
	var side_offset:=transom.basis.x*.7
	_check(transom_body.transform.is_equal_approx(transom.transform),"port transom has aligned physical geometry")
	_check(cast(transom_center-side_offset,transom_center+side_offset).get("collider")==transom_body,"port pillar and glazing connect above the passage")
	var lower:=Vector3(transom_center.x,14.0,transom_center.z)
	_check(cast(lower-side_offset,lower+side_offset).is_empty(),"port return preserves the walk-through at head height")
	var extension:=Vector3(transom_center.x,14.54,transom_center.z)
	var rail:=arrival.get_node("PortPortalTransomLowerRail") as MeshInstance3D
	_check_matching_frame_solids(arrival,"PortPortalTransomLowerRail",1)
	var rail_hit:=cast(rail.position+rail.basis.x*.5,rail.position+rail.basis.x*.13)
	_check(not rail_hit.is_empty() and String(rail_hit.collider.name).begins_with("PortPortalTransomLowerRail"),"exposed lower rail matches its visible width")
	_check(cast(extension-side_offset,extension+side_offset).get("collider")==transom_body,"marked pane now occupies the old open band above the walk-through")
	_check(absf((transom.position.y+transom.get_aabb().end.y)-17.85)<.001 and absf(rail.position.y-14.30)<.001,
		"only the lower pane edge and fitted rail move; the upper roof joint stays fixed")
	# The reported camera line crosses the first quarter of the port return.
	# That edge must reach the deck without taking away the central passage.
	var lower_pane := arrival.get_node_or_null("PortPortalTransomFloorPane") as MeshInstance3D
	var lower_body := arrival.get_node_or_null("PortPortalTransomFloorPaneBody") as StaticBody3D
	var report_eye := Vector3(74.81,12.65,86.1774)
	var report_forward := Vector3(sin(deg_to_rad(142.6)),0.0,cos(deg_to_rad(142.6)))
	var marked_hit := cast(report_eye,report_eye+report_forward*5.0)
	_check(lower_body!=null and marked_hit.get("collider")==lower_body,
		"marked v721 view crosses the full-height port return infill")
	if lower_pane!=null and lower_body!=null:
		_check(lower_pane.transform.is_equal_approx(lower_body.transform)
			and absf(lower_pane.position.y+lower_pane.get_aabb().position.y-n.DECK_Y)<.001
			and absf(lower_pane.position.y+lower_pane.get_aabb().end.y-14.30)<.001,
			"new glass and collision span exactly from deck to the old transom")
		for y:float in [11.06,12.3,14.17]:
			var at:=Vector3(lower_pane.position.x,y,lower_pane.position.z)
			_check(cast(at-side_offset,at+side_offset).get("collider")==lower_body,
				"port return infill remains solid down to the deck")
		for shift:float in [0.0,1.2,2.4]:
			var at:=lower+transom.basis.z*shift
			_check(cast(at-side_offset,at+side_offset).is_empty(),
				"quarters walk-through stays clear beside the fitted pane")
	var museum:=n.get_node("StarboardPanoramicMuseum")
	_check(museum.has_node("MuseumEndHeader") and museum.find_children("MuseumEndWindowMullion*","MeshInstance3D",false,false).size()==5,"museum end glass has continuous header and five profiles")
	# The solid crown now covers the upper glazing. Verify its exposed
	# profile first; then exclude only that profile to retain the original
	# independent check that the underlying glazing reaches the roof.
	var crown_exclusions: Array[RID] = []
	_check_matching_frame_solids(museum,"MuseumCrownRail",2)
	for crown:StaticBody3D in museum.find_children("MuseumCrownRail*","StaticBody3D",false,false):
		crown_exclusions.append(crown.get_rid())
	for at:Vector3 in [Vector3(72,21.73,-15),Vector3(72,21.73,15),Vector3(110,21.73,-15),Vector3(72,21.73,0)]:
		if not is_zero_approx(at.z):
			var crown_left:=cast(at-Vector3.RIGHT*.75,at-Vector3.RIGHT*.15)
			var crown_right:=cast(at+Vector3.RIGHT*.75,at+Vector3.RIGHT*.15)
			_check(not crown_left.is_empty() and not crown_right.is_empty() and String(crown_left.collider.name).begins_with("MuseumCrownRail") and String(crown_right.collider.name).begins_with("MuseumCrownRail"),"exposed crown is solid both ways: "+str(at))
		var left_hit:=cast(at-Vector3.RIGHT*.75,at+Vector3.RIGHT*.75,crown_exclusions)
		var right_hit:=cast(at+Vector3.RIGHT*.75,at-Vector3.RIGHT*.75,crown_exclusions)
		var prefix: String="MuseumBridgeTransom" if is_zero_approx(at.z) else "MuseumGalleryGlass"
		_check(not left_hit.is_empty() and not right_hit.is_empty() and String(left_hit.collider.name).begins_with(prefix) and String(right_hit.collider.name).begins_with(prefix),"underlying museum roof seam sealed both ways: "+str(at))
	# Verify both rear glazing corner joints by measuring the actual
	# meshes rather than the nominal museum footprint. Keep the original
	# end posts and test solid glass just inward and forward of each one.
	var rear_pane:=museum.get_node("MuseumEndGlass") as MeshInstance3D
	var rear_bounds:=rear_pane.transform*rear_pane.get_aabb()
	var joined_corners:=0
	for side_pane:MeshInstance3D in museum.find_children("MuseumGalleryGlass*","MeshInstance3D",false,false):
		var side_bounds:=side_pane.transform*side_pane.get_aabb()
		if side_bounds.position.z>-80.0:
			continue
		var is_left:=side_pane.position.x<91.0
		var side_edge:float=side_bounds.end.x if is_left else side_bounds.position.x
		var rear_edge:float=rear_bounds.position.x if is_left else rear_bounds.end.x
		_check(absf(side_edge-rear_edge)<.001 and absf(side_bounds.position.z-rear_bounds.position.z)<.001,"rear glazing corners meet exactly without intersecting panes")
		for y:float in [12.6,16.4,20.5]:
			var on_side:=Vector3(side_pane.position.x,y,-81.3)
			var on_rear:=Vector3(rear_edge+(.65 if is_left else -.65),y,-82.0)
			var side_hit:=cast(on_side-Vector3.RIGHT*.65,on_side+Vector3.RIGHT*.65)
			var rear_hit:=cast(on_rear-Vector3.BACK*.65,on_rear+Vector3.BACK*.65)
			_check(not side_hit.is_empty() and String(side_hit.collider.name).begins_with("MuseumGalleryGlass"),"side glass remains solid next to the rear corner")
			_check(not rear_hit.is_empty() and String(rear_hit.collider.name).begins_with("MuseumEndGlass"),"rear glass remains solid next to the side pane")
		joined_corners+=1
	_check(joined_corners==2,"both rear corner joins were checked")
	var end_at:=Vector3(91,11.10,-82)
	var end_body:=museum.get_node("MuseumEndGlassBody")
	var sill_body:=museum.get_node("MuseumEndSillBody") as StaticBody3D
	var sill_exclusion:Array[RID]=[sill_body.get_rid()]
	_check(cast(end_at-Vector3.BACK*.7,end_at+Vector3.BACK*.7).get("collider")==sill_body and cast(end_at+Vector3.BACK*.7,end_at-Vector3.BACK*.7).get("collider")==sill_body,"rear sill has its full exposed collision width")
	_check(cast(end_at-Vector3.BACK*.7,end_at+Vector3.BACK*.7,sill_exclusion).get("collider")==end_body and cast(end_at+Vector3.BACK*.7,end_at-Vector3.BACK*.7,sill_exclusion).get("collider")==end_body,"rear glass still reaches deck behind sill")
	_check(cast(Vector3(71,12.5,0),Vector3(73,12.5,0)).is_empty(),"higher transom preserves bridge entrance clearance")
	_trace(Vector3(91,11.,96),Vector3(91,11.,73),24,"portal directly to hub")
	_trace(Vector3(91,11.,67),Vector3(91,11.,-77),45,"one continuous museum gallery")
	var museum_ribs:=museum.find_children("MuseumRoofCrossbeam*","MeshInstance3D",false,false)
	_check(museum_ribs.size()==6,"six structural gallery crossbeams")
	var museum_cover:=museum.get_node("ContinuousMuseumRoof") as MeshInstance3D
	var soffit_y:=museum_cover.position.y+museum_cover.get_aabb().position.y
	for gallery_rib:MeshInstance3D in museum_ribs:
		_check(absf(gallery_rib.position.y+gallery_rib.get_aabb().end.y-soffit_y)<.001
			and absf(gallery_rib.position.y+gallery_rib.get_aabb().position.y-21.14)<.001,"museum beam touches roof without lowering its underside")
		var rib_witness:=Vector3(91,soffit_y-.05,gallery_rib.position.z)
		var rib_contact:=cast(rib_witness-Vector3.BACK*.5,rib_witness+Vector3.BACK*.5)
		_check(not rib_contact.is_empty() and String(rib_contact.collider.name).begins_with("MuseumRoofCrossbeam"),"former upper beam gap now has matching collision")
	# Rear rails meet the inside faces of both side rails, without a
	# duplicate horizontal surface or a sliver of open space at the seam.
	for pair:Array in [["MuseumEndSill","MuseumBaseRail",.44],["MuseumEndHeader","MuseumCrownRail",.42]]:
		var cross_rail:=museum.get_node(pair[0]) as MeshInstance3D
		var cross_bounds:=AABB(cross_rail.position+cross_rail.get_aabb().position,cross_rail.get_aabb().size)
		var corner_count:=0
		for side_rail:MeshInstance3D in museum.find_children(String(pair[1])+"*","MeshInstance3D",false,false):
			var side_bounds:=AABB(side_rail.position+side_rail.get_aabb().position,side_rail.get_aabb().size)
			if side_bounds.position.z>cross_bounds.position.z or side_bounds.end.z<cross_bounds.end.z:
				continue
			corner_count+=1
			var gap:float=absf(cross_bounds.position.x-side_bounds.end.x) if side_rail.position.x<91.0 else absf(cross_bounds.end.x-side_bounds.position.x)
			_check(gap<.001,"rear trim is fitted flush to side rail")
			_check(absf(cross_bounds.position.y-side_bounds.position.y)<.001 and absf(cross_bounds.end.y-side_bounds.end.y)<.001,"rear and side rail faces align vertically")
			_check(cross_bounds.intersection(side_bounds).size.x<.001,"corner has no coplanar overlapping rail footprint")
			_check(absf(side_bounds.size.x-float(pair[2]))<.001,"existing longitudinal rail width is retained")
		_check(corner_count==2,"both rear corners are covered by fitted rail joints")
		_check_matching_frame_solids(museum,String(pair[0]),1)
	var gallery_frames:=museum.find_children("MuseumGlazingMullion*","MeshInstance3D",false,false)+museum.find_children("MuseumEndWindowMullion*","MeshInstance3D",false,false)
	_check(gallery_frames.size()==28,"all twenty-eight gallery window profiles retained")
	_check_matching_frame_solids(museum,"MuseumGlazingMullion",23)
	_check_matching_frame_solids(museum,"MuseumEndWindowMullion",5)
	# The thicker frame extends beyond the glass. Probe only this
	# exposed profile so the neighboring pane cannot satisfy the test.
	for at:Vector3 in [Vector3(72,16,-20),Vector3(110,16,-20)]:
		var exposed:=cast(at+Vector3.RIGHT*.30,at+Vector3.RIGHT*.14)
		_check(not exposed.is_empty() and String(exposed.collider.name).begins_with("MuseumGlazingMullion"),"exposed window profile has collision")
	var framed_return:=n.get_node("CoveredMuseumAtriumWalk")
	for return_side:String in ["Inboard","Outboard"]:
		_check_matching_frame_solids(framed_return,return_side+"WindowMullion",3)
		var return_body:=framed_return.get_node_or_null(return_side+"DiagonalReturnBody") as StaticBody3D
		_check(return_body!=null and return_body.get_child_count()==1,"one physical owner for the angled return")
	for gallery_frame:MeshInstance3D in gallery_frames:
		_check(absf(gallery_frame.position.y+gallery_frame.get_aabb().position.y-12.04)<.001
			and absf(gallery_frame.position.y+gallery_frame.get_aabb().end.y-21.405)<.001,"museum profile fits exactly between sill and crown")
		if is_equal_approx(gallery_frame.position.z,-82.0) and absf(gallery_frame.position.x-91.0)>18.9:
			_check(absf(gallery_frame.basis.x.x-sqrt(.5))<.001,"rear corner mullion is bisected")
	_check(museum.find_children("MuseumRoofKneeBrace*","StaticBody3D",false,false).size()==12,"twelve roof braces have collision")
	_check_matching_frame_solids(museum,"MuseumRoofServiceRail",12)
	for service_rail:MeshInstance3D in museum.find_children("MuseumRoofServiceRail*","MeshInstance3D",false,false):
		var at:=service_rail.global_position
		var contact:=cast(at-Vector3.UP*.20,at-Vector3.UP*.04)
		_check(not contact.is_empty() and String(contact.collider.name).begins_with("MuseumRoofServiceRail"),"exposed underside of roof service rail is solid")
	_check(museum.find_children("MuseumLongitudinalRoofStringer*","StaticBody3D",false,false).size()==2,"longitudinal structural rails have collision")
	_check(cast(Vector3(91,20.7,-40),Vector3(91,21.5,-40)).get("collider") is StaticBody3D,"gallery crossbeam physically supports the roof")
	_check_matching_frame_solids(museum,"MuseumPendantWarmth",9)
	_check_matching_frame_solids(museum,"MuseumCrossbeamDiffuser",6)
	# Sample the exposed lens below a housing between structural ribs,
	# and the diffuser below the crossbeam that carries it.
	var pendant_contact:=cast(Vector3(101,21.40,-55),Vector3(101,21.59,-55))
	_check(not pendant_contact.is_empty() and String(pendant_contact.collider.name).begins_with("MuseumPendantWarmth"),"pendant lens has a solid exposed underside")
	var diffuser_contact:=cast(Vector3(91,20.95,-40),Vector3(91,21.09,-40))
	_check(not diffuser_contact.is_empty() and String(diffuser_contact.collider.name).begins_with("MuseumCrossbeamDiffuser"),"crossbeam diffuser has a solid exposed underside")
	var utility_display:=museum.get_node_or_null("FieldUtilityExhibit")
	_check(utility_display!=null,"dedicated field equipment display exists")
	if utility_display!=null:
		for exhibit:String in ["FlashlightExhibit","OpticsExhibit","RadioExhibit"]:
			_check(utility_display.has_node(exhibit+"/UtilityCaption"),"named utility exhibit: "+exhibit)
			var caption := utility_display.get_node_or_null(exhibit+"/UtilityCaption") as Label3D
			if caption!=null:
				var fit := preload("res://scripts/physical_sign_fit.gd")
				var extent := fit.dimensions(caption)
				_check(caption.has_meta(&"sign_safe_area") and extent.x<=1.401 and extent.y<=.221,"utility caption fits its own plinth: "+exhibit)
		var flashlight:=utility_display.get_node("FlashlightExhibit")
		var optics:=utility_display.get_node_or_null("OpticsExhibit/BinocularSpecimen")
		_check(optics!=null,"museum contains restored round binocular specimen")
		if optics!=null:
			for suffix:String in ["Left","Right"]:
				var tube:=optics.get_node("OpticsTube"+suffix) as MeshInstance3D
				var ring:=optics.get_node("OpticsObjectiveRim"+suffix) as MeshInstance3D
				var glass:=optics.get_node("OpticsFrontGlass"+suffix) as MeshInstance3D
				var coat:=tube.material_override as StandardMaterial3D
				_check(tube.mesh is CylinderMesh and ring.mesh is ArrayMesh and glass.mesh is CylinderMesh,"round tube and lens use the fitted hollow objective rim")
				var aperture:=INF
				for vertex:Vector3 in ring.mesh.get_faces():
					aperture=minf(aperture,Vector2(vertex.x,vertex.z).length())
				var ring_bounds:=ring.transform*ring.get_aabb()
				var glass_bounds:=glass.transform*glass.get_aabb()
				_check(absf(aperture-.152)<.001 and glass_bounds.position.x>ring_bounds.position.x and glass_bounds.end.x<ring_bounds.end.x,"objective aperture stays open and lens recessed: "+suffix)
				_check(coat.metallic>.80 and coat.roughness<.30 and coat.albedo_color.r>coat.albedo_color.g and coat.albedo_color.g>coat.albedo_color.b,"warm polished copper casing")
			var lowered:=preload("res://scripts/field_binoculars.gd").lowered_model()
			_check(lowered.get_node("BinocularSpecimen/OpticsTubeLeft").mesh==optics.get_node("OpticsTubeLeft").mesh,"lowered prop and exhibit share the same round mesh")
			lowered.free()
		var radio:=utility_display.get_node("RadioExhibit")
		_check(flashlight.find_children("FlashlightGripRing*","MeshInstance3D",false,false).size()==8 and flashlight.get_node("FlashlightHead").mesh is CylinderMesh,"flashlight has sculpted cylindrical head and grip")
		_check(radio.find_children("RadioSpeakerSlot*","MeshInstance3D",false,false).size()==7 and radio.find_children("RadioDial*","MeshInstance3D",false,false).size()==2,"radio has separate speaker slots and dials")
		# The raised presentation plinth now has physical collision. Probe
		# the exposed front shelf margin outside its footprint.
		for i in 3:
			var furniture:=utility_display.get_node("StationFurniture%d"%i)
			_check(furniture.has_node("UtilityBackboardBody"),"equipment station retains a solid backboard")
			var shelf:=furniture.get_node("UtilityShelf") as MeshInstance3D
			var bounds:=shelf.get_aabb()
			var sample:=shelf.to_global(Vector3(bounds.position.x+.20,bounds.end.y,0))
			var shelf_hit:=cast(sample+Vector3.UP*.12,sample-Vector3.UP*.06)
			_check(shelf_hit.get("collider")==furniture.get_node("UtilityShelfBody") and absf((shelf_hit.get("position",Vector3.ZERO) as Vector3).y-sample.y)<.003,"utility station shelf has matching physical collision")
	_trace(Vector3(98,11,-79),Vector3(98,11,34),125,"all three utility stations keep the longitudinal gallery aisle clear")
	# The former entry partitions must not force both wings through
	# a narrow center doorway. The outside returns and their roofs
	# must still form a physical envelope in both directions.
	for x:float in [79.0,103.0]:
		_trace(Vector3(x,11,40),Vector3(x,11,32),12,"open atrium-gallery wing")
	# Include the former side partitions and the upper volume; neither
	# should transition to outdoor lighting while still under the roof.
	for z:float in [36.0,41.0,47.0,52.0]:
		for x:float in [73.0,79.0,91.0,103.0,109.0]:
			_check(n.layout_zone(n.to_global(Vector3(x,12.5,z)))==&"hub","continuous indoor side-wing lighting zone")
	for x:float in [79.0,91.0,103.0]:
		_check(n.layout_zone(n.to_global(Vector3(x,19.0,41.0)))==&"hub","upper enclosed gallery volume stays indoors")
	_check(n.layout_zone(n.to_global(Vector3(91.0,24.0,41.0)))==&"outside","sky above gallery remains outdoors")
	var gallery_link:=n.get_node("CoveredMuseumAtriumWalk")
	_check_roof_slab(gallery_link,"GalleryWalkCanopy","GalleryWalkCanopySoffit")
	var gallery_center:=gallery_link.get_node("GalleryWalkCanopy") as MeshInstance3D
	var center_vertices:=gallery_center.mesh.get_faces()
	var canopy_join_z:float=n._bow_shoulder_profile(1.0)[0].lerp(n._bow_shoulder_profile(1.0)[1],n.BOW_GLAZING_NEAR_T+.06/37.0).z
	for canopy_side:float in [-1.0,1.0]:
		var label_:String="GalleryWalkCanopyReturn" if canopy_side>0.0 else "GalleryWalkInboardCanopyReturn"
		var side_roof:=gallery_link.get_node(label_) as MeshInstance3D
		var side_vertices:=side_roof.mesh.get_faces()
		var seam_x:=91.0+canopy_side*19.1
		for seam_point:Vector3 in [Vector3(seam_x,22.20,35.80),Vector3(seam_x,17.85,canopy_join_z)]:
			# Mesh packing and arithmetic can differ by a float32 ULP.
			# Check both independently against the authored point, then
			# directly compare the nearest vertices across the joint.
			var center_nearest:=Vector3.INF
			var side_nearest:=Vector3.INF
			for vertex:Vector3 in center_vertices:
				if vertex.distance_squared_to(seam_point)<center_nearest.distance_squared_to(seam_point):
					center_nearest=vertex
			for vertex:Vector3 in side_vertices:
				if vertex.distance_squared_to(seam_point)<side_nearest.distance_squared_to(seam_point):
					side_nearest=vertex
			_check(center_nearest.distance_to(seam_point)<.0001 and side_nearest.distance_to(seam_point)<.0001 and center_nearest.distance_to(side_nearest)<.0001,"center and return share seam endpoint within 0.1mm: "+label_+" center="+str(center_nearest)+" return="+str(side_nearest))
		_check(side_roof.material_override==gallery_center.material_override,"roof finish is continuous across shared seam")
		for probe_z:float in [40.5,45.5,50.5]:
			var expected_y:=lerpf(22.20,17.85,(probe_z-35.80)/(canopy_join_z-35.80))
			for across_seam:float in [-.07,.07]:
				var witness:=Vector3(seam_x+across_seam,expected_y,probe_z)
				var surface_hit:=cast(witness+Vector3.UP*.3,witness-Vector3.UP*.12)
				_check(not surface_hit.is_empty() and absf((surface_hit.get("position",Vector3.ZERO) as Vector3).y-expected_y)<.002,"matching roof plane at each side of joint")
	_check_roof_slab(gallery_link,"GalleryWalkCanopyReturn","GalleryWalkCanopyReturnSoffit")
	_check_roof_slab(gallery_link,"GalleryWalkInboardCanopyReturn","GalleryWalkInboardCanopyReturnSoffit")
	for side:float in [-1.0,1.0]:
		var side_name:="Outboard" if side>0.0 else "Inboard"
		var exterior:=Vector3(91.0+side*25.0,14.0,45.0)
		var interior:=Vector3(91.0+side*14.0,14.0,45.0)
		var wall:=gallery_link.get_node(side_name+"DiagonalReturnBody")
		var frame_exclusions:Array[RID]=[]
		for frame_body:StaticBody3D in gallery_link.find_children(side_name+"WindowMullion*","StaticBody3D",false,false):
			frame_exclusions.append(frame_body.get_rid())
		_check(cast(exterior,interior,frame_exclusions).get("collider")==wall,side_name+" diagonal seals exterior behind the solid profiles")
		_check(cast(interior,exterior,frame_exclusions).get("collider")==wall,side_name+" glazing blocks passage in reverse")
		var roof_name:="GalleryWalkCanopyReturnBody" if side>0.0 else "GalleryWalkInboardCanopyReturnBody"
		var roof_at:=Vector3(91.0+side*20.4,16.5,49.5)
		_check(cast(roof_at,roof_at+Vector3.UP*6.0).get("collider")==gallery_link.get_node(roof_name),side_name+" widened roof closes daylight gap")

	var port_elevation:=n.get_node("ContinuousPortRoofAndGlazedTrainingElevation")
	var port_glass:=port_elevation.get_node("IntegratedOutboardTrainingGlass") as MeshInstance3D
	_check(absf(port_glass.position.z+5.5)<.001,"straight glazing remains centered on its original roof span")
	var port_sections:Array[String]=["PortSternInner","PortSternOuter","IntegratedOutboard","PortBow"]
	# Each pair must share all four cross-section corners at the
	# three bend points. Convex solids must match the authored skins.
	for finish_label:String in ["Glass","Brow","Sill"]:
		var previous_vertices:=PackedVector3Array()
		for segment:int in port_sections.size():
			var part_name:=port_sections[segment]+finish_label
			if part_name=="IntegratedOutboardGlass":
				part_name="IntegratedOutboardTrainingGlass"
			var section_mesh:=port_elevation.get_node(part_name) as MeshInstance3D
			var section_body:=port_elevation.get_node(part_name+"Body") as StaticBody3D
			var section_shape:ConvexPolygonShape3D=(section_body.get_child(0) as CollisionShape3D).shape
			_check(section_body.transform.is_equal_approx(section_mesh.transform) and section_shape.points.size()==8,"mitered section has matching eight-point convex collision: "+part_name)
			var vertices:=PackedVector3Array()
			for corner:Vector3 in section_shape.points:
				vertices.append(section_mesh.transform*corner)
				var on_skin:=false
				for visible:Vector3 in section_mesh.mesh.get_faces():
					if visible.distance_to(corner)<.0001:
						on_skin=true
						break
				_check(on_skin,"solid corner lies on visible section: "+part_name)
			if segment>0:
				var matching:=0
				for corner:Vector3 in vertices:
					for earlier:Vector3 in previous_vertices:
						if corner.distance_to(earlier)<.0001:
							matching+=1
							break
				_check(matching==4,"four shared miter vertices without protruding trim: "+part_name)
			previous_vertices=vertices
	_check(cast(Vector3(-115.8,14.0,-86.5),Vector3(-114.3,14.0,-86.5)).get("collider")==port_elevation.get_node("IntegratedOutboardTrainingGlassBody"),"formerly unglazed stern edge is now solid")
	# Every perimeter section must seal the roof and deck, including the
	# formerly non-solid narrow strip above the glass.
	for prefix:String in ["IntegratedOutboard","PortBow","PortSternOuter","PortSternInner"]:
		var upper_frame:=port_elevation.get_node(prefix+"Brow") as MeshInstance3D
		var lower_frame:=port_elevation.get_node(prefix+"Sill") as MeshInstance3D
		_check(upper_frame.position.y+upper_frame.get_aabb().end.y>=n.PORT_ROOF_Y-.001,"brow overlaps roof: "+prefix)
		_check(lower_frame.position.y+lower_frame.get_aabb().position.y<=n.DECK_Y+.001,"sill overlaps deck: "+prefix)
		for section:String in ["Brow","Sill"]:
			var trim:=port_elevation.get_node(prefix+section) as MeshInstance3D
			var witness:=trim.position
			witness.y=18.68 if section=="Brow" else 11.15
			var reach:=trim.basis.x*.8
			var hit:=cast(witness-reach,witness+reach)
			var reverse_hit:=cast(witness+reach,witness-reach)
			var expected:=port_elevation.get_node(prefix+section+"Body")
			_check(hit.get("collider")==expected and reverse_hit.get("collider")==expected,"sealed trim is solid in both directions: "+prefix+section)
	# Test each new chamfer independently of the straight glass.
	for label:String in ["Bow","SternOuter","SternInner"]:
		var pane:=port_elevation.get_node("Port"+label+"Glass") as MeshInstance3D
		var pane_body:=port_elevation.get_node("Port"+label+"GlassBody") as StaticBody3D
		var brow:=port_elevation.get_node("Port"+label+"Brow") as MeshInstance3D
		var sill:=port_elevation.get_node("Port"+label+"Sill") as MeshInstance3D
		var center:=pane.position
		var offset:=pane.basis.x*.8
		# Both stern spans have an even subdivision count, so their exact
		# midpoint is occupied by a physical mullion. Verify that post and
		# then sample an unobstructed portion of the underlying glass.
		if label.begins_with("Stern"):
			var post_a:=cast(center-offset,center+offset)
			var post_b:=cast(center+offset,center-offset)
			var post:Variant=post_a.get("collider")
			_check(post!=null and post==post_b.get("collider") and String(post.name).begins_with("Port"+label+"Mullion"),"central stern mullion is solid in both directions: "+label)
		var witness:=center+pane.basis.z*1.0 if label.begins_with("Stern") else center
		_check(cast(witness-offset,witness+offset).get("collider")==pane_body and cast(witness+offset,witness-offset).get("collider")==pane_body,"solid glass return in both directions: "+label)
		_check(pane_body.basis.is_equal_approx(pane.basis) and pane_body.position.is_equal_approx(center),"return collision matches visual orientation: "+label)
		_check(brow.basis.is_equal_approx(pane.basis) and sill.basis.is_equal_approx(pane.basis),"return trim follows glass angle: "+label)
		_check(brow.position.distance_to(Vector3(pane.position.x,brow.position.y,pane.position.z))<.001 and sill.position.distance_to(Vector3(pane.position.x,sill.position.y,pane.position.z))<.001,"return trim shares pane centerline: "+label)
		_check(port_elevation.find_children("Port"+label+"Mullion*","MeshInstance3D",false,false).size()>0,"visible framing on "+label)
	var elevation_posts:Array[Node]=[]
	for family:String in ["PortSternInnerMullion","PortSternOuterMullion","TrainingElevationMullion","PortBowMullion"]:
		elevation_posts.append_array(port_elevation.find_children(family+"*","MeshInstance3D",false,false))
	var seen_post_centers:Dictionary={}
	for elevation_post:MeshInstance3D in elevation_posts:
		var post_key:=Vector2(elevation_post.position.x,elevation_post.position.z).snapped(Vector2.ONE*.001)
		_check(not seen_post_centers.has(post_key),"one fitted mullion per glazing position: "+str(post_key))
		seen_post_centers[post_key]=true
		_check(absf(elevation_post.position.y+elevation_post.get_aabb().position.y-n.PORT_GLAZING_SILL_TOP)<.001
			and absf(elevation_post.position.y+elevation_post.get_aabb().end.y-n.PORT_GLAZING_BROW_BOTTOM)<.001,
			"each mullion joins the exact frame opening without protruding")
	var elevation_corners:Array[Vector3]=[Vector3(-83,0,-108),Vector3(-110,0,-99),Vector3(-115,0,-88),Vector3(-115,0,77),Vector3(-104,0,94.8)]
	for corner_index:int in range(1,elevation_corners.size()-1):
		var corner:=elevation_corners[corner_index]
		var expected_axis:Vector3=((corner-elevation_corners[corner_index-1]).normalized()+(elevation_corners[corner_index+1]-corner).normalized()).normalized()
		var matches_corner:=0
		for elevation_post:MeshInstance3D in elevation_posts:
			if Vector2(elevation_post.position.x,elevation_post.position.z).distance_to(Vector2(corner.x,corner.z))<.001:
				matches_corner+=1
				_check(elevation_post.basis.z.dot(expected_axis)>.999,"corner profile follows the two glazing spans' bisector")
		_check(matches_corner==1,"exactly one visible post at the mitered corner")
	for at:Vector3 in [Vector3(-83,17.5,-102),Vector3(-92,17.5,-100),Vector3(-100,17.5,-98)]:
		_check(n.layout_zone(n.to_global(at))==&"port_deck","covered port stern retains indoor lighting above head height")
		_check(n.layout_zone(n.to_global(Vector3(at.x,20.5,at.z)))==&"outside","port roof remains outdoor above the structure")
	_check(not n._port_roof_contains(Vector3(-88,20.5,0)),"roof footprint excludes the lift shaft")
	var port_ties:=port_elevation.find_children("PortInboardRoofTie*","MeshInstance3D",false,false)
	var port_posts:=port_elevation.find_children("PortInboardRoofPost*","MeshInstance3D",false,false)
	_check(port_ties.size()==2 and port_posts.size()==13,"fifteen fitted members support the port roof's inner edge")
	_check(port_elevation.find_children("PortInboardRoofTie*","StaticBody3D",false,false).size()==2
		and port_elevation.find_children("PortInboardRoofPost*","StaticBody3D",false,false).size()==13,"all new structural members have collision")
	for roof_tie:MeshInstance3D in port_ties:
		_check(absf(roof_tie.position.y+roof_tie.get_aabb().end.y-(n.PORT_ROOF_Y-.24))<.001,"longitudinal tie seats flush against roof soffit")
		_check(absf(roof_tie.position.z)-roof_tie.get_aabb().size.z*.5>=7.99,"ties preserve the central bridge opening")
	for roof_post:MeshInstance3D in port_posts:
		_check(absf(roof_post.position.y+roof_post.get_aabb().position.y-n.DECK_Y)<.001
			and absf(roof_post.position.y+roof_post.get_aabb().end.y-(n.PORT_ROOF_Y-.24-.38))<.001,"post fits deck to tie without overlap")
		var post_hit:=cast(Vector3(-68.15,13.4,roof_post.position.z),Vector3(-67.65,13.4,roof_post.position.z))
		_check(not post_hit.is_empty() and String(post_hit.collider.name).begins_with("PortInboardRoofPost"),"post has matching physical surface")
		_check(cast(Vector3(-68.5,13.0,roof_post.position.z-.30),Vector3(-68.5,13.0,roof_post.position.z+.30)).is_empty(),"new support does not obstruct adjacent walking path")
	var approach_windows:=port_elevation.find_children("PortApproachWindow*","MeshInstance3D",false,false).filter(func(part:Node) -> bool: return not String(part.name).contains("Sill") and not String(part.name).contains("Header"))
	_check(approach_windows.size()==1,"short approach pane remains beside the marked bridge access")
	var approach_hit:=cast(Vector3(-69.0,14.0,-10.0),Vector3(-67.4,14.0,-10.0))
	_check(not approach_hit.is_empty() and String(approach_hit.collider.name).begins_with("PortApproachWindow"),"short approach pane has matching collision")
	_check_matching_frame_solids(port_elevation,"PortTrussGlazing",8)
	_check_matching_frame_solids(port_elevation,"PortTrussOpeningTrim",8)
	# Probe only the narrow projecting trim, independently of the sloped
	# support that passes through the original cutout.
	var truss_exclusions:Array[RID]=[]
	for support_body:StaticBody3D in n.find_children("ExternalRaceTruss*","StaticBody3D",true,false):
		truss_exclusions.append(support_body.get_rid())
	for frame:MeshInstance3D in port_elevation.find_children("PortTrussOpeningTrim*","MeshInstance3D",false,false):
		var at:=frame.global_position
		var contact:=cast(at+Vector3.RIGHT*.22,at+Vector3.RIGHT*.12,truss_exclusions)
		_check(not contact.is_empty() and String(contact.collider.name).begins_with("PortTrussOpeningTrim"),"trim lip is solid outside the pane thickness: "+String(frame.name))
	for truss_pane:MeshInstance3D in port_elevation.find_children("PortTrussGlazing*","MeshInstance3D",false,false):
		var probe:=PhysicsShapeQueryParameters3D.new()
		var fitted_box:=BoxShape3D.new()
		fitted_box.size=truss_pane.get_aabb().size-Vector3.ONE*.002
		probe.shape=fitted_box
		probe.transform=truss_pane.global_transform
		probe.collision_mask=1
		for overlap:Dictionary in root.world_3d.direct_space_state.intersect_shape(probe,64):
			_check(not String(overlap.collider.name).begins_with("ExternalRaceTruss"),"glass never intersects the sloped structural support")
	for station:float in [-18.0,18.0]:
		for sample_y:float in [12.0,16.5]:
			var pane_hit:=cast(Vector3(-68.1,sample_y,station),Vector3(-67.3,sample_y,station))
			_check(not pane_hit.is_empty() and String(pane_hit.collider.name).begins_with("PortTrussGlazing"),"fitted glazing closes the bay below and above the support")
		var truss_hit:=cast(Vector3(-70.5,14.0,station),Vector3(-66.6,14.0,station))
		_check(not truss_hit.is_empty() and String(truss_hit.collider.name).begins_with("ExternalRaceTruss"),"original support remains the sole solid at the center of its opening")
	_check(cast(Vector3(-69.0,13.0,-7.5),Vector3(-67.4,13.0,-7.5)).is_empty(),"window infill retains the central access slot")
	# Exposed sill/header edges are wider than the glass. Test the exact
	# thirty matching solids and the lip outside the actual pane thickness.
	for fixture:Array in [["PortApproachWindowSill",1],["PortApproachWindowHeader",1],["PortInboardGallerySill",12],["PortInboardGalleryHeader",12],["PortTrussBaySill",2],["PortTrussBayHeader",2]]:
		var family:String=fixture[0]
		_check_matching_frame_solids(port_elevation,family,int(fixture[1]))
		for frame:MeshInstance3D in port_elevation.find_children(family+"*","MeshInstance3D",false,false):
			var center:=frame.global_position
			var hit:=cast(center+Vector3.RIGHT*.24,center+Vector3.RIGHT*.12)
			_check(not hit.is_empty() and String(hit.collider.name).begins_with(family),"exposed gallery rail matches its visible edge: "+String(frame.name))
	# Additional sheltered gallery panes fit the existing posts, without
	# encroaching into the bridge access.
	_check_matching_frame_solids(port_elevation,"PortInboardGalleryPane",12)
	_check_matching_frame_solids(port_elevation,"PortGalleryTerminalPost",2)
	for terminal:MeshInstance3D in port_elevation.find_children("PortGalleryTerminalPost*","MeshInstance3D",false,false):
		var post_bounds:AABB=terminal.transform*terminal.mesh.get_aabb()
		var at_stern:bool=terminal.position.z<0.0
		var edge:float=post_bounds.position.z if at_stern else post_bounds.end.z
		_check(absf(edge-(-88.0 if at_stern else 77.0))<.001,"terminal post ends flush with the roof tie")
		_check(absf(post_bounds.position.y-n.DECK_Y)<.001 and absf(post_bounds.end.y-(n.PORT_ROOF_Y-.62))<.001,"terminal post spans the full glazing height")
		var joined:=false
		for pane:MeshInstance3D in port_elevation.find_children("PortInboardGalleryPane*","MeshInstance3D",false,false):
			var pane_bounds:AABB=pane.transform*pane.mesh.get_aabb()
			if absf((pane_bounds.position.z-post_bounds.end.z) if at_stern else (pane_bounds.end.z-post_bounds.position.z))<.001:
				joined=true
		_check(joined,"terminal post seats directly against its adjacent glass pane")
		var at:=Vector3(-67.65,14.0,terminal.position.z)
		var terminal_hit:=cast(at+Vector3.LEFT*.40,at+Vector3.RIGHT*.40)
		_check(not terminal_hit.is_empty() and String(terminal_hit.collider.name).begins_with("PortGalleryTerminalPost"),"terminal post is physically solid")
	var gallery_panes:=port_elevation.find_children("PortInboardGalleryPane*","MeshInstance3D",false,false)
	for gallery_pane:MeshInstance3D in gallery_panes:
		var pane_bounds:AABB=gallery_pane.transform*gallery_pane.mesh.get_aabb()
		_check(absf(pane_bounds.position.y-n.DECK_Y)<.001 and absf(pane_bounds.end.y-(n.PORT_ROOF_Y-.24-.38))<.001,"gallery pane fits between deck and existing tie")
		_check(pane_bounds.end.z<=-8.0 or pane_bounds.position.z>=8.0,"gallery pane stays outside central bridge opening")
		for height:float in [13.2,15.4,17.0]:
			var at:=Vector3(-67.65,height,gallery_pane.position.z)
			var hit:=cast(at+Vector3.LEFT*.40,at+Vector3.RIGHT*.40)
			_check(not hit.is_empty() and String(hit.collider.name).begins_with("PortInboardGalleryPane"),"physical pane covers new gallery bay "+str(at))
	for z:float in [-7.5,0.0,7.5]:
		_check(cast(Vector3(-68.1,13.0,z),Vector3(-67.4,13.0,z)).is_empty(),"new panes preserve bridge-side access")
	_check(cast(Vector3(-68.5,12.0,-72.0),Vector3(-68.5,12.0,72.0)).is_empty(),"new panes retain longitudinal walking strip")
	var shaft_roof_body:=port_elevation.get_node("PortFlushUpperDeckBody")
	# All three former strips outside the glass now have a continuous
	# roof section, using the same footprint for lighting and collision.
	for shaft_collar_probe:Vector3 in [Vector3(-92.70,n.PORT_ROOF_Y,0),Vector3(-86.5,n.PORT_ROOF_Y,-5.75),Vector3(-86.5,n.PORT_ROOF_Y,5.75)]:
		_check(n._port_roof_contains(shaft_collar_probe),"lift collar is part of the roof footprint: "+str(shaft_collar_probe))
		_check(cast(shaft_collar_probe+Vector3.UP*.35,shaft_collar_probe-Vector3.UP*.4).get("collider")==shaft_roof_body,"lift collar solid from above: "+str(shaft_collar_probe))
		_check(cast(shaft_collar_probe-Vector3.UP*.4,shaft_collar_probe+Vector3.UP*.35).get("collider")==shaft_roof_body,"lift collar solid from below: "+str(shaft_collar_probe))
	# Fill only the exposed strip in front of the fixed glass. The
	# moving car's furthest protrusion remains inside the true opening.
	var cab := n.get_node("PortGlassLift/LiftCar") as AnimatableBody3D
	var front_glass := n.get_node("PortGlassLift/LowerLiftFrontTransom") as MeshInstance3D
	var passenger_front := -INF
	for child in cab.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			passenger_front=maxf(passenger_front,cab.position.x+child.position.x+child.shape.size.x*.5)
	var collar_end:float=n.PORT_SHAFT_MAX_X
	_check(collar_end>passenger_front+.20 and absf(collar_end-(front_glass.position.x+front_glass.get_aabb().end.x))<.01,
		"front roof edge physically meets fixed glass and clears every cabin solid")
	for across:float in [-4.90,-3.2,0.0,3.2,4.90]:
		for along:float in [-83.96,-83.35,-82.1,-81.08]:
			var at:=Vector3(along,n.PORT_ROOF_Y,across)
			_check(n._port_roof_contains(at) and cast(at+Vector3.UP*.35,at-Vector3.UP*.4).get("collider")==shaft_roof_body
				and cast(at-Vector3.UP*.4,at+Vector3.UP*.35).get("collider")==shaft_roof_body,
				"front collar gives two-sided, correctly classified footing: "+str(at))
	# Probe the full cabin footprint through the roof plane, not just
	# the central point. The lift travels through this volume.
	for shaft_cabin_corner:Vector3 in [Vector3(-88,n.PORT_ROOF_Y,0),Vector3(-91.575,n.PORT_ROOF_Y,-3.85),Vector3(-91.575,n.PORT_ROOF_Y,3.85),Vector3(-84.425,n.PORT_ROOF_Y,-3.85),Vector3(-84.425,n.PORT_ROOF_Y,3.85)]:
		_check(not n._port_roof_contains(shaft_cabin_corner),"cabin remains outside roof footprint")
		_check(cast(shaft_cabin_corner+Vector3.UP*.35,shaft_cabin_corner-Vector3.UP*.4).is_empty(),"cabin clears roof plane")
	var bridge:=n.get_node("SkybridgeBelowTrack")
	var bridge_roof_mesh:=bridge.get_node("BridgeRoof") as MeshInstance3D
	var port_roof_mesh:=bridge.get_node("PortBridgeNeckRoof") as MeshInstance3D
	var museum_roof_mesh:=bridge.get_node("MuseumBridgeNeckRoof") as MeshInstance3D
	var roof_main_size:Vector3=(bridge_roof_mesh.mesh as BoxMesh).size
	var port_end:float=port_roof_mesh.position.x+(port_roof_mesh.mesh as BoxMesh).size.x*.5
	var museum_start:float=museum_roof_mesh.position.x-(museum_roof_mesh.mesh as BoxMesh).size.x*.5
	_check(absf(port_end-(bridge_roof_mesh.position.x-roof_main_size.x*.5))<.001 and absf(museum_start-(bridge_roof_mesh.position.x+roof_main_size.x*.5))<.001,"roof sections meet exactly without gaps or coplanar overlap")
	for roof_seam:float in [port_end,museum_start]:
		for seam_offset:float in [-.04,.04]:
			for across:float in [-3.4,0.0,3.4]:
				var at:=Vector3(roof_seam+seam_offset,n.DECK_Y+5.22,across)
				var roof_hit:=cast(at+Vector3.UP*.4,at-Vector3.UP*.4)
				_check(not roof_hit.is_empty() and absf((roof_hit.get("position",Vector3.ZERO) as Vector3).y-(n.DECK_Y+5.495))<.002,"roof seam retains a level solid top")
	for port_wall_name:String in ["PortBridgeNeckWallNorth","PortBridgeNeckWallSouth"]:
		var port_wall:=bridge.get_node(port_wall_name) as MeshInstance3D
		_check(absf(port_wall.position.x+(port_wall.mesh as BoxMesh).size.x*.5+65.9)<.001,"port return stops at the continuous glass end plane")
	for port_trim_node:Node in bridge.find_children("PortNeckLowerGlazingTrim*","MeshInstance3D",false,false):
		var port_trim:=port_trim_node as MeshInstance3D
		_check(absf(port_trim.position.x+port_trim.mesh.get_aabb().size.x*.5+65.9)<.001,"port shoe rail meets main trim without overlap")
	var shoe_exclusions: Array[RID] = []
	for part:String in ["BridgeLowerGlazingTrim","MuseumNeckLowerGlazingTrim","PortNeckLowerGlazingTrim","BridgeLowerDeckTrim"]:
		_check_matching_frame_solids(bridge,part,2)
		for solid:StaticBody3D in bridge.find_children(part+"*","StaticBody3D",false,false):
			shoe_exclusions.append(solid.get_rid())
	for side:float in [-1.0,1.0]:
		var fascia_sample:=Vector3(2.0,n.DECK_Y-.63,side*4.38)
		var fascia_hit:=cast(fascia_sample+Vector3.BACK*side*.3,fascia_sample+Vector3.BACK*side*.04)
		_check(not fascia_hit.is_empty() and String(fascia_hit.collider.name).begins_with("BridgeLowerDeckTrim"),"exposed lower fascia matches the physical deck edge")
	# Continuous glazed spans meet without coplanar overlap, and their
	# lower edges reach the deck behind the decorative shoe rails.
	var bridge_main:=bridge.find_children("ContinuousTurquoiseGlazing*","MeshInstance3D",false,false)
	var bridge_necks:=bridge.find_children("MuseumBridgeNeckGlass*","MeshInstance3D",false,false)
	_check(bridge_main.size()==2 and bridge_necks.size()==2,"two main and two neck glass spans")
	for main_pane:MeshInstance3D in bridge_main:
		var main_size:Vector3=(main_pane.mesh as BoxMesh).size
		for neck_pane:MeshInstance3D in bridge_necks:
			if is_equal_approx(main_pane.position.z,neck_pane.position.z):
				var neck_size:Vector3=(neck_pane.mesh as BoxMesh).size
				_check(absf(main_pane.position.x+main_size.x*.5-neck_pane.position.x+neck_size.x*.5)<.001,"main and neck glazing meet without overlapping")
	for side:float in [-1.0,1.0]:
		# Use x=2 instead of the central upright to isolate the shoe and pane.
		for x:float in [-66.46,2.0,69.0]:
			var seam:=Vector3(x,11.08,side*4.38)
			var shoe_a:=cast(seam-Vector3.BACK*.32,seam-Vector3.BACK*.105)
			var shoe_b:=cast(seam+Vector3.BACK*.32,seam+Vector3.BACK*.105)
			var shoe_name:String="PortNeckLowerGlazingTrim" if x<0.0 else ("MuseumNeckLowerGlazingTrim" if x>65.9 else "BridgeLowerGlazingTrim")
			_check(not shoe_a.is_empty() and not shoe_b.is_empty() and String(shoe_a.collider.name).begins_with(shoe_name) and String(shoe_b.collider.name).begins_with(shoe_name),"exposed shoe is solid on both faces: "+str(seam))
			var inward_hit:=cast(seam-Vector3.BACK*.32,seam+Vector3.BACK*.32,shoe_exclusions)
			var outward_hit:=cast(seam+Vector3.BACK*.32,seam-Vector3.BACK*.32,shoe_exclusions)
			var section:String="PortBridgeNeckWall" if x<0.0 else ("MuseumBridgeNeckGlass" if x>65.9 else "ContinuousTurquoiseGlazing")
			_check(not inward_hit.is_empty() and not outward_hit.is_empty() and String(inward_hit.collider.name).begins_with(section) and String(outward_hit.collider.name).begins_with(section),"bridge lower seam is solid in both directions: "+str(seam))
	# The perpendicular museum entrance panes and neck panes meet at
	# the actual outer face of the gallery, with no crossed glass.
	var entry_museum:=n.get_node("StarboardPanoramicMuseum")
	var joined_museum_neck_corners:=0
	for neck_pane:MeshInstance3D in bridge_necks:
		var neck_bounds:AABB=neck_pane.transform*neck_pane.mesh.get_aabb()
		for gallery_pane:MeshInstance3D in entry_museum.find_children("MuseumGalleryGlass*","MeshInstance3D",false,false):
			if absf(gallery_pane.position.x-72.0)>.001 or signf(gallery_pane.position.z)!=signf(neck_pane.position.z):
				continue
			var gallery_bounds:AABB=gallery_pane.transform*gallery_pane.mesh.get_aabb()
			_check(absf(neck_bounds.end.x-gallery_bounds.position.x)<.001,"bridge neck glass butts against the museum pane without crossing it")
			_check(minf(neck_bounds.end.z,gallery_bounds.end.z)>maxf(neck_bounds.position.z,gallery_bounds.position.z),"perpendicular pane edges share a sealed contact strip")
			joined_museum_neck_corners+=1
			for height:float in [12.0,13.5,15.0]:
				var sample:=Vector3(neck_bounds.end.x-.12,height,neck_pane.position.z)
				var contact_a:=cast(sample-Vector3.BACK*.30,sample+Vector3.BACK*.30)
				var contact_b:=cast(sample+Vector3.BACK*.30,sample-Vector3.BACK*.30)
				_check(not contact_a.is_empty() and not contact_b.is_empty(),"neck remains solid from both sides near museum return")
	_check(joined_museum_neck_corners==2,"both museum neck corners have matching gallery panes")
	for shoe:MeshInstance3D in bridge.find_children("MuseumNeckLowerGlazingTrim*","MeshInstance3D",false,false):
		var shoe_bounds:AABB=shoe.transform*shoe.mesh.get_aabb()
		_check(absf(shoe_bounds.end.x-71.78)<.001,"neck shoe ends at the thicker museum base rail outer plane")
	# The new roof frame is physically fitted to the glazing supports and
	# does not introduce invisible geometry or obstruct the walking lane.
	var ties:=bridge.find_children("BridgeRoofTie*","MeshInstance3D",false,false)
	var ribs:=bridge.find_children("BridgeCeilingRib*","MeshInstance3D",false,false)
	_check(ties.size()==2 and ribs.size()==13,"two continuous ties and thirteen transverse ribs")
	var rib_end:=0.0
	for tie:MeshInstance3D in ties:
		var size:Vector3=(tie.mesh as BoxMesh).size
		rib_end=absf(tie.position.z)-size.z*.5
		_check(absf(rib_end-4.05)<.001 and absf(size.x-131.8)<.001,"roof tie fits the full main glazed span")
	for rib:MeshInstance3D in ribs:
		var size:Vector3=(rib.mesh as BoxMesh).size
		_check(absf(size.z*.5-rib_end)<.001 and absf(rib.position.y+size.y*.5-(n.DECK_Y+4.98))<.001,"rib ends meet both roof ties")
		var hit:=cast(rib.position-Vector3.UP*.45,rib.position+Vector3.UP*.05)
		_check(not hit.is_empty() and String(hit.collider.name).begins_with("BridgeCeilingRib") and absf(hit.position.y-(rib.position.y-size.y*.5))<.002,"visible roof rib has matching solid underside")
	_check(bridge.find_children("BridgeRoofTie*","StaticBody3D",false,false).size()==2 and bridge.find_children("BridgeCeilingRib*","StaticBody3D",false,false).size()==13,"every roof frame member has its own matching collision")
	_check(cast(Vector3(-64,14.5,0),Vector3(64,14.5,0)).is_empty(),"full bridge retains more than 3.5m walking clearance")
	_trace(Vector3(-69,11,0),Vector3(69,11,0),92,"lower bridge both directions")
	_check(cast(Vector3(-66.55,15.5,3.40),Vector3(-66.55,18.5,3.40)).get("collider")==n.get_node("SkybridgeBelowTrack/PortBridgeNeckRoofBody"),"marked port return no longer sees daylight through the roof joint")
	_check(cast(Vector3(-66.55,13.0,3.40),Vector3(-66.55,13.0,6.0)).get("collider")==n.get_node("SkybridgeBelowTrack/PortBridgeNeckWallNorthBody"),"visible return wall closes the broken side edge")
	_check(cast(Vector3(-65,13.3,3.40),Vector3(-68,13.3,3.40)).is_empty(),"return wall preserves walking clearance at the marked edge")
	_trace(Vector3(-68.5,11,20),Vector3(-68.5,11,-44),40,"port deck")
	# The redundant middle entry was deliberately glazed in Field Test
	# 416. Verify the actual remaining shared route, not the retired door.
	for z:float in [-35,60]:
		_trace(Vector3(-83,11,z),Vector3(-104,11,z),18,"port training entry")
	var sealed:=cast(Vector3(-83,12,35),Vector3(-90,12,35))
	_check(not sealed.is_empty() and (String(sealed.collider.name).begins_with("SharedRoomEntryInfill") or String(sealed.collider.name).begins_with("SharedRoomGlazingMullion")),"redundant middle entry has solid glazing")
	_trace(Vector3(-83,11,60),Vector3(-94,11,60),12,"shared entry approach")
	_trace(Vector3(-94,11,60),Vector3(-94,11,35),28,"middle room reachable through shared passage")
	_trace(Vector3(-94,11,35),Vector3(-104,11,35),12,"middle room interior access")
	var port:=n.get_node("PortTraining")
	for lane:float in [-4.4,4.4]:
		for height:float in [12.4,14.05,16.5]:
			var pane_hit:=cast(Vector3(-85.8,height,60.0+lane),Vector3(-88.2,height,60.0+lane))
			_check(not pane_hit.is_empty() and String(pane_hit.collider.name).begins_with("TutorialPortalGlass"),"fixed side panes enclose the marked wide opening")
	for fixture:Array in [["TutorialPortalSill",2],["TutorialPortalJamb",2],["TutorialOuterMullion",2],["TutorialPortalHeader",1]]:
		_check_matching_frame_solids(port,String(fixture[0]),int(fixture[1]))
	for point:Vector3 in [Vector3(-87,13.0,58.12),Vector3(-87,13.0,61.88),Vector3(-87,14.46,60.0)]:
		var frame_hit:=cast(point+Vector3.RIGHT*.55,point+Vector3.RIGHT*.28)
		_check(not frame_hit.is_empty() and String(frame_hit.collider.name).begins_with("TutorialPortal"),"exposed entrance framing blocks contact before the pane")
	for lane:float in [-1.4,0.0,1.4]:
		_check(cast(Vector3(-85.8,13.0,60.0+lane),Vector3(-88.2,13.0,60.0+lane)).is_empty(),"central pedestrian route stays open")
	_check(cast(Vector3(-85.8,15.5,60.0),Vector3(-88.2,15.5,60.0)).get("collider")==port.get_node("TutorialPortalTransomBody"),"glazed transom closes overhead opening")
	for room_index:int in 3:
		var room_z:float=[60.0,35.0,-35.0][room_index]
		var room_name:String=["Tutorial","PressureHall","SentryFoundry"][room_index]
		var cap:=port.get_node(room_name+"LintelCap") as MeshInstance3D
		var cap_body:=port.get_node(room_name+"LintelCapBody") as StaticBody3D
		var cap_shape:BoxShape3D=(cap_body.get_child(0) as CollisionShape3D).shape
		var lintel:=port.get_node(room_name+"Lintel") as MeshInstance3D
		var room_roof:=port.get_node(room_name+"Roof") as MeshInstance3D
		_check(cap_body.position.is_equal_approx(cap.position) and cap_shape.size.is_equal_approx((cap.mesh as BoxMesh).size),"lintel cap collision matches visible trim: "+room_name)
		_check(absf(cap.position.y-cap_shape.size.y*.5-(lintel.position.y+lintel.get_aabb().end.y))<.001
			and absf(cap.position.y+cap_shape.size.y*.5-(room_roof.position.y+room_roof.get_aabb().position.y))<.001,"cap exactly joins lintel and roof: "+room_name)
		for offset:float in [-4.0,0.0,4.0]:
			var joint_hit:=cast(Vector3(-85.8,17.65,room_z+offset),Vector3(-88.2,17.65,room_z+offset))
			_check(not joint_hit.is_empty(),"lintel-to-roof joint is physically sealed: "+room_name+" "+str(offset))
			# Verify the cap itself even when an overlapping existing solid
			# (for example an exterior architectural fixture) is nearer.
			var probe:=PhysicsRayQueryParameters3D.create(Vector3(-86.76,17.65,room_z+offset),Vector3(-87.24,17.65,room_z+offset))
			if not joint_hit.is_empty() and joint_hit.get("collider")!=cap_body:
				var other:CollisionObject3D=joint_hit.get("collider") as CollisionObject3D
				if other!=null:
					probe.exclude=[other.get_rid()]
			var cap_hit:=root.world_3d.direct_space_state.intersect_ray(probe)
			_check(cap_hit.get("collider")==cap_body,"cap supplies collision at exact trim plane: "+room_name+" "+str(offset)+" hit="+str(cap_hit.get("collider")))
	_check(port.find_children("TutorialPortalSill*","MeshInstance3D",false,false).size()==2 and port.find_children("TutorialPortalJamb*","MeshInstance3D",false,false).size()==2 and port.has_node("TutorialPortalHeader"),"side and overhead glazing have fitted framing")
	_check(port.find_children("TutorialLinkJamb*","StaticBody3D",false,false).is_empty() and port.find_children("PressureHallLinkJamb*","StaticBody3D",false,false).is_empty(),"both requested partitions removed")
	_check(not port.get_node("CombatSimConnection").has_node("LinkWallBody"),"third requested partition removed")
	for x:float in [-104.0,-98.0,-90.0]:
		# Start in the 7 cm gap between LinkRoof's top (18.46) and
		# the continuous upper deck's underside (18.53).
		var cover:=cast(Vector3(x,18.495,47.5),Vector3(x,18.35,47.5))
		_check(not cover.is_empty() and String(cover.collider.name).begins_with("LinkRoof") and absf(float(cover.position.y)-18.46)<.005,"shared passage roof spans its full width at "+str(x)+" hit="+str(cover.get("collider")))
	var front:=cast(Vector3(-85.8,13,47.5),Vector3(-88.2,13,47.5))
	_check(not front.is_empty() and String(front.collider.name).begins_with("LinkEntryInfill"),"room-front gap closed")
	for z:float in [46.0,49.0]:
		_check(cast(Vector3(-110.94,12.65,z-.65),Vector3(-110.94,12.65,z+.65)).is_empty(),"reported outboard shoulder dividers no longer block the shared passage")
		_check(not cast(Vector3(-110.94,16.6,z-.65),Vector3(-110.94,16.6,z+.65)).is_empty(),"overhead header remains sealed")
	var connector:=port.get_node("CombatSimConnection")
	# Prove exact joins for the three different architectural envelopes.
	for item:Array in [["Roof","LinkRoof"],["ExteriorGlass","LinkExteriorGlass"]]:
		var pressure_span:=port.get_node("PressureHall"+String(item[0])) as MeshInstance3D
		var tutorial_span:=port.get_node("Tutorial"+String(item[0])) as MeshInstance3D
		var link_part:=connector.get_node(String(item[1])) as MeshInstance3D
		_check(absf(pressure_span.position.z+pressure_span.get_aabb().end.z-link_part.position.z-link_part.get_aabb().position.z)<.001
			and absf(tutorial_span.position.z+tutorial_span.get_aabb().position.z-link_part.position.z-link_part.get_aabb().end.z)<.001,
			"connector meets both room spans without coplanar overlap: "+String(item[0]))
	var outside_sills:=port.find_children("TrainingExteriorWindowSill*","MeshInstance3D",true,false)
	var outside_headers:=port.find_children("TrainingExteriorWindowHeader*","MeshInstance3D",true,false)
	var outside_mullions:=port.find_children("TrainingExteriorWindowMullion*","MeshInstance3D",true,false)
	_check(outside_sills.size()==4 and outside_headers.size()==4 and outside_mullions.size()==9,"all three training rooms and link use fitted window frames")
	var support:Material=(n.get_node("StarboardPanoramicMuseum/MuseumBaseRail") as MeshInstance3D).material_override
	for frame:MeshInstance3D in outside_sills+outside_headers+outside_mullions:
		_check(frame.material_override==support,"training trim shares the actual preview gallery frame recipe")
	for family:String in ["TrainingExteriorWindowSill","TrainingExteriorWindowHeader","TrainingExteriorWindowMullion"]:
		_check_matching_frame_solids(port,family,9 if family.ends_with("Mullion") else 3)
		if not family.ends_with("Mullion"):
			_check_matching_frame_solids(connector,family,1)
	# Ray stops inside the projected frame width, before reaching the glass.
	for z:float in [35.0,60.0,-35.0]:
		var sample:=Vector3(-113.4,14.4,z)
		var hit:=cast(sample+Vector3.RIGHT*.5,sample+Vector3.RIGHT*.16)
		_check(not hit.is_empty() and String(hit.collider.name).begins_with("TrainingExteriorWindowMullion"),"central exterior frame projects beyond the pane")
	for z:float in [46.08,46.09,48.91,48.92]:
		_check(not cast(Vector3(-112.9,14.4,z),Vector3(-113.8,14.4,z)).is_empty(),"joined exterior pane stays physically sealed")
	for z:float in [46.34,46.36,48.64,48.66]:
		_check(not cast(Vector3(-100,17.5,z),Vector3(-100,18.5,z)).is_empty(),"joined roof stays physically sealed")
	var link_glass:=connector.get_node("LinkEntryInfill") as MeshInstance3D
	var middle_glass:=port.get_node("SharedRoomEntryInfill") as MeshInstance3D
	_check(link_glass.material_override==glazing and middle_glass.material_override==glazing,"former opaque connector and garage opening use shared glass")
	_check(is_equal_approx(link_glass.position.x,middle_glass.position.x) and is_equal_approx((link_glass.mesh as BoxMesh).size.x,(middle_glass.mesh as BoxMesh).size.x),"joined entry panes share plane and thickness")
	# Middle frontage must meet both adjacent wings without coplanar
	# glass. Check the actual local bounds and preserve collision on
	# either side of each joint at three standing/upper heights.
	var middle_bounds:=middle_glass.transform*middle_glass.get_aabb()
	var frontage_frame_rids:Array[RID]=[]
	for frame_body:StaticBody3D in port.find_children("SharedRoomGlazing*","StaticBody3D",false,false):
		frontage_frame_rids.append(frame_body.get_rid())
	var middle_wings:=port.find_children("PressureHallEntryWing*","MeshInstance3D",false,false)
	_check(middle_wings.size()==2,"both original pressure hall entry wings remain")
	for wing:MeshInstance3D in middle_wings:
		var wing_bounds:=wing.transform*wing.get_aabb()
		var lower_side:=wing.position.z<middle_glass.position.z
		var seam:float=middle_bounds.position.z if lower_side else middle_bounds.end.z
		var edge:float=wing_bounds.end.z if lower_side else wing_bounds.position.z
		_check(absf(seam-edge)<.001 and absf(wing_bounds.position.x-middle_bounds.position.x)<.001 and absf(wing_bounds.end.x-middle_bounds.end.x)<.001,"middle frontage meets wing without planar overlap")
		for height:float in [12.4,14.4,16.5]:
			for offset:float in [-.025,.025]:
				var sample:=Vector3(-87,height,seam+offset)
				var hit:=cast(sample+Vector3.RIGHT,sample-Vector3.RIGHT,frontage_frame_rids)
				var is_infill:bool=(offset>0.0)==lower_side
				var expected:String="SharedRoomEntryInfill" if is_infill else "PressureHallEntryWing"
				_check(not hit.is_empty() and String(hit.collider.name).begins_with(expected),"seam remains solid on the correct panel at "+str(sample))
	for z:float in [30.0,35.0,40.0,43.0,46.0,47.5,49.0,52.0]:
		_check(not cast(Vector3(-85.8,14.4,z),Vector3(-88.2,14.4,z)).is_empty(),"continuous solid glazed frontage at "+str(z))
	_check(connector.has_node("LinkEntryGlazingSill") and connector.has_node("LinkEntryGlazingHeader"),"connector framing caps both ends of pane height")
	_check(port.find_children("SharedRoomGlazingMullion*","MeshInstance3D",false,false).size()==5,"fixed middle frontage has five mullions")
	for suffix:String in ["Sill","Header","Mullion"]:
		_check_matching_frame_solids(port,"SharedRoomGlazing"+suffix,5 if suffix=="Mullion" else 1)
		_check_matching_frame_solids(connector,"LinkEntryGlazing"+suffix,1)
	for point:Vector3 in [Vector3(-87,14.535,35),Vector3(-87,14.535,49)]:
		var frame_hit:=cast(point+Vector3.RIGHT*.55,point+Vector3.RIGHT*.28)
		_check(not frame_hit.is_empty() and String(frame_hit.collider.name).contains("GlazingMullion"),"frontage support remains solid outside the pane thickness")
	var merged_frames:=port.find_children("TrainingGlazingBatch*","MeshInstance3D",true,false)
	_check(merged_frames.size()==4,"one merged fixed steel surface for each training room and connector")
	var merged_count:=0
	for merged_frame:MeshInstance3D in merged_frames:
		var count:int=merged_frame.get_meta(&"source_part_count",0)
		merged_count+=count
		_check(merged_frame.visible and merged_frame.material_override==support
			and merged_frame.mesh.get_surface_count()==1 and merged_frame.mesh.get_faces().size()==count*144,
			"merged frame retains all 48 triangles per softened frame in one shared steel surface")
	var source_frame_count:=0
	for original:MeshInstance3D in port.find_children("*","MeshInstance3D",true,false):
		if n._fixed_glazing_trim(String(original.name)) and not String(original.name).begins_with("TrainingGlazingBatch"):
			source_frame_count+=1
			_check(not original.visible,"batched source does not produce an extra render draw")
	_check(merged_count==source_frame_count and merged_count>=24,"every fixed frame is represented exactly once in a merged surface")
	var panel_batches:=port.find_children("TrainingPanelBatch*","MeshInstance3D",true,false)
	_check(panel_batches.size()==4,"opaque architectural panels share four room-local draw surfaces")
	var panel_count:=0
	for panel_batch:MeshInstance3D in panel_batches:
		var count:int=panel_batch.get_meta(&"source_part_count",0)
		panel_count+=count
		_check(panel_batch.visible and panel_batch.mesh.get_surface_count()==1
			and panel_batch.mesh.get_faces().size()==count*36,"every opaque panel retains its original triangles")
	_check(panel_count==15,"all fifteen fixed room and connector panels are batched without changing their collision")
	var entry_profiles:=port.find_children("SharedRoomGlazingMullion*","MeshInstance3D",false,false)
	entry_profiles.append_array(connector.find_children("LinkEntryGlazingMullion*","MeshInstance3D",false,false))
	_check(entry_profiles.size()==6,"shared frontage retains six continuous rail infill posts")
	for entry_profile:MeshInstance3D in entry_profiles:
		_check(absf(entry_profile.position.y+entry_profile.get_aabb().position.y-11.58)<.001
			and absf(entry_profile.position.y+entry_profile.get_aabb().end.y-17.49)<.001,"shared frontage post fits between sill and header")
	var tutorial_profiles:=port.find_children("TutorialPortalJamb*","MeshInstance3D",false,false)
	tutorial_profiles.append_array(port.find_children("TutorialOuterMullion*","MeshInstance3D",false,false))
	_check(tutorial_profiles.size()==4,"tutorial retains all four upright profiles")
	for tutorial_profile:MeshInstance3D in tutorial_profiles:
		_check(absf(tutorial_profile.position.y+tutorial_profile.get_aabb().position.y-11.36)<.001
			and absf(tutorial_profile.position.y+tutorial_profile.get_aabb().end.y-16.86)<.001,"tutorial post fits from sill to lintel")
	for fixture:Array in [[port,"Tutorial"],[port,"PressureHall"],[port,"SentryFoundry"],[connector,"Link"]]:
		var room_node:Node3D=fixture[0]
		var fixture_prefix:String=fixture[1]
		var light_mesh:=room_node.get_node(fixture_prefix+"CeilingLight") as MeshInstance3D
		var seat_mesh:=room_node.get_node(fixture_prefix+"CeilingLightSeat") as MeshInstance3D
		var roof_mesh:=room_node.get_node(fixture_prefix+"Roof") as MeshInstance3D
		var seat_top:=seat_mesh.position.y+seat_mesh.get_aabb().end.y
		var seat_bottom:=seat_mesh.position.y+seat_mesh.get_aabb().position.y
		_check(absf(seat_top-roof_mesh.position.y-roof_mesh.get_aabb().position.y-.005)<.001
			and absf(light_mesh.position.y+light_mesh.get_aabb().end.y-seat_bottom-.005)<.001,"ceiling light seat connects both physical surfaces: "+fixture_prefix)
		# The mounted lens and steel seat are solid, not the emitted light.
		for fixture_mesh:MeshInstance3D in [light_mesh,seat_mesh]:
			var fixture_body:=room_node.get_node(String(fixture_mesh.name)+"Body") as StaticBody3D
			var fixture_shape:=fixture_body.get_child(0) as CollisionShape3D
			_check(fixture_body.transform.is_equal_approx(fixture_mesh.transform) and (fixture_shape.shape as BoxShape3D).size.is_equal_approx(fixture_mesh.get_aabb().size) and not fixture_shape.disabled,"ceiling fixture matches its authored solid: "+String(fixture_mesh.name))
		var center:=light_mesh.global_position
		_check(cast(center-Vector3.UP*.35,center).get("collider")==room_node.get_node(fixture_prefix+"CeilingLightBody"),"mounted lens blocks contact below its roof")
		_check(cast(center-Vector3.UP*2.5,center-Vector3.UP*.5).is_empty(),"ceiling fixture retains walking headroom")
	_check(cast(Vector3(2,11.35,28),Vector3(2,8.5,28)).is_empty(),"open air separates the two lower keels outside their bridge")
	var dome:=n.get_node("OpenSkyCircularTrack/RetractableTrackDome") as MeshInstance3D
	var dome_body:=n.get_node("OpenSkyCircularTrack/RetractableTrackDomeBody") as StaticBody3D
	var trim:=n.get_node("OpenSkyCircularTrack/RetractableTrackDomeSteel") as MeshInstance3D
	var steel:=trim.material_override as ShaderMaterial
	var glass:=dome.material_override as ShaderMaterial
	_check(trim.visible and steel.shader==n.TRACK_DOME_STEEL_SHADER and steel.shader!=glass.shader,"physical steel renders separately from translucent glazing")
	for key:StringName in [&"radius",&"height",&"base_y",&"thickness",&"trim_depth",&"opening"]:
		var steel_value:Variant=steel.get_shader_parameter(key)
		var glass_value:Variant=glass.get_shader_parameter(key)
		var numeric:bool=(steel_value is float or steel_value is int) and (glass_value is float or glass_value is int)
		_check(numeric,"explicit numeric dome parameter "+String(key))
		if numeric:
			_check(is_equal_approx(float(steel_value),float(glass_value)),"steel geometry matches pane parameter "+String(key))
	var trim_arrays:Array=trim.mesh.surface_get_arrays(0)
	var trim_vertices:PackedVector3Array=trim_arrays[Mesh.ARRAY_VERTEX]
	var trim_tags:PackedColorArray=trim_arrays[Mesh.ARRAY_COLOR]
	var steel_inner:float=-INF
	var steel_outer:float=-INF
	for i in trim_vertices.size():
		if trim_tags[i].r>.5:
			steel_outer=maxf(steel_outer,trim_vertices[i].x)
		else:
			steel_inner=maxf(steel_inner,trim_vertices[i].x)
	_check(absf(steel_outer-steel_inner-.54)<.003,"steel framing has .54m authored thickness, triple the .18m glazing")
	var full_collision:=dome_body.get_child(0).shape as ConcavePolygonShape3D
	_check(full_collision.get_faces().size()==dome.mesh.get_faces().size()+trim.mesh.get_faces().size(),"steel shares matching closed-shell collision")
	_check(dome.visible and dome_body.collision_layer==1,"normally closed dome has physical glazing")
	_check(cast(Vector3(0,130,54),Vector3(0,25.10,54)).get("collider")==dome_body,"closed dome covers the track")
	_check(cast(Vector3(0,70,1),Vector3(0,25.12,1)).get("collider")==dome_body,"closed dome covers the infield")
	_check(cast(Vector3(-70,28,0),Vector3(-60,28,0)).is_empty(),"dome retains the port entry opening")
	for z:float in [-3.5,0.0,3.5]:
		_check(cast(Vector3(-70,29,z),Vector3(-60,29,z)).is_empty(),"dome portal clears the lift landing width")
	_check(cast(Vector3(-70,33.0,0),Vector3(-58,33.0,0)).is_empty(),"taller center of dome portal clears the entry")
	var skin:=dome.material_override as ShaderMaterial
	_check(is_equal_approx(float(skin.get_shader_parameter(&"outside_tint")),.66) and is_equal_approx(float(skin.get_shader_parameter(&"inside_tint")),.22),"outside and inside use distinct partial tint")
	var dome_arrays:Array=dome.mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=dome_arrays[Mesh.ARRAY_VERTEX]
	var colors:PackedColorArray=dome_arrays[Mesh.ARRAY_COLOR]
	var outer:=0
	var inner:=0
	var rims:=0
	for c:Color in colors:
		if c.g>.5:
			rims+=1
		elif c.r>.5:
			outer+=1
		else:
			inner+=1
	_check(outer>0 and inner==outer and rims>0 and vertices.size()==colors.size(),"dome is built from two equal skins with physical rim faces")
	# The west portal intentionally clips the negative X extent; compare
	# corresponding complete positive-X edges instead of the overall AABB.
	var outer_x:float=-INF
	var inner_x:float=-INF
	for i in vertices.size():
		if colors[i].g>.5:
			continue
		if colors[i].r>.5:
			outer_x=maxf(outer_x,vertices[i].x)
		else:
			inner_x=maxf(inner_x,vertices[i].x)
	_check(is_equal_approx(float(skin.get_shader_parameter(&"thickness")),.18) and absf((outer_x-inner_x)-.18)<.002,"thickness is present in authored geometry and retraction shader")
	_check(cast(Vector3(0,50,0),Vector3(0,26.5,0)).get("collider")==dome_body,"thick closed shell retains solid collision")
	n._update_track_dome(.5)
	await physics_frame
	await physics_frame
	_check(dome.visible and dome_body.collision_layer==0,"moving dome has no invisible obstruction")
	_check(is_equal_approx(float(steel.get_shader_parameter(&"opening")),.5) and is_equal_approx(float(glass.get_shader_parameter(&"opening")),.5),"opaque steel and glass retract in exact synchrony")
	n._update_track_dome(1.0)
	await physics_frame
	await physics_frame
	_check(not dome.visible and not trim.visible and cast(Vector3(0,130,54),Vector3(0,25.10,54)).is_empty(),"party opens the entire race track to the sky with no leftover steel")
	_check(cast(Vector3(0,70,0),Vector3(0,25.12,0)).is_empty(),"party leaves the globe deployment corridor open")
	n._update_track_dome(0.0)
	await physics_frame
	await physics_frame
	_check(dome.visible and dome_body.collision_layer==1,"dome restores its solid closed state")
	# The marked report stood on the lower bridge roof and looked up
	# at the visible bowl. Check the underside from that actual local
	# position, including both ray directions, and the outer slope.
	var track:=n.get_node("OpenSkyCircularTrack")
	_check(track.find_children("TrainingInfieldPlinth*","",false,false).is_empty(),
		"four tan blocks and their raised colliders no longer intersect the infield")
	for x:float in [-15.0,15.0]:
		for z:float in [-14.0,14.0]:
			var hit:=cast(Vector3(x,26.0,z),Vector3(x,24.1,z))
			_check(hit.get("collider")==track.get_node("RecessedInfieldBody") and absf((hit.get("position",Vector3.ZERO) as Vector3).y-24.48)<.02,
				"the former beige footprint is the continuous solid infield")
	for segment:float in [.5,32.5,96.5,127.5]:
		var theta:=TAU*segment/128.0
		var radial:=Vector3(cos(theta),0,sin(theta))
		var elevation:Vector3=Vector3.UP*(float(n.TRACK_Y)+.85)
		var a:Vector3=radial*50.5+elevation
		var b:Vector3=radial*47.5+elevation
		var guard:=track.get_node("InsideTrackBarrierBody")
		_check(cast(a,b).get("collider")==guard and cast(b,a).get("collider")==guard,"raised inner guard is solid from both sides")
	# Report 290d5749: the player was at local x=-51.24, looking toward
	# the inner guard opposite the port elevator, not toward the lift.
	for z:float in [-2.0,-1.6,0.0,1.6,2.0]:
		_check(cast(Vector3(-66,25.85,z),Vector3(-51,25.85,z)).is_empty(),"port elevator approach remains open to the race lane")
		var lane:=Vector3(-51,25.85,z)
		var infield:=Vector3(-47,25.85,z)
		var marked_inner_guard:=track.get_node("InsideTrackBarrierBody")
		_check(cast(lane,infield).get("collider")==marked_inner_guard and cast(infield,lane).get("collider")==marked_inner_guard,"marked inner guard opening is closed from both sides")
	var continuous_inner:=track.get_node("InsideTrackBarrier") as MeshInstance3D
	var continuous_reverse:=track.get_node("InsideTrackBarrierReverse") as MeshInstance3D
	_check(continuous_inner.mesh.get_faces().size()==128*18 and continuous_reverse.mesh.get_faces().size()==128*6,"inner guard has every segment with cap, base and reverse skin; no internal end faces")
	var landing:=n.get_node("PortGlassLift/UpperLanding") as MeshInstance3D
	var landing_body:=n.get_node("PortGlassLift/UpperLandingBody") as StaticBody3D
	var landing_rail:=n.get_node("PortGlassLift/UpperLandingRail") as MeshInstance3D
	var rail_body:=n.get_node("PortGlassLift/UpperLandingRailBody") as StaticBody3D
	_check(absf(landing.get_aabb().end.y-n.TRACK_Y)<.001 and absf(landing.get_aabb().size.y-.86)<.001,"landing retains the exact floor height and slab thickness")
	for point:Vector3 in landing.mesh.get_faces():
		_check(point.x<=n._upper_track_edge_x(point.z)+.001,"landing never extends onto ring surface")
	# Sample the chord on both sides of the seam, away from the guard.
	for z:float in [-2.9,-1.5,0.0,1.5,2.9]:
		var edge:float=n._upper_track_edge_x(z)
		for offset:float in [-.05,.05]:
			var hit:=cast(Vector3(edge+offset,25.1,z),Vector3(edge+offset,24.9,z))
			var expected:Node=landing_body if offset<0.0 else track.get_node("ContinuousRingRoadBody")
			_check(hit.get("collider")==expected and absf((hit.get("position",Vector3.ZERO) as Vector3).y-25.0)<.001,"landing and racetrack meet on same datum without coplanar overlap")
	_check(absf(landing_rail.get_aabb().end.y-(n.TRACK_Y+n.TRACK_BARRIER_HEIGHT))<.001 and rail_body.get_child_count()==2,"both landing rails match the outer guard height and have matching solids")
	for point:Vector3 in landing_rail.mesh.get_faces():
		_check(point.x<=n._upper_track_edge_x(point.z)+.001,"landing rail stops at circular guard instead of piercing it")
	for title:String in ["OutsideTrackBarrier","InsideTrackBarrier"]:
		var guard_front_mesh:=track.get_node(title) as MeshInstance3D
		var reverse:=track.get_node(title+"Reverse") as MeshInstance3D
		var body:=track.get_node(title+"Body") as StaticBody3D
		_check(body.get_child_count()==2,"both guard skins contribute collision: "+title)
		var thickness:float=(guard_front_mesh.get_aabb().size.x-reverse.get_aabb().size.x)*.5
		_check(absf(thickness-n.TRACK_BARRIER_THICKNESS)<.02,"guard has a genuine noncoincident reverse skin: "+title)
		var theta:=TAU*.5/128.0
		var radial:=Vector3(cos(theta),0,sin(theta))
		var radius:float=n.ROAD_OUTER if title.begins_with("Outside") else n.ROAD_INNER
		var p:Vector3=radial*(radius-n.TRACK_BARRIER_THICKNESS*.5)+Vector3.UP*(n.TRACK_Y+n.TRACK_BARRIER_HEIGHT)
		# The closed dome steel starts at the same datum as the outer guard.
		# Exclude only that separately tested shell to witness the cap itself.
		var cap_probe:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.25,p-Vector3.UP*.25)
		cap_probe.exclude=[dome_body.get_rid()]
		_check(root.world_3d.direct_space_state.intersect_ray(cap_probe).get("collider")==body,"guard cap has collision: "+title)
	var track_markers:=track.find_children("AmberRaceRim*","MeshInstance3D",false,false)
	var expected_markers:=0
	for segment:int in range(0,128,4):
		if not n._track_entry_throat(segment):
			expected_markers+=1
	_check(track_markers.size()==expected_markers,"all original permitted amber rail markers remain")
	for node:Node in track_markers:
		var marker:=node as MeshInstance3D
		var dimensions:Vector3=(marker.mesh as BoxMesh).size
		var normal:=Vector3(marker.position.x,0,marker.position.z).normalized()
		var chord_radius:float=n.ROAD_OUTER*cos(PI/128.0)
		var inner_chord:float=(n.ROAD_OUTER-n.TRACK_BARRIER_THICKNESS)*cos(PI/128.0)
		_check(absf(marker.position.y-dimensions.y*.5-(n.TRACK_Y+n.TRACK_BARRIER_HEIGHT+.006))<.001,"marker sits above the guard cap without embedding")
		for radial_side:float in [-1.0,1.0]:
			for tangent_side:float in [-1.0,1.0]:
				var corner:Vector3=marker.transform*Vector3(radial_side*dimensions.x*.5,0,tangent_side*dimensions.z*.5)
				var planar:=Vector3(corner.x,0,corner.z)
				_check(planar.dot(normal)>inner_chord+.01 and planar.dot(normal)<chord_radius-.18,"every marker corner stays on inner guard chord, clear of outer glazing foot")
				_check(absf(planar.dot(marker.basis.z))<n.ROAD_OUTER*sin(PI/128.0),"marker stays within its supporting segment")
		_check(not track.has_node(String(marker.name)+"Body"),"decorative amber marker adds no collision")
	var wayfinding:=n.get_node("KeelWayfinding")
	var lift_label:Label3D=null
	for child in wayfinding.get_children():
		if child is Label3D and child.text=="SKYWAY ELEVATOR":
			lift_label=child
	_check(is_instance_valid(lift_label),"elevator wayfinding remains installed")
	if is_instance_valid(lift_label):
		_check(lift_label.position.z>5.66 and not lift_label.no_depth_test,"elevator text clears tower band with normal depth testing")
	for part: String in ["StructuralRaceBowl","StructuralRaceBowlUnderside","InfieldDatumRiser"]:
		var body:=track.get_node_or_null(part+"Body") as StaticBody3D
		_check(body!=null and body.get_child_count()==1 and body.get_child(0).shape is ConcavePolygonShape3D,"matching structural collision: "+part)
	var marked:=Vector3(12.03,17.0,-.38)
	var ceiling:=Vector3(marked.x,20.0,marked.z)
	var underside_body:=track.get_node("StructuralRaceBowlUndersideBody")
	_check(cast(marked,ceiling).get("collider")==underside_body,"marked bridge-roof location cannot cross the bowl underside")
	_check(cast(ceiling,marked).get("collider")==underside_body,"bowl underside also blocks from above")
	_check(cast(Vector3(67,22,0),Vector3(49,22,0)).get("collider")==track.get_node("StructuralRaceBowlBody"),"visible outer bowl side has collision")

	for i in 128:
		var a := TAU*float(i)/128.
		_check(_floor(Vector3(cos(a)*55,25,sin(a)*55)),"continuous track segment "+str(i))
	_check(cast(Vector3(-83,12,0),Vector3(-88,12,0)).is_empty(),"lower entry is open when lift is docked")
	# The marked searchlight beside the diagonal gallery return must
	# clear the window at every head angle, not just its parked pose.
	var search_origin:Vector3=n._party_beam_origins[9]
	var shoulder:PackedVector3Array=n._bow_shoulder_profile(1.0)
	var join:Vector3=shoulder[0].lerp(shoulder[1],n.BOW_GLAZING_NEAR_T+.06/37.0)
	var glass_a:=Vector2(110.0,35.90)
	var glass_b:=Vector2(join.x,join.z)
	var search_plan:=Vector2(search_origin.x,search_origin.z)
	var closest:=Geometry2D.get_closest_point_to_segment(search_plan,glass_a,glass_b)
	var swept_radius:=sqrt(1.42*1.42+.625*.625)
	_check(search_plan.distance_to(closest)>swept_radius+.28,"starboard searchlight clears diagonal glass through complete sweep")
	_check(search_origin.x+1.25<=n.OUTER_X and search_origin.z-1.25> -87.0 and search_origin.z+1.25<78.0,"relocated mounting plinth stays on solid flat deck")
	_check(n._party_beam_heads[9].position.is_equal_approx(search_origin),"searchlight head and beam share corrected origin")
	var housing:Mesh=n._party_beam_heads[0].mesh
	_check(housing.get_surface_count()==2,"searchlight has one machined housing and one independently finished lens surface")
	for head:MeshInstance3D in n._party_beam_heads:
		_check(head.mesh==housing and head.material_override==null,"all searchlights share the same actual two-finish housing resource")
		_check(head.find_children("*","Light3D",true,false).is_empty(),"searchlight face reads without an additional light")
	var in_old_envelope:=true
	for surface:int in housing.get_surface_count():
		var housing_vertices:PackedVector3Array=housing.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex:Vector3 in housing_vertices:
			# The inscribed radius of the old 24-sided taper conservatively
			# bounds the hardware at every sweep axis, even next to the glass.
			var radius:=lerpf(1.42,1.12,(vertex.y+.625)/1.25)*cos(PI/24.0)
			if absf(vertex.y)>.6251 or Vector2(vertex.x,vertex.z).length()>radius+.0001:
				in_old_envelope=false
	_check(in_old_envelope,"new lens, rim and pivot body clear the old swept design envelope")
	var yoke_mesh:Mesh=n._party_beam_yokes[0].mesh
	_check(n._party_beam_yokes.size()==11 and yoke_mesh.get_surface_count()==1,"each searchlight has a batched two-bearing yaw yoke")
	var safe_yoke:=true
	var yoke_vertices:PackedVector3Array=yoke_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex:Vector3 in yoke_vertices:
		safe_yoke=safe_yoke and vertex.length()<=swept_radius and vertex.y>=-.65
	_check(safe_yoke,"new fork does not widen the fixture's existing glass-clearance envelope")
	for i in n._party_beam_yokes.size():
		var yoke:MeshInstance3D=n._party_beam_yokes[i]
		var moving_head:MeshInstance3D=n._party_beam_heads[i]
		var moving_beam:MeshInstance3D=n._party_beams[i]
		var original_head_basis:=moving_head.basis
		var original_beam_transform:=moving_beam.transform
		_check(yoke.position.is_equal_approx(moving_head.position) and yoke.mesh==yoke_mesh,"all forks share geometry and are centered on the head axle")
		_check(yoke.find_children("*","CollisionObject3D",true,false).is_empty(),"mount and head collision remains independent of decorative fork")
		var aligned:=true
		for phase_index in 25:
			n._party_sweep=float(phase_index)*.23
			n._update_party_beam_pose(i)
			aligned=aligned and yoke.basis.y.is_equal_approx(Vector3.UP) and moving_head.basis.x.is_equal_approx(yoke.basis.x) and moving_head.basis.y.is_equal_approx(moving_beam.basis.y)
		_check(aligned and not moving_head.basis.y.is_equal_approx(yoke.basis.y),"yaw stays upright, pod pivots on the real pin and the original optical sweep is retained")
		yoke.basis=Basis.IDENTITY
		moving_head.basis=original_head_basis
		moving_beam.transform=original_beam_transform
	n._party_sweep=0.0
	var tower:=n.get_node("PortGlassLift") as Node3D
	# The original inboard caption floats at jump height, not merely painted
	# onto the shaft. Probe the actual exposed faces and keep player clearance.
	var lift_panel := tower.get_node("SkywayLiftCaptionPanel") as MeshInstance3D
	var lift_rail := tower.get_node("SkywayLiftCaptionRail") as MeshInstance3D
	var label_samples: Array[Vector3] = [
		lift_panel.position,
		lift_rail.position+Vector3.BACK*3.5,
		Vector3(-80.27,15.20,-1.12),
		Vector3(-80.27,15.20,1.12),
	]
	var label_owners: Array[String] = [
		"SkywayLiftCaptionPanelBody","SkywayLiftCaptionRailBody","SkywayLiftCaptionMountBody","SkywayLiftCaptionMountBody",
	]
	for i in label_samples.size():
		# Probe the narrow bracket from the side behind the caption, not
		# through the plaque that intentionally covers its front.
		var point := label_samples[i]
		var dir := Vector3.BACK if i>=2 else Vector3.RIGHT
		var ray := cast(point+dir*.15,point)
		var owner:Node = ray.get("collider")
		_check(owner!=null and String(owner.name).begins_with(label_owners[i]),
			"mounted elevator fixture has contact on its exposed face: "+label_owners[i])
	_check(cast(Vector3(-79.5,14.5,0),Vector3(-81.0,14.5,0)).is_empty(),
		"mounted elevator fixture stays above the full pedestrian clearance")
	var tower_outer:=tower.get_node("OuterGlazing") as MeshInstance3D
	var tower_bounds:=tower_outer.transform*tower_outer.get_aabb()
	var shaft_panes:=tower.find_children("FullHeightLiftGlass*","MeshInstance3D",false,false)
	_check(shaft_panes.size()==2,"both full-height shaft panes are retained")
	for shaft_pane:MeshInstance3D in shaft_panes:
		var shaft_bounds:=shaft_pane.transform*shaft_pane.get_aabb()
		var shaft_edge:float=shaft_bounds.position.z if shaft_pane.position.z>0.0 else shaft_bounds.end.z
		var outer_edge:float=tower_bounds.end.z if shaft_pane.position.z>0.0 else tower_bounds.position.z
		_check(absf(shaft_edge-outer_edge)<.001,"shaft glazing meets without crossing transparent faces")
		for h:float in [13.0,20.0,27.0]:
			var side_at:=Vector3(-91.4,h,shaft_pane.position.z)
			var outer_at:=Vector3(-92.3,h,shaft_pane.position.z*.8)
			var side_hit:=cast(side_at-Vector3.BACK*.35,side_at+Vector3.BACK*.35)
			var outer_hit:=cast(outer_at-Vector3.RIGHT*.35,outer_at+Vector3.RIGHT*.35)
			_check(not side_hit.is_empty() and String(side_hit.collider.name).begins_with("FullHeightLiftGlass"),"shaft side glass remains solid")
			_check(not outer_hit.is_empty() and String(outer_hit.collider.name).begins_with("OuterGlazing"),"shaft outer glass remains solid")
	_check_matching_frame_solids(tower,"LiftFloorBand",8)
	for band:MeshInstance3D in tower.find_children("LiftFloorBand*","MeshInstance3D",false,false):
		var center:=band.global_position
		var outward:=Vector3.BACK*signf(band.position.z)
		var hit:=cast(center+outward*.25,center+outward*.12)
		_check(not hit.is_empty() and String(hit.collider.name).begins_with("LiftFloorBand"),"fixed lift band has collision beyond the outside glass face")
	var cabin:=n.get_node("PortGlassLift/LiftCar") as AnimatableBody3D
	var cabin_floor_mesh:=cabin.get_node("LiftCarFloor") as MeshInstance3D
	var cabin_floor_shape:BoxShape3D=(cabin.get_child(0) as CollisionShape3D).shape
	var visual_top:=cabin_floor_mesh.position.y+cabin_floor_mesh.get_aabb().end.y
	var physical_top:=cabin_floor_shape.size.y*.5
	_check(cabin_floor_shape.size==n.LIFT_FLOOR_SIZE and absf(cabin.position.y+physical_top-n.DECK_Y)<.001,"lower docking collision remains at the original deck datum")
	_check(visual_top-physical_top>=.030 and visual_top-physical_top<.050,"cabin floor render surface is separated from both stationary deck planes without moving collision")
	for suffix:String in ["Left","Right"]:
		var glow:=cabin.get_node("FloorGlow"+suffix) as MeshInstance3D
		_check(glow.position.y+glow.get_aabb().position.y>visual_top and glow.position.y+glow.get_aabb().position.y-visual_top<.005,"luminous cabin trim remains just above the new visible floor")
	_check(cabin.get_node_or_null("CabinRoofShape")!=null and cabin.get_node_or_null("CabinRearShape")!=null,"elevator has solid moving roof and rear wall")
	var lantern:=cabin.get_node("CarLantern") as MeshInstance3D
	var lantern_shape:=cabin.get_node_or_null("CarLanternShape") as CollisionShape3D
	var lantern_bounds:=lantern.transform*lantern.get_aabb()
	var rear:=cabin.get_node("CabinRear") as MeshInstance3D
	var lantern_rear_bounds:=rear.transform*rear.get_aabb()
	_check(absf(lantern_rear_bounds.end.x-lantern_bounds.position.x-.005)<.002 and
		lantern_bounds.position.y>=visual_top-.002,"rear lantern seats against the cabin pane above the finished floor")
	_check(lantern_shape!=null and lantern_shape.get_parent()==cabin and lantern_shape.transform.is_equal_approx(lantern.transform)
		and (lantern_shape.shape as BoxShape3D).size.is_equal_approx(lantern.get_aabb().size),"rear lantern solid travels with the existing cabin body")
	for side:String in ["Left","Right"]:
		var side_mesh:=cabin.get_node("CabinSide"+side) as MeshInstance3D
		var side_shape:=cabin.get_node("CabinSide"+side+"Shape") as CollisionShape3D
		var rear_mesh:=cabin.get_node("CabinRear") as MeshInstance3D
		var door_mesh:=cabin.get_node("CabinDoor"+side) as MeshInstance3D
		var side_bounds:=side_mesh.transform*side_mesh.get_aabb()
		var cabin_rear_bounds:=rear_mesh.transform*rear_mesh.get_aabb()
		var door_inner_x:float=door_mesh.position.x+door_mesh.get_aabb().position.x
		_check(side_shape.shape is BoxShape3D and side_shape.position.is_equal_approx(side_mesh.position) and (side_shape.shape as BoxShape3D).size.is_equal_approx((side_mesh.mesh as BoxMesh).size),"moving cabin side mesh and solid match")
		_check(absf(side_bounds.position.x-cabin_rear_bounds.end.x)<.001 and absf(side_bounds.end.x-door_inner_x)<.001,"cabin side panes meet both rear and seated door planes without overlap")
		_check(cabin.get_node("CabinDoor"+side+"Shape").disabled and not cabin.get_node("CabinDoor"+side).visible,"docked cabin doors retract")
	var corners:=cabin.find_children("CabinCorner*","MeshInstance3D",false,false)
	_check(corners.size()==4,"all four moving corner posts remain visible")
	for corner:MeshInstance3D in corners:
		var solid:=cabin.get_node_or_null(String(corner.name)+"Shape") as CollisionShape3D
		_check(solid!=null and solid.get_parent()==cabin and solid.transform.is_equal_approx(corner.transform) and (solid.shape as BoxShape3D).size.is_equal_approx(corner.get_aabb().size) and not solid.disabled,"corner profile moves with the cabin body: "+String(corner.name))
	_check(cast(Vector3(-88,12,0),Vector3(-88,16,0)).get("collider")==cabin,"moving roof blocks upward exit")
	_check(cast(Vector3(-88,12,0),Vector3(-88,12,4.1)).get("collider")==cabin,"moving side wall blocks lateral exit")
	var departure:=cabin.position
	var door_header:=cabin.get_node("CabinDoorPocket") as MeshInstance3D
	var header_bounds:=door_header.transform*door_header.get_aabb()
	var roof_mesh:=cabin.get_node("CabinRoof") as MeshInstance3D
	var roof_bounds:=roof_mesh.transform*roof_mesh.get_aabb()
	for z:float in [-3.7,0.0,3.7]:
		var header_face:=Vector3(header_bounds.end.x,header_bounds.get_center().y,z)
		# End the ray before the main roof. Only the projecting visible
		# header can stop it, so main cabin collision cannot mask this gap.
		var approach:=cabin.to_global(header_face+Vector3.RIGHT*.08)
		var embedded:=cabin.to_global(Vector3((roof_bounds.end.x+header_bounds.end.x)*.5,header_face.y,z))
		var hit:=cast(approach,embedded)
		_check(hit.get("collider")==cabin and absf(cabin.to_local(hit.get("position",Vector3.ZERO)).x-header_bounds.end.x)<.003,
			"exposed cabin header blocks a face probe at "+str(z))
		var underside:=Vector3(header_bounds.position.x+.06,header_bounds.position.y,z)
		var under_hit:=cast(cabin.to_global(underside+Vector3.DOWN*.055),cabin.to_global(underside+Vector3.UP*.012))
		_check(under_hit.get("collider")==cabin and absf(cabin.to_local(under_hit.get("position",Vector3.ZERO)).y-header_bounds.position.y)<.003,
			"exposed header underside retains its own contact at "+str(z))
		var walkway:=Vector3(header_face.x,physical_top+1.8,z*.84)
		_check(cast(cabin.to_global(walkway+Vector3.RIGHT*.2),cabin.to_global(walkway+Vector3.LEFT*.55)).is_empty(),
			"header contact still leaves the docked doorway clear at player height")
	var front_door:=cabin.get_node("CabinDoorLeft") as MeshInstance3D
	_check(front_door.has_node("CabinDoorSillLeft") and cabin.has_node("CabinDoorPocket"),"moving clear panes have readable physical frames and a header pocket")
	n.call_lift(true)
	for i in 6:
		await physics_frame
	_check(cabin.position==departure and front_door.visible and front_door.scale.y>.05 and front_door.scale.y<.9
		and cabin.get_node("CabinDoorLeftShape").disabled,"door visibly closes while docked without a moving crush collider")
	for i in 13:
		await physics_frame
	var lower_guard:=n.get_node("PortGlassLift/LowerLiftGateBody") as StaticBody3D
	var entrance_hit:Variant=cast(Vector3(-83,12,0),Vector3(-88,12,0)).get("collider")
	_check(lower_guard.collision_layer==1 and (entrance_hit==lower_guard or entrance_hit==cabin),"moving car closes the lower shaft entrance with both landing guard and cabin doors enabled")
	for side:String in ["Left","Right"]:
		_check(not cabin.get_node("CabinDoor"+side+"Shape").disabled and cabin.get_node("CabinDoor"+side).visible,"moving car has closed solid cabin doors")
	var advanced:=cabin.position.y>departure.y
	_check(advanced and is_equal_approx(front_door.scale.y,1.0),"lift only moves once the doors are fully seated")

	var moving_header_face:=Vector3(header_bounds.end.x,header_bounds.get_center().y,0)
	var moving_hit:=cast(cabin.to_global(moving_header_face+Vector3.RIGHT*.08),cabin.to_global(moving_header_face-Vector3.RIGHT*.035))
	_check(moving_hit.get("collider")==cabin and absf(cabin.to_local(moving_hit.get("position",Vector3.ZERO)).x-header_bounds.end.x)<.003,
		"exposed header collision rides with the car after departure")

	for i in 250:
		if n._lift_door_phase==n.LiftDoorPhase.OPENING:
			break
		await physics_frame
	for i in 6:
		await physics_frame
	_check(absf(cabin.position.y+.24-25.0)<.005 and front_door.visible and front_door.scale.y>.05 and front_door.scale.y<.9
		and cabin.get_node("CabinDoorLeftShape").disabled and n._upper_landing_guard.collision_layer==1,
		"doors visibly retract only at landing while fixed shaft guard still protects the entry")
	await n.lift_arrived
	await physics_frame
	_trace(Vector3(-88,25,0),Vector3(-58,25,0),50,"lift exits directly onto race track")
	for side:String in ["Left","Right"]:
		_check(cabin.get_node("CabinDoor"+side+"Shape").disabled and not cabin.get_node("CabinDoor"+side).visible,"upper arrival opens cabin doors")
	_check(cast(Vector3(-83,12,0),Vector3(-88,12,0)).get("collider")==n.get_node("PortGlassLift/LowerLiftGateBody"),"lower entry remains closed while lift is upstairs")
	_check(await n.call_lift(false),"lift returns down")
	await physics_frame
	_trace(Vector3(-88,11,0),Vector3(-70,11,0),18,"lift exits onto port deck")
	_check(cast(Vector3(-83,12,0),Vector3(-88,12,0)).is_empty(),"lower entry reopens upon return")
	# Standalone scene tests do not instantiate main.gd, which registers
	# the game's movement actions. Install the same action names here.
	for action:StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"crouch",&"sprint",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	# Exercise the real player controller during a second trip.
	var walker:=preload("res://scripts/player.gd").new()
	root.add_child(walker)
	walker.global_position=cabin.to_global(Vector3(0,.26,0))
	for i in 12:
		await physics_frame
	_check(walker.is_on_floor(),"real passenger settles onto the cabin floor")
	_check(n.start_lift_for_player(walker) and walker.lift_passenger,"riding hands the position to the cabin-local controller")
	Input.action_press(&"move_right")
	_check(walker.lift_walk_wish().x>.9,"registered right action reaches passenger controller")
	for i in 90:
		await physics_frame
	Input.action_release(&"move_right")
	var right:=cabin.to_local(walker.global_position)
	_check(absf(right.x-n.LIFT_WALK_LIMIT.x)<.05 and absf(right.y-.29)<.02,"held lateral movement stops inside cabin wall")
	Input.action_press(&"move_forward")
	_check(walker.lift_walk_wish().z<-.9,"registered forward action reaches passenger controller")
	for i in 72:
		await physics_frame
	Input.action_release(&"move_forward")
	var forward:=cabin.to_local(walker.global_position)
	_check(absf(forward.x-right.x)<.02 and forward.z<right.z-1.5 and forward.z>=-n.LIFT_WALK_LIMIT.y-.02,"forward input walks independently while cabin rises")
	walker.directional_input_suspended=true
	Input.action_press(&"move_back")
	for i in 12:
		await physics_frame
	Input.action_release(&"move_back")
	_check(cabin.to_local(walker.global_position).is_equal_approx(forward),"modal input cannot move passenger")
	walker.directional_input_suspended=false
	if n.in_transit():
		await n.lift_arrived
	_check(not walker.lift_passenger and absf(walker.global_position.y-25.29+.24)<.12,"arrival returns ordinary locomotion on upper floor")
	walker.free()
	_check(n.find_child("*Stealth*",true,false)==null,"no stealth room or labels")
	for check: Array in [[&"ArrivalCheckpoint",&"hub"],[&"PortLanding",&"port_deck"],
		[&"TrackAccess",&"track"],[&"TrainingTutorial",&"tutorial"],
		[&"TrainingPlates",&"pressure_hall"],[&"TrainingFoundry",&"sentry_foundry"]]:
		_check(n.layout_zone(n.service_anchor(check[0]))==check[1],"service anchor zone "+str(check[0]))
	var existing_road:=Vector3(3,88,-5345)
	n.align_arrival_with(existing_road,PI)
	_check(n.to_global(n.ARRIVAL_FOOT).distance_to(existing_road)<.001,"real road anchor kept across the new ship transform")
	_check(n.layout_zone(n.service_anchor(&"TrainingTutorial"))==&"tutorial","new training coordinates remain correct after world rotation")
	if fails==0:
		print("TWIN KEELS PASS: open sky, distinct hulls, bidirectional ramp, gallery, three training bays, glass bridge, full track and returning lift")
	n.queue_free()
	await process_frame
	quit(int(fails>0))
