extends SceneTree
# Shared probes for geometry-dependent checks. Each inherited workflow
# entry still enforces its own actual physical or material contract.
const Arena := preload("res://scripts/arena.gd")
var bad := 0
func _expect(ok:bool,label:String) -> void:
	if not ok:
		bad+=1
		printerr("MERIDIAN LAYOUT CHECK FAIL: ",label)
func _ray(hub:Node3D,a:Vector3,b:Vector3) -> Dictionary:
	var r:=PhysicsRayQueryParameters3D.create(hub.to_global(a),hub.to_global(b),1)
	return hub.get_world_3d().direct_space_state.intersect_ray(r)
func _floor(hub:Node3D,p:Vector3) -> bool:
	var query:=PhysicsRayQueryParameters3D.create(hub.to_global(p+Vector3.UP*.35),hub.to_global(p-Vector3.UP*.35),1)
	var excluded:Array[RID]=[]
	# At an exact coplanar hull/deck edge, the ray can return the sloped
	# hull triangle rather than the deck. Require real upward support at
	# the same elevation; never ignore an obstruction above the floor.
	for attempt in 4:
		query.exclude=excluded
		var hit:=hub.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or absf(hub.to_local(hit.position).y-p.y)>=.03:
			printerr("Floor witness at ",p,": ",hit)
			return false
		if (hit.normal as Vector3).y>.98:
			return true
		excluded.append(hit.rid)
	printerr("No horizontal support at ",p," after coincident face checks")
	return false
