extends SceneTree
## Verify visual seats against the actual built units, not the old fixture coordinates.
const Hub:=preload("res://scenes/meridian_twin_keels.tscn")
var bad:=0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,note:String) -> void:
	if not ok:
		bad+=1
		printerr("CRACKSHOT MERIDIAN FIXTURE SEATS FAIL: ",note)

func _in(node:MeshInstance3D,space:Node3D) -> AABB:
	return space.global_transform.affine_inverse()*node.global_transform*node.get_aabb()

func _ray(hub:Node3D,start:Vector3,end:Vector3) -> Dictionary:
	return hub.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(hub.to_global(start),hub.to_global(end),1))

func _check_soft_edges(hub:Node3D) -> void:
	var labels:=["RecessedPortalJamb","RecessedPortalLintel","MuseumBridgeJamb","TutorialPortalJamb",
		"SharedRoomGlazingMullion","TrainingExteriorWindowSill","PortTrussOpeningTrim","BridgeLowerDeckTrim"]
	for label:String in labels:
		var parts:=hub.find_children(label+"*","MeshInstance3D",true,false)
		_check(not parts.is_empty(),"visual soften target exists: "+label)
		for part:MeshInstance3D in parts:
			if not part.has_meta(&"meridian_soft_edge"):
				continue
			var mesh:=part.mesh as ArrayMesh
			_check(mesh!=null and mesh.get_surface_count()==1 and mesh.get_faces().size()==144,
				"rounded trim retains one closed draw surface: "+String(part.name))
			if mesh==null:
				continue
			var arrays:=mesh.surface_get_arrays(0)
			var diagonals:=0
			for n:Vector3 in arrays[Mesh.ARRAY_NORMAL]:
				if maxf(absf(n.x),maxf(absf(n.y),absf(n.z)))<.95:
					diagonals+=1
			_check(diagonals>=8,"new geometry has blended normals across every corner: "+String(part.name))
		var base:=parts[0] as MeshInstance3D if not parts.is_empty() else null
		if base!=null:
			_check(base.has_meta(&"meridian_soft_edge"),"recognizable trim is opted into roundover: "+label)
	var arrival:=hub.get_node("StarboardArrival")
	var jambs:=arrival.find_children("RecessedPortalJamb*","MeshInstance3D",false,false)
	_check(jambs.size()==2 and jambs[0].mesh==jambs[1].mesh,"repeat jambs share cached geometry")
	for jamb:MeshInstance3D in jambs:
		var colliders:=arrival.find_children("RecessedPortalJambBody*","StaticBody3D",false,false)
		for body:StaticBody3D in colliders:
			if body.position.is_equal_approx(jamb.position):
				var shape:BoxShape3D=body.get_child(0).shape
				_check(shape.size.is_equal_approx(Vector3(.82,6.20,.92)) and
					jamb.mesh.get_aabb().size.is_equal_approx(shape.size) and jamb.basis.is_equal_approx(body.basis),
					"core portal clearance and box collider are untouched")
				break
	_check(hub.get_node("SkybridgeBelowTrack/BridgeDeck").mesh is BoxMesh and
		not arrival.get_node("IntegratedBowOverhang").has_meta(&"meridian_soft_edge"),
		"skybridge travel deck and structural roof retain square section")
	for pane:MeshInstance3D in hub.find_children("ContinuousTurquoiseGlazing*","MeshInstance3D",true,false):
		_check(pane.mesh is BoxMesh and not pane.has_meta(&"meridian_soft_edge"),"glass remains flat")