func _run_mode(which:String, prefix:String) -> void:
	var arena:=Arena.new()
	root.add_child(arena)
	arena.build()
	arena.set_ai_active(false)
	var base:Node3D=arena.open_world.base
	var hub:Node3D=base._new_hub
	await physics_frame
	await physics_frame
	_expect(is_instance_valid(hub),"actual runtime uses replacement hub")
	match which:
		"side_portal":
			for x in range(-71,72,2):
				for z:float in [-3.3,0.0,3.3]:
					_expect(_floor(hub,Vector3(float(x),11,z)),"continuous solid portal/bridge floor at "+str([x,z]))
			for z:float in [-50,30]:
				_expect(_ray(hub,Vector3(2,11.2,z),Vector3(2,10.9,z)).is_empty(),"no remnant deck fills the intended gap between keels")
			for z:float in [-3.0,0,3.0]:
				_expect(_ray(hub,Vector3(-71,12,z),Vector3(71,12,z)).is_empty(),"no obsolete portal wall blocks travel")
		"training_guides":
			var lenses:=0
			var lips:=0
			var longer_lenses:=0
			var longer_lips:=0
			var root_guide:=hub.get_node("KeelRouteGuideLenses")
			for piece:Node in root_guide.get_children():
				if not piece is MeshInstance3D:
					continue
				var b:=piece.mesh as BoxMesh
				var east:bool=piece.position.x>0.0
				if east:
					var start:float=piece.position.z-b.size.z*.5
					var finish:float=piece.position.z+b.size.z*.5
					_expect(absf(start-23.0)<.001 and absf(finish-67.0)<.001,"extended paired lights and lips preserve the bow endpoint")
				if str(piece.name).begins_with("RecessedRouteLens"):
					longer_lenses+=int(east)
					lenses+=1
					_expect(piece.material_override==base.floor_guide_material(&"floor_guide_amber"),"guide uses the actual Amber day/night material")
					_expect(b.size.y<.04 and piece.position.y+b.size.y*.5<11.04,"lens stays shallow")
					for t:float in [-.47,0.0,.47]:
						_expect(_floor(hub,Vector3(piece.position.x,11,piece.position.z+b.size.z*t)),"training guide never replaces solid flooring")
				elif str(piece.name).begins_with("RecessedRouteLip"):
					lips+=1
					longer_lips+=int(east)
					_expect(piece.material_override==base.floor_guide_material(&"floor_guide_lip"),"same steel bezel recipe")
			_expect(lenses==8 and lips==lenses*2,"paired bezels on every hub/training direction")
			_expect(longer_lenses==2 and longer_lips==4 and root_guide.find_children("*","StaticBody3D",true,false).is_empty(),
				"only the marked pair and their four visual lips extend; the deck remains the collision owner")
			_expect(_floor(hub,Vector3(95.1,11,36.106)),"marked recessed lens now spans its exact live deck location")
		"carrier":
			for name_:String in ["PortKeel","StarboardKeel"]:
				var wing:=hub.get_node_or_null(name_)
				_expect(is_instance_valid(wing) and wing.has_node("ChamferedPlating") and wing.has_node("ShadowChine"),"two detailed independent keel sections")
			_expect(base.find_child("CarrierSkin",true,false)==null,"no legacy structural collision behind new station")
			for z:float in [-70,0,67]:
				for side:float in [-1.,1.]:
					_expect(_floor(hub,Vector3(side*80,11,z)),"continuous supporting deck on both platforms")
			_expect(_ray(hub,Vector3(0,75,56),Vector3(0,25.2,56)).get("collider")==hub.get_node("OpenSkyCircularTrack/RetractableTrackDomeBody"),"only the new retractable glazing encloses the raceway")
			var highest:float=0.0
			for side:float in [-1.,1.]:
				for x:float in [67,84,104,115]:
					for z in range(-95,91,10):
						var p:=hub.to_global(Vector3(x*side,3.,float(z)))
						var terrain:float=arena.open_world.height_at(arena.open_world._map(p))
						highest=maxf(highest,terrain)
						_expect(p.y-terrain>1.2,"actual lower keel clears terrain ridge")
			print("World terrain high sample: ",highest)
		"link_identity":
			var counts:Dictionary={}
			var sign_z:Dictionary={}
			for label:Node in hub.get_node("KeelWayfinding").get_children():
				if label is Label3D:
					var key:String=label.text
					counts[key]=counts.get(key,0)+1
					sign_z[key]=label.position.z
					_expect(label.font.get_string_size(label.text).x*label.pixel_size<9.3 if label.font!=null else label.pixel_size>0.0,"mounted label stays on fitted plate")
			for title:String in ["MERIDIAN","SKYWAY ELEVATOR","COMBAT SIM / LIVE DRILL","TARGET PRACTICE","COMBAT SIM / TUTORIAL"]:
				_expect(counts.get(title,0)==1,"one unambiguous physical "+title+" sign")
			_expect(not counts.has("MUSEUM"),"the unsupported museum sign is removed from the shared approach")
			var boards := hub.get_node("KeelWayfinding").find_children("PhysicalSignBacking*","MeshInstance3D",false,false)
			_expect(boards.size()==5,"exactly the other five original boards remain")
			for board: MeshInstance3D in boards:
				_expect(board.position.distance_to(Vector3(91,16.75,36.15))>1.0,"no leftover backing at the floating museum sign")
			for retired:String in ["STEALTH","PRESSURE HALL","SENTRY FOUNDRY","TUTORIAL"]:
				_expect(not counts.has(retired),"no retired signage: "+retired)
			for pair:Array in [["COMBAT SIM / LIVE DRILL",36.4],["TARGET PRACTICE",-33.6],["COMBAT SIM / TUTORIAL",61.4]]:
				_expect(absf(float(sign_z.get(pair[0],INF))-pair[1])<.25,"sign mounted at the correct physical entrance: "+pair[0])
			for side:float in [-1.0,1.0]:
				for dx:float in [-.08,0.0,.08]:
					_expect(_floor(hub,Vector3(side*(66.0+dx),11,0)),"sign placement does not interrupt shared threshold floor "+str([side,dx]))
			var port:=hub.get_node("PortTraining")
			_expect(port.find_children("TutorialLinkJamb*","StaticBody3D",false,false).is_empty() and port.find_children("PressureHallLinkJamb*","StaticBody3D",false,false).is_empty(),"both inboard partitions removed")
			_expect(not port.get_node("CombatSimConnection").has_node("LinkWallBody"),"marked link partition removed")
			# Archived build 402 wall report: reproduce the marked direction
			# in station-local metres, not just a generic node-name check.
			_expect(_ray(hub,Vector3(-96.59,12.56,47.63),Vector3(-101.79,12.56,47.71)).is_empty(),"recorded connector wall passage remains clear")
			# Archived build 402 Foundry report: inspect the actual room
			# furnishings and mannequin layout separately from the Tutorial.
			var foundry:Node3D=arena.foundry_room
			var crates:=foundry.find_children("Reinforced cargo cube*","StaticBody3D",false,false)
			_expect(crates.size()==3,"Foundry contains three solid cargo obstacles")
			for crate:Node in crates:
				var solid:=crate as StaticBody3D
				var shape:=solid.get_child(0) as CollisionShape3D
				var art:=solid.get_child(1) as MeshInstance3D
				_expect(shape!=null and shape.shape is ConvexPolygonShape3D and art!=null and art.mesh is ArrayMesh,"Foundry cargo has fitted visible and collision geometry")
			var placements:Array[Vector2]=[]
			for mannequin:CharacterBody3D in arena.enemies:
				var local:Vector3=foundry.to_local(mannequin.global_position)
				placements.append(Vector2(local.x,local.z))
			_expect(placements.size()==10,"all ten Foundry mannequins present")
			for i in placements.size():
				for j in range(i+1,placements.size()):
					_expect(placements[i].distance_to(placements[j])>3.0,"Foundry mannequins are spatially distinct")

			for x:float in [-104.0,-98.0,-90.0]:
				var roof_hit:=_ray(hub,Vector3(x,17,47.5),Vector3(x,18.5,47.5))
				_expect(not roof_hit.is_empty() and String(roof_hit.collider.name).begins_with("LinkRoof"),"roof gap closed")
			for z:float in [46.0,49.0]:
				_expect(_ray(hub,Vector3(-94,12.2,z-.5),Vector3(-94,12.2,z+.5)).is_empty(),"shared opening clear")
			var entry_hit:=_ray(hub,Vector3(-85.8,13.0,35),Vector3(-88.2,13.0,35))
			_expect(not entry_hit.is_empty() and String(entry_hit.collider.name).begins_with("SharedRoomEntryInfill"),"redundant opening glazed")
			var gap_hit:=_ray(hub,Vector3(-85.8,13.0,47.5),Vector3(-88.2,13.0,47.5))
			_expect(not gap_hit.is_empty() and String(gap_hit.collider.name).begins_with("LinkEntryInfill"),"gap between room fronts closed")
	arena.queue_free()
	await process_frame
	if bad==0:
		print("CRACKSHOT "+prefix+" PASS: verified the actual twin-keel runtime geometry")
	quit(int(bad>0))