func _check_skyway_roundover(hub:Node3D) -> void:
	var tower:=hub.get_node("PortGlassLift")
	for label:String in ["LiftTowerPost","LiftFloorBand","LiftGateSideReturn","SkywayLiftCaptionRail"]:
		var colliders:=tower.find_children(label+"Body*","StaticBody3D",false,false)
		var fixtures:=tower.find_children(label+"*","MeshInstance3D",false,false)
		_check(not fixtures.is_empty() and colliders.size()==fixtures.size(),"all Skyway fixtures retain blockers: "+label)
		for part:MeshInstance3D in fixtures:
			var matching:=0
			for body:StaticBody3D in colliders:
				if body.transform.is_equal_approx(part.transform):
					var shape:=body.get_child(0).shape as BoxShape3D
					if shape!=null and part.get_aabb().size.is_equal_approx(shape.size):
						matching+=1
			_check(matching==1,"unchanged exact visual envelope and collision: "+String(part.name))
			_check(part.has_meta(&"meridian_soft_edge") and part.mesh.get_faces().size()==144,
				"visible Skyway steel has the shared rounded cross section: "+String(part.name))
	for label:String in ["CabinCornerLeft","CabinCornerRight","CabinDoorMeetingStileLeft","CabinDoorMeetingStileRight",
			"CabinDoorPocket","CabinDoorSillLeft","CabinDoorSillRight"]:
		var fixtures:=tower.find_children(label+"*","MeshInstance3D",true,false)
		_check(not fixtures.is_empty(),"cabin trim exists: "+label)
		for part:MeshInstance3D in fixtures:
			_check(part.has_meta(&"meridian_soft_edge") and part.mesh.get_faces().size()==144,
				"roundover follows the actual moving car or door: "+String(part.name))
	for label:String in ["UpperLiftGate","LowerLiftGate","FullHeightLiftGlass","OuterGlazing"]:
		var part:=tower.get_node(label) as MeshInstance3D
		_check(part.mesh is BoxMesh and not part.has_meta(&"meridian_soft_edge"),"Skyway glass stays flat: "+label)

func _run() -> void:
	var hub:=Hub.instantiate() as Node3D
	root.add_child(hub)
	await physics_frame
	await physics_frame
	_check_soft_edges(hub)
	_check_skyway_roundover(hub)
	var arrival:=hub.get_node("StarboardArrival")
	var lintel:=arrival.get_node("RecessedPortalLintel") as MeshInstance3D
	var seat:=arrival.get_node("RecessedPortalLightSeat") as MeshInstance3D
	var lens:=arrival.get_node("RecessedPortalLight") as MeshInstance3D
	var lb:=_in(lintel,hub)
	var sb:=_in(seat,hub)
	var db:=_in(lens,hub)
	_check(sb.end.y>lb.position.y and sb.end.y-lb.position.y<.02 and db.end.y>=sb.position.y,
		"central arrival lens is bonded to a fitted seat and lintel, not half a meter below")
	_check(not arrival.has_node("RecessedPortalLightSeatBody"),"pure trim adds no portal collision")
	for x:float in [85.,91.,97.]:
		var path:=_ray(hub,Vector3(x,13.0,82.0),Vector3(x,13.0,95.0))
		_check(path.is_empty(),"three established portal walking lanes remain unobstructed")
	var wings:=arrival.find_children("PortalWingLightSeat*","MeshInstance3D",false,false)
	_check(wings.size()==2,"both wing lamps now have physical looking roof seats")
	for parent_mesh:MeshInstance3D in wings:
		var length:float=(parent_mesh.mesh as BoxMesh).size.z
		var wing_lens:MeshInstance3D
		for candidate:MeshInstance3D in arrival.find_children("PortalWingLight*","MeshInstance3D",false,false):
			if not String(candidate.name).contains("Seat") and Vector2(candidate.position.x,candidate.position.z).distance_to(Vector2(parent_mesh.position.x,parent_mesh.position.z))<.001:
				wing_lens=candidate
		_check(wing_lens!=null and _in(wing_lens,hub).end.y>=_in(parent_mesh,hub).position.y,
			"each visible wing lens touches its real steel seat")
		for z:float in [-length*.498,0,length*.498]:
			for x:float in [-.105,.105]:
				var point:=hub.to_local(parent_mesh.to_global(Vector3(x,0,z)))
				var ray:=_ray(hub,point-Vector3.UP*.07,point+Vector3.UP*.11)
				_check(ray.get("collider")==arrival.get_node("IntegratedBowOverhangBody"),
					"whole wing bracket, including its outboard edge, lies under the actual roof")
	var museum:=hub.get_node("StarboardPanoramicMuseum") as Node3D
	# The former flat-roof displays have moved into the rebuilt panoramic
	# gallery. Check their present load paths without depending on old poses.
	var roof:=museum.get_node("ContinuousMuseumRoof") as MeshInstance3D
	var roof_box:=_in(roof,museum)
	var crossbeams:=museum.find_children("MuseumRoofCrossbeam*","MeshInstance3D",false,false)
	var stringers:=museum.find_children("MuseumLongitudinalRoofStringer*","MeshInstance3D",false,false)
	_check(crossbeams.size()==6 and stringers.size()==2,"the rebuilt museum has six crossbeams and two longitudinal stringers")
	for beam:MeshInstance3D in crossbeams:
		var bounds:=_in(beam,museum)
		_check(absf(bounds.end.y-roof_box.position.y)<.002 and bounds.size.x>=roof_box.size.x-.5,
			"crossbeam meets the continuous roof underside across the gallery")
		for stringer:MeshInstance3D in stringers:
			_check(bounds.intersects(_in(stringer,museum)),"longitudinal stringer intersects every structural crossbeam")
	for stringer:MeshInstance3D in stringers:
		var bounds:=_in(stringer,museum)
		_check(bounds.position.y<roof_box.position.y and bounds.end.y>roof_box.position.y,
			"longitudinal stringer seats into the roof rather than floating")
	var shelves:=museum.find_children("FittedExhibitShelf*","MeshInstance3D",false,false)
	var supports:=museum.find_children("ExhibitShelfSupport*","MeshInstance3D",false,false)
	_check(shelves.size()==7 and supports.size()==14,"seven fitted display shelves retain two supports each")
	for shelf:MeshInstance3D in shelves:
		var shelf_bounds:=_in(shelf,museum)
		var matching:=0
		for support:MeshInstance3D in supports:
			var bounds:=_in(support,museum)
			if bounds.position.z<shelf_bounds.position.z or bounds.end.z>shelf_bounds.end.z:
				continue
			if bounds.position.x<shelf_bounds.position.x or bounds.end.x>shelf_bounds.end.x:
				continue
			_check(absf(bounds.end.y-shelf_bounds.position.y)<.002 and absf(bounds.position.y-11.0)<.02,
				"fitted shelf support reaches its deck and shelf without a gap")
			matching+=1
		_check(matching==2,"each shelf has two supports inside its footprint")
	var exhibit:=museum.get_node("FieldUtilityExhibit") as Node3D
	var leg_support:=exhibit.find_children("UtilityShelfLeg*","MeshInstance3D",false,false)
	var shelf_box:=_in(exhibit.get_node("UtilityShelf"),exhibit)
	_check(leg_support.size()==2,"both fitted display legs still exist")
	for leg:MeshInstance3D in leg_support:
		var box:=_in(leg,exhibit)
		_check(absf(box.position.y)<.001 and box.end.y>shelf_box.position.y and box.end.y-shelf_box.position.y<.03,
			"utility case rests on the floor and both feet actually reach the shelf")
	var back:=_in(exhibit.get_node("UtilityBackboard"),exhibit)
	var display_lamp:=_in(exhibit.get_node("UtilityDisplayLight"),exhibit)
	_check(display_lamp.end.x>back.position.x and display_lamp.end.x-back.position.x<.015,
		"gallery display light touches its upright rather than floating ahead of it")
	var flash:=exhibit.get_node("FlashlightExhibit") as Node3D
	var plinth:=_in(flash.get_node("PresentationPlinth"),flash)
	var saddles:=flash.find_children("FlashlightCradle*","MeshInstance3D",false,false)
	_check(saddles.size()==2,"flashlight has two separate real seat brackets")
	for part:MeshInstance3D in flash.find_children("Flashlight*","MeshInstance3D",false,false):
		if not String(part.name).begins_with("FlashlightCradle"):
			_check(_in(part,flash).position.y>plinth.end.y,
				"%s does not penetrate the presentation surface"%part.name)
	for id:String in ["FlashlightBezel","FlashlightBody"]:
		var sample:=_in(flash.get_node(id),flash)
		var attached:=false
		for bottom:MeshInstance3D in saddles:
			var contact:=_in(bottom,flash)
			attached=attached or (sample.position.x<contact.get_center().x and sample.end.x>contact.get_center().x
				and absf(contact.position.y-plinth.end.y)<.002 and absf(contact.end.y-sample.position.y-.004)<.002)
		_check(attached,"actual %s radius has a plinth-to-specimen support"%id)
	# The caption plaques are attached to the visitor-facing vertical
	# plinth edge, not placed on its horizontal specimen deck. Verify their
	# shallow mounting overlap separately from the equipment floor contact.
	for name_:String in ["FlashlightExhibit","OpticsExhibit","RadioExhibit"]:
		var bay:=exhibit.get_node(name_) as Node3D
		var base:=_in(bay.get_node("PresentationPlinth"),bay)
		var plaque:=_in(bay.get_node("UtilityCaptionPlaque"),bay)
		var caption:=bay.get_node("UtilityCaption") as Label3D
		_check(plaque.position.x<base.position.x and plaque.end.x>base.position.x
			and plaque.end.x-base.position.x<.025
			and plaque.position.y>=base.position.y and plaque.position.y<base.end.y
			and plaque.end.y>base.end.y
			and plaque.position.z>=base.position.z and plaque.end.z<=base.end.z,
			"caption plaque fits the vertical plinth edge: "+name_)
		_check(caption.position.x<plaque.position.x and absf(caption.position.x-plaque.position.x)<.02
			and absf(caption.position.y-plaque.get_center().y)<.001,
			"caption sits just outside its visitor-facing plaque: "+name_)
		if name_=="FlashlightExhibit":
			continue # The separate cradle checks above cover its raised specimen.
		var supported:=false
		var top:=base.end.y
		for model:MeshInstance3D in bay.find_children("*","MeshInstance3D",true,false):
			if model.name in [&"PresentationPlinth",&"UtilityCaptionPlaque"]:
				continue
			var bounds:=_in(model,bay)
			supported=supported or absf(bounds.position.y-top)<.002
			_check(bounds.position.y>=top-.002,"%s/%s does not clip its display deck" % [name_,model.name])
		_check(supported,"adjacent display already has true floor contact: "+name_)
	for glow:MeshInstance3D in museum.find_children("MuseumCrossbeamDiffuser*","MeshInstance3D",false,false):
		var light:=_in(glow,hub)
		var center:=light.get_center()
		# Sample the solid lens at its center and the supporting crossbeam
		# beside the narrow lens, still inside the beam's 54 cm depth.
		var lens_hit:=_ray(hub,Vector3(center.x,light.position.y-.05,center.z),
			Vector3(center.x,light.end.y+.04,center.z))
		_check(not lens_hit.is_empty() and String(lens_hit.collider.name).begins_with("MuseumCrossbeamDiffuserBody")
			and absf(hub.to_local(lens_hit.position).y-light.position.y)<.005,"ceiling diffuser has its own fitted collision")
		for offset:float in [-.17,.17]:
			var brace:=_ray(hub,Vector3(center.x,light.position.y-.05,center.z+offset),
				Vector3(center.x,light.end.y+.04,center.z+offset))
			_check(not brace.is_empty() and String(brace.collider.name).begins_with("MuseumRoofCrossbeamBody")
				and hub.to_local(brace.position).y<light.end.y and light.end.y-hub.to_local(brace.position).y<.01,
				"ceiling diffuser rests inside its actual overhead structural brace at "+str(center.z))
	if bad==0:
		print("CRACKSHOT MERIDIAN FIXTURE SEATS PASS: hung lights seated, instruments and shelf physically fitted, routes retained")
	quit(int(bad>0))
