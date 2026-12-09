extends SceneTree
const RAMP_BASE := preload("res://scripts/meridian_base.gd")

const Game := preload("res://main.tscn")
const Stream := preload("res://scripts/playtest_stream.gd")
const Base := preload("res://scripts/meridian_base.gd")
const Q := preload("res://scripts/meridian_quarters.gd")
const Bike := preload("res://scripts/motorcycle_presentation.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		printerr("MERIDIAN QUARTERS FAIL: ",detail)
		failed += 1

func ray(base: Node3D,start: Vector3,end: Vector3) -> Dictionary:
	return base.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(base._quarters.to_global(start),base._quarters.to_global(end),1))

func distinct_geometry(issued: Mesh,super_mesh: Mesh) -> bool:
	if issued.get_surface_count()!=super_mesh.get_surface_count():
		return true
	for surface in issued.get_surface_count():
		if issued.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]!=super_mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			return true
	return false

func bike_bounds(bike: Node3D,coordinate_space: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for part: MeshInstance3D in bike.find_children("*","MeshInstance3D",true,false):
		var local_bounds := coordinate_space.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		result = local_bounds if first else result.merge(local_bounds)
		first = false
	return result

func _check_bow_furnishing_footprints(hub:Node3D,rooms:Node3D) -> void:
	var windows:Array[MeshInstance3D]=[]
	for pane in hub.get_node("StarboardArrival").find_children("HubGlazedWing*","MeshInstance3D",false,false):
		windows.append(pane as MeshInstance3D)
	for name_:String in ["PortPortalTransom","PortalGlazingReturn"]:
		windows.append(hub.get_node("StarboardArrival/"+name_) as MeshInstance3D)
	var checked:Dictionary={}
	var feet:=0
	var floor_clear:=true
	var hull_clear:=true
	for solid:CollisionShape3D in rooms._rack.get_children():
		var shape:=solid.shape as BoxShape3D
		var match_fixture:=""
		for fixture:String in ["Armory","CrewBunk","MeridianJukebox","GearDisplay"]:
			var at:Vector3=rooms.get_node(fixture).position
			if absf(solid.position.z-at.z)<1.45 and absf(solid.position.x-at.x)<(3.55 if fixture in ["Armory","GearDisplay"] else 1.28):
				match_fixture=fixture
				break
		if match_fixture.is_empty():
			continue
		checked[match_fixture]=true
		if match_fixture=="Armory" and absf(solid.position.y-shape.size.y*.5-Q.DECK_Y)<.001:
			feet+=1
		for sx:float in [-1.0,1.0]:
			for sz:float in [-1.0,1.0]:
				var corner:=solid.to_global(Vector3(sx*shape.size.x*.5,-shape.size.y*.5,sz*shape.size.z*.5))
				var on_deck:=hub.to_local(corner)
				on_deck.y=hub.DECK_Y
				var down:=PhysicsRayQueryParameters3D.create(hub.to_global(on_deck+Vector3.UP*.13),hub.to_global(on_deck-Vector3.UP*.11),1,[rooms._rack.get_rid()])
				var floor:=hub.get_world_3d().direct_space_state.intersect_ray(down)
				floor_clear=floor_clear and not floor.is_empty() and String(floor.collider.name)=="FlightDeckBody"
				for window:MeshInstance3D in windows:
					var local:=window.to_local(corner)
					# Use the constructed envelope, including the asymmetric miter.
					var window_bounds:=window.get_aabb()
					if local.z>window_bounds.position.z-.18 and local.z<window_bounds.end.z+.18:
						var inward:float=signf(window.to_local(hub.to_global(Vector3(91,14,70))).x)
						var glass_face:float=window_bounds.end.x if inward>0.0 else -window_bounds.position.x
						hull_clear=hull_clear and local.x*inward>glass_face+.22
	check(checked.size()==4 and floor_clear,"all four moved bow furnishing footprints are over the actual FlightDeck collider")
	check(hull_clear,"corners of the moved displays and pod clear the actual angled glazing")
	check(feet==2,"both armory feet sit on deck beneath the preserved display rows")

func _check_fitted_nameplate(parent:Node3D,plate_name:String,caption:String) -> void:
	var plate:=parent.get_node_or_null(plate_name) as MeshInstance3D
	var label:Label3D=null
	for item:Label3D in parent.find_children("*","Label3D",false,false):
		if item.text==caption:
			label=item
			break
	check(plate!=null and label!=null,"physical caption plaque exists: "+caption)
	if plate==null or label==null:
		return
	var bounds:=plate.transform*plate.get_aabb()
	var extent:=SignFit.dimensions(label)
	check(absf(label.position.x-plate.position.x)+extent.x*.5<bounds.size.x*.5 and
		absf(label.position.y-plate.position.y)+extent.y*.5<bounds.size.y*.5 and
		label.position.z<bounds.position.z and not label.double_sided and
		label.basis.z.dot(Vector3.FORWARD)>.999,
		"caption fits the visible face of "+plate_name)

func _check_gear_display_lighting(rooms: Node3D) -> void:
	var wall := rooms.get_node("GearDisplay")
	var frame := wall.get_node("Frame") as MeshInstance3D
	var baked := rooms.get_node("FurnishingGeometry") as MeshInstance3D
	var frame_box := frame.transform*frame.get_aabb()
	var frame_vertices := PackedVector3Array()
	for surface in baked.mesh.get_surface_count():
		if baked.mesh.surface_get_material(surface)==frame.material_override:
			frame_vertices=baked.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var lights := []
	var seats := []
	for node: MeshInstance3D in wall.find_children("Reward*Light*","MeshInstance3D",false,false):
		if String(node.name).contains("Seat"):
			seats.append(node)
		else:
			lights.append(node)
	check(lights.size()==5 and seats.size()==5,"all five display lamps have matching recessed mounts")
	if seats.is_empty():
		return
	var matched := 0
	for light: MeshInstance3D in lights:
		var light_box := light.transform*light.get_aabb()
		for seat: MeshInstance3D in seats:
			if Vector2(light.position.x,light.position.y).distance_to(Vector2(seat.position.x,seat.position.y))>.001:
				continue
			matched += 1
			var mount_box := seat.transform*seat.get_aabb()
			var authored: PackedVector3Array=seat.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var witness:=baked.to_local(seat.to_global(authored[0]))
			var wired := false
			for vertex: Vector3 in frame_vertices:
				if vertex.distance_squared_to(witness)<.00000025:
					wired = true
					break
			check(mount_box.intersects(light_box) and mount_box.intersects(frame_box) and mount_box.position.z>=-.520
				and wired and seat.is_queued_for_deletion(),"each lamp mount bridges the frame gap within the existing fixture and baked draw")
	check(matched==5,"matching display mounts are centered on the original lamps")
	print("MERIDIAN DISPLAY LAMP MOUNTS: ",matched)

func _check_fixed_furnishing_headers(rooms: Node3D, player: CharacterBody3D) -> void:
	var jukebox := rooms.get_node("MeridianJukebox") as Node3D
	var gear := rooms.get_node("GearDisplay") as Node3D
	# Short sweeps end before reaching the original cabinet or rack,
	# so a result cannot come from their larger existing collision shapes.
	for x: float in [-.19,0.,.19]:
		var start := Transform3D(player.global_basis,jukebox.to_global(Vector3(x,.025,-1.06)))
		var delta := jukebox.global_basis*Vector3(0,0,.276)
		var hit := KinematicCollision3D.new()
		check(player.test_move(start,delta,hit,.001) and hit.get_collider()==rooms._rack,
			"standing player capsule meets the projecting jukebox title, not just the cabinet behind it")
	for x: float in [-1.6,0.,1.6]:
		var start := Transform3D(player.global_basis,gear.to_global(Vector3(x,2.163,-.95)))
		var delta := gear.global_basis*Vector3(0,0,.36)
		var hit := KinematicCollision3D.new()
		check(player.test_move(start,delta,hit,.001) and hit.get_collider()==rooms._rack,
			"an airborne player capsule cannot pass through the exposed gear-display header")
	var approach := jukebox.to_global(Vector3(0,.025,-1.1))
	var aisle_start := Transform3D(player.global_basis,jukebox.to_global(Vector3(-.85,.025,-1.1)))
	check(rooms.can_use_jukebox(approach)
		and not player.test_move(aisle_start,jukebox.global_basis*Vector3(1.7,0,0),null,.001),
		"the normal cabinet activation point and lateral aisle stay clear")


func _run() -> void:
	var base:=Base.new()
	base.position=Vector3(19,3,-17)
	base.rotation.y=PI
	root.add_child(base)
	base.build(Callable())
	_check_gear_display_lighting(base.get_node("MeridianQuarters"))
	await physics_frame
	await physics_frame
	var hub:Node3D=base._new_hub
	for height:float in [12.2,13.2]:
		var side:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(107,height,70)),hub.to_global(Vector3(111,height,70)),1)
		check(not hub.get_world_3d().direct_space_state.intersect_ray(side).is_empty(),"rebuilt atrium glazing blocks passage at two walking heights")
	var rooms: Node3D = base.get_node("MeridianQuarters")
	check(base.find_children("*AtriumFittedSeating*","MeshInstance3D",false,false).is_empty(),
		"remove repeated seating meshes")
	check(rooms.has_node("CrewBunk") and rooms.has_node("Armory") and rooms.has_node("GearDisplay"),
		"charging pod, armory and gear are distinct visible furnishing groups")
	check(not rooms.has_node("BasinSurveyTable"),"only the marked noninteractive survey table is absent")
	var exhibit:=rooms.get_node_or_null("MeridianJukebox/ApolloSoyuzDisplay") as Node3D
	check(exhibit!=null,"the Apollo–Soyuz exhibit is mounted on the physical jukebox")
	_check_fitted_nameplate(rooms.get_node("MeridianJukebox"),"JukeboxNameplate","JUKEBOX")
	if exhibit!=null:
		_check_fitted_nameplate(exhibit,"MiniatureNameplate","APOLLO–SOYUZ")
	if exhibit!=null:
		var miniature:=exhibit.get_node("DockedMiniature") as Node3D
		var orbital:=miniature.get_node_or_null("FittedSoyuzOrbitalShell") as MeshInstance3D
		check(miniature.scene_file_path=="res://art/apollo_soyuz/soyuz_apollo.glb"
			and miniature.find_children("*","MeshInstance3D",true,false).size()==17 and orbital!=null,
			"live exhibit retains all 16 meshes from Lenda's imported asset plus one localized orbital shell")
		if orbital!=null:
			var skin:=orbital.mesh.surface_get_material(0) as BaseMaterial3D
			var original:=miniature.find_child("Soyuz_3",true,false) as MeshInstance3D
			check(skin!=null and skin.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and skin==original.get_active_material(0)
				and orbital.mesh.get_aabb().position.x> -5.5 and orbital.mesh.get_aabb().end.x<6.4,
				"only the intended axial gap receives fitted opaque material from the supplied orbital hull")
			var faces:=orbital.mesh.get_faces()
			var continuous:=true
			for x:float in [-5.0,-3.0,-1.0,0.0,2.0,3.0,4.1,5.1,5.9]:
				for angle_step in 8:
					var angle:=TAU*(float(angle_step)+.11)/8.0
					var outward:=Vector3(0,cos(angle),sin(angle))
					var hit_shell:=false
					for k in range(0,faces.size(),3):
						if Geometry3D.ray_intersects_triangle(Vector3(x,0,0)+outward*7.0,-outward,faces[k],faces[k+1],faces[k+2])!=null:
							hit_shell=true
							break
					continuous=continuous and hit_shell
			check(continuous,"the reported front and reverse views and six other azimuths have no daylight holes through the fitted sections")
		var bounds:=bike_bounds(miniature,exhibit)
		var soyuz:=miniature.find_child("Soyuz_2",true,false) as MeshInstance3D
		var adapter:=miniature.find_child("Cylinder_021_0_002",true,false) as MeshInstance3D
		check(bounds.size.x>.69 and bounds.size.x<=.781 and bounds.size.z<=.451 and bounds.size.y<.30
			and absf(bounds.get_center().x)<.002 and absf(bounds.get_center().z)<.002,
			"actual imported sculpture fits horizontally inside the cabinet top")
		check(soyuz!=null and adapter!=null,"both docked model parts survived import")
		if soyuz!=null and adapter!=null:
			var adapter_bounds:=exhibit.global_transform.affine_inverse()*adapter.global_transform*adapter.get_aabb()
			var soyuz_bounds:=exhibit.global_transform.affine_inverse()*soyuz.global_transform*soyuz.get_aabb()
			check(absf(adapter_bounds.end.x-soyuz_bounds.position.x)<.013,"the supplied craft meets the adapter without a visible gap "+str([adapter_bounds,soyuz_bounds]))
		var contact := exhibit.get_node_or_null("ApolloSoyuzDisplayContact") as StaticBody3D
		check(exhibit.has_node("PedestalFoot") and exhibit.has_node("ApolloCradle") and exhibit.has_node("SoyuzCradle")
			and contact!=null and contact.get_child_count()==7,"pedestal, mount and miniature are fixed display solids")
		var space := exhibit.get_world_3d().direct_space_state
		var mini_top := PhysicsRayQueryParameters3D.create(
			exhibit.to_global(bounds.get_center()+Vector3.UP*.30),exhibit.to_global(bounds.get_center()),1)
		var pedestal_lip := PhysicsRayQueryParameters3D.create(
			exhibit.to_global(Vector3(.42,.019,-.37)),exhibit.to_global(Vector3(.42,.019,-.22)),1)
		check(contact!=null and space.intersect_ray(mini_top).get("collider")==contact,
			"the actual tabletop miniature contact blocks a downward ray")
		check(contact!=null and space.intersect_ray(pedestal_lip).get("collider")==contact,
			"the pedestal lip blocks a ray independently from the cabinet envelope")
		check(rooms.can_use_jukebox(rooms.to_global(Q.JUKEBOX_SITE+Vector3(0,0,-1.1))),"front of the jukebox remains accessible")
	var silhouette := rooms.get_node("FurnishingGeometry") as MeshInstance3D
	check(silhouette.mesh.get_surface_count()<=9,"static furniture including display light remains within nine material batches")
	# Both obsolete entrances now carry directions rather than hidden
	# teleports. Test the live captions and the backing in the baked mesh.
	var wayfinding := rooms.find_children("WorkshopLiftWayfinding*","Node3D",false,false)
	check(wayfinding.size()==2 and not rooms.has_node("MaterialMuseumEntrance") and not rooms.has_node("ModelMuseumEntrance"),
		"the two old gallery locations now host only lift directions")
	for signpost: Node3D in wayfinding:
		var captions := signpost.find_children("*","Label3D",false,false)
		check(captions.size()==1,"each wayfinding post has exactly one live caption")
		if captions.size()!=1:
			continue
		var caption := captions[0] as Label3D
		var extent := SignFit.dimensions(caption)
		check(caption.text=="WORKSHOP LIFT  /  PORT DECK" and extent.x<=2.661 and extent.y<=.351
			and not caption.double_sided and not caption.no_depth_test,"the exact lift direction fits its physical plaque")
		var faces_found := [false,false]
		var panel_center: Vector3 = signpost.position+Vector3(0,2.16,0)
		for surface in silhouette.mesh.get_surface_count():
			var points: PackedVector3Array = silhouette.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in points:
				var p := vertex-panel_center
				if absf(p.x)>1.45 or absf(p.x)<1.0 or absf(p.y)>.27:
					continue
				faces_found[0] = faces_found[0] or absf(p.z-.07)<.001
				faces_found[1] = faces_found[1] or absf(p.z+.07)<.001
		check(faces_found.all(func(face): return face),"both sides of the direction plaque are in the static furniture batch")
		check(caption.basis.z.dot(Vector3.BACK)>.999 and caption.position.z>.071 and caption.position.z<.09,
			"the caption faces the hall from just outside the opaque plaque")
	# The old table was baked into the shared static mesh. A missing group
	# alone would not establish that the furniture and screen contours are gone.
	var table_footprint := AABB(Vector3(-14.89,8.99,-16.83),Vector3(3.98,1.48,1.62))
	for surface in silhouette.mesh.get_surface_count():
		var vertices: PackedVector3Array = silhouette.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			if table_footprint.has_point(vertex):
				check(false,"no old survey table or contour remains in the furnishing mesh")
				break
	check(rooms._slots.size()==10 and not is_instance_valid(rooms._bike),"new game has no displayed rewards")
	var light_surfaces := 0
	for surface in silhouette.mesh.get_surface_count():
		if silhouette.mesh.surface_get_material(surface)==rooms._display_light:
			light_surfaces+=1
	check(light_surfaces==1 and rooms._display_light.emission_enabled,"white display strips batch into one emissive surface")
	for door: Vector3 in rooms._museum_doors:
		for depth: float in [1.36,.5,0.,-.38,-1.72,-2.70,-3.25]:
			var old_path: Vector3 = rooms.to_global(door+Vector3(0,.08,depth))
			check(rooms.museum_at(old_path)==-1 and rooms.museum_corridor_at(old_path)==-1 and rooms.museum_crossing_at(old_path)==-1,
				"no obsolete workshop trigger remains at the former approach or crossing")
	check(rooms.museum_at(rooms.to_global(Vector3(0,9,0)))==-1,"no remote museum activation")
	var wall_mirrors = rooms._wall_mirrors
	check(wall_mirrors._panels.size()==2 and not is_instance_valid(wall_mirrors._view),"two panels share a lazy reflection target")
	var window: MeshInstance3D
	for child in hub.get_node("StarboardArrival").find_children("HubGlazedWing*","MeshInstance3D",false,false):
		var pane := child as MeshInstance3D
		if pane.position.x>91.0:
			window=pane
			break
	check(is_instance_valid(window),"starboard glazing is available for retained mirrors")
	if is_instance_valid(window):
		var pane_size: Vector3 = window.get_meta(&"glazing_datum_size",Vector3.ZERO)
		var pane_bounds := window.get_aabb()
		check(pane_size.z>0.0 and absf(pane_size.x-pane_bounds.size.x)<.002 and absf(pane_size.y-pane_bounds.size.y)<.002,"fitted glazing publishes a valid nominal mounting datum")
		var centers: Array[Vector3] = []
		for mirror_index in 2:
			var mount := wall_mirrors.get_node("AtriumMirror%d"%mirror_index) as Node3D
			var local_center := window.to_local(mount.global_position)
			centers.append(local_center)
			check(mount.global_basis.z.dot(-window.global_basis.x)>.999,"mirror faces inward along the actual sloping window")
			check(absf(local_center.x-pane_bounds.position.x+.0445)<.003,"frame is flush with the actual glass face instead of intersecting it")
			check(absf(local_center.z)+2.465<pane_size.z*.5 and absf(local_center.y)+1.265<pane_size.y*.5,"the full mirror frame fits the glazing envelope")
		check(centers[0].distance_to(centers[1])>5.0,"retained mirrors remain separate")
	var panel: MeshInstance3D = wall_mirrors._panels[0]
	var observer := panel.global_position+panel.global_basis.z*3.0
	wall_mirrors.tick(.1,observer,true)
	check(wall_mirrors._active==0 and is_instance_valid(wall_mirrors._camera),"nearest facing panel activates the shared reflection")
	check(wall_mirrors._camera.global_position.is_equal_approx(panel.global_position-panel.global_basis.z*3.0),"reflection eye is mirrored across the panel")
	check(not wall_mirrors._camera.get_cull_mask_value(20) and wall_mirrors._camera.projection==Camera3D.PROJECTION_FRUSTUM,"capture excludes recursive glass and uses a matching frustum")
	var far_eye := panel.global_position+panel.global_basis.z*30.0
	wall_mirrors.tick(.1,far_eye,true)
	check(wall_mirrors._active==0 and wall_mirrors._camera.global_position.is_equal_approx(panel.global_position-panel.global_basis.z*30.0),"wall mirror still works at thirty meters")
	wall_mirrors.set_quality(2)
	check(wall_mirrors._view.size==wall_mirrors._capture_size(),"High quality resizes the shared capture without adding a viewport")
	rooms.tick_display_mirror(.1,observer,true,true,2)
	check(wall_mirrors._active==0,"writing a report retains the visible wall mirror")
	check(wall_mirrors._quality==2 and not wall_mirrors._edge_smoothing,"report mode retains requested high reflection quality")
	var report_view: SubViewport = wall_mirrors._view
	rooms.tick_display_mirror(.1,observer,true,true,1,true)
	check(wall_mirrors._active==0 and wall_mirrors._quality==1 and wall_mirrors._edge_smoothing,"report mode honors independent edge smoothing")
	check(wall_mirrors._view==report_view,"report quality changes reuse the existing reflection target")
	rooms.tick_display_mirror(.1,observer,false,true,0)
	check(wall_mirrors._active==-1 and report_view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"report mode respects reflections disabled")
	wall_mirrors.tick(.1,observer,false)
	check(wall_mirrors._active==-1 and wall_mirrors._view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"mirror setting Off releases capture work")
	var display_white: Color = rooms._display_light.emission
	base.set_atrium_night(1.0)
	check(rooms._pod_glass.albedo_color.is_equal_approx(Color("#ffc08195")) and rooms._charge_lens.emission.is_equal_approx(Color("#ffad62")),
		"pod glazing and guide lights warm together at night")
	check(rooms._display_light.emission==display_white,"white display light retains neutral color")
	base.set_atrium_night(0.0)
	check(rooms._pod_glass.albedo_color.is_equal_approx(Color("#7dece695")) and rooms._charge_lens.emission.is_equal_approx(Color("#64d9d5")),"day phase restores the original pod finish")
	var profile_sizes := {}
	var finish_colors := {}
	for index in Q.GEAR.size():
		var record: Dictionary = rooms._slots[Q.GEAR[index]]
		var badge_mesh := record.display.get_node("RewardModule") as MeshInstance3D
		var inlay := record.display.get_node("Inlay") as MeshInstance3D
		var dimensions: Vector2 = Q.TOKEN_PROFILES[index][0]
		var shell_size := badge_mesh.mesh.get_aabb().size
		check(Vector2(shell_size.x,shell_size.y).is_equal_approx(dimensions),"collectible plaque has its authored distinct profile")
		var ink: StandardMaterial3D = inlay.material_override
		check(ink.albedo_color==Color(Q.TOKEN_PROFILES[index][2]),"collectible plaque has its own finish")
		profile_sizes[dimensions]=true
		finish_colors[ink.albedo_color]=true
		check(not record.display.visible,"unearned gear is absent")
		var outline := record.placeholder.get_node("Silhouette") as MeshInstance3D
		check(record.placeholder.visible and outline!=null and outline.mesh.get_surface_count()==1
			and outline.mesh.surface_get_material(0)==rooms._locked_ink and rooms._locked_ink.albedo_color.a<.5,
			"locked display presents one translucent outline, not the earned model")
		check(record.placeholder.rotation.is_equal_approx(record.display.rotation),"locked outline matches display orientation")
		var rim_size := outline.mesh.get_aabb().size
		check(Vector2(rim_size.x,rim_size.y).is_equal_approx(dimensions),"locked outline matches earned profile")
	check(profile_sizes.size()==10 and finish_colors.size()==10,"all ten collectible plaques have distinct silhouettes and palette")
	check(ray(base,Vector3(0,10,6),Vector3(0,10,19)).is_empty(),"north ramp entry remains open")
	var cross:=ray(base,Vector3(-14,10,-4),Vector3(16,10,-4))
	check(cross.is_empty(),"cross hall remains open: "+str(cross.get("collider","none"))+" "+str(cross.get("position",Vector3.ZERO)))
	check(ray(base,Vector3(14,10,-17),Vector3(14,10,-9)).get("collider")!=rooms._rack,
		"lift approach is untouched")
	check(ray(base,Vector3(Q.ARMORY_X,10,Q.ARMORY_Z-1.1),Vector3(Q.ARMORY_X,10,Q.ARMORY_Z+.5)).get("collider")==rooms._rack,
		"armory still matches its fitted physical footprint")
	var pod := Vector3(Q.BED_X,Q.DECK_Y,Q.WALL_Z)
	# The unearned berth is still an accessible walkable platform.
	var empty_berth := rooms.to_local(rooms._park.global_position)
	for x: float in [-1.7,0.,1.7]:
		for z: float in [-.5,0.,.5]:
			var inset := ray(base,empty_berth+Vector3(x,.42,z),empty_berth+Vector3(x,.12,z))
			check(not inset.is_empty() and absf(rooms.to_local(inset.position).y-empty_berth.y-.2325)<.002,
				"motorcycle berth feet contact the raised rubber inset instead of sinking to the steel base")
	for sx: float in [-1.,1.]:
		for sz: float in [-1.,1.]:
			var corner := Vector3(sx*2.356,0,sz*1.056)
			check(ray(base,empty_berth+corner+Vector3.UP*.25,empty_berth+corner+Vector3.UP*.16).is_empty(),
				"berth clipped steel corners do not support feet in open air")
	var roof := ray(base,pod+Vector3(0,3.2,.50),pod+Vector3(0,2.2,.50))
	check(roof.get("collider")==rooms._rack and rooms.to_local(roof.position).y>Q.DECK_Y+2.65,
		"upright charging pod has a solid roof above head height")
	check(ray(base,pod+Vector3(0,1.55,-2.0),pod+Vector3(0,1.55,.55)).get("collider")==rooms._pod_door_body,
		"closed door blocks a real path into the pod")
	rooms.set_pod_open(true)
	rooms.tick_pod_door(.6)
	await physics_frame
	await physics_frame
	for y: float in [.15,1.55,1.95]:
		check(ray(base,pod+Vector3(0,y,-2.0),pod+Vector3(0,y,.55)).is_empty(),
			"open pod has walk-in clearance from foot to head")
	# The thick padded charger stands in front of the structural rear plate.
	# Aim through its visible faces but deliberately stop short of that plate.
	for x: float in [-.55,0.0,.55]:
		for y: float in [.48,1.36,2.2]:
			var contact:=ray(base,pod+Vector3(x,y,.70),pod+Vector3(x,y,1.01))
			check(not contact.is_empty() and String(contact.collider.name)=="StandingChargerBody"
				and absf(rooms.to_local(contact.position).z-pod.z-.925)<.004,
				"standing charger makes contact at its visible padded face")
	for x: float in [-.77,.77]:
		check(ray(base,pod+Vector3(x,1.36,.70),pod+Vector3(x,1.36,1.01)).is_empty(),
			"charging pod keeps the original clearance beside the backrest")
	check(rooms.can_rest(base._quarters.to_global(pod+Vector3(0,0,-2.2)))
		and not rooms.can_rest(base._quarters.to_global(pod+Vector3(0,0,2.0))),
		"approach can open the door, not through the rear housing")
	check(not rooms.inside_rest_pod(base._quarters.to_global(pod+Vector3(0,0,Q.POD_FACE)))
		and rooms.inside_rest_pod(base._quarters.to_global(pod+Vector3(0,0,.43))),
		"closing only allowed once the capsule clears the door sweep")
	for x: float in [-14.24,-12.9,-11.56]:
		check(ray(base,Vector3(x,10.12,-16.02),Vector3(x,9.025,-16.02)).is_empty(),
			"old survey top and pedestal collision are absent at center and supports")
	for x: float in [-15.34,-12.9,-10.46]:
		check(ray(base,Vector3(x,9.95,-18.40),Vector3(x,9.95,-4.8)).is_empty(),
			"travel through and alongside the former survey table bay stays clear")
	var armory := rooms.get_node("Armory") as Node3D
	check(armory.position.z<11.0 and armory.position.x>-10.1,"old wall placement no longer puts the armory through the bow glazing")
	_check_bow_furnishing_footprints(hub,rooms)
	for zone: String in ["GearDisplay","MotorcycleBerth"]:
		check(rooms.get_node(zone).find_children("*","Label3D",true,false).is_empty(),
			"%s contains no display lettering"%zone)
	check(armory.find_children("*", "MeshInstance3D",true,false).size()==10,
		"armory contains four issued and four Super meshes plus two separate accessories")
	for slot in 4:
		var issued := armory.get_node("WeaponBay%d/IssuedModel%d"%[slot,slot]) as MeshInstance3D
		var super_model := armory.get_node("SuperBay%d/SuperModel%d"%[slot,slot]) as MeshInstance3D
		for display in [issued,super_model]:
			var bounds: AABB = display.transform * display.mesh.get_aabb()
			check(display.mesh.get_surface_count()>=3 and bounds.size.x>.30 and display.visibility_range_end<50.0,
				"%s is genuine, baked and distance bounded"%display.name)
			check(bounds.position.y>=-.35 and bounds.end.y<=.35 and bounds.end.z<-.07
				and bounds.position.x>=-.72 and bounds.end.x<=.72,
				"%s is framed within its row and wholly in front of its inset: %s"%[display.name,bounds])
			check(is_equal_approx(display.rotation.z,deg_to_rad(-13.0)),
				"%s tilts diagonally in the display plane"%display.name)
			if slot==3:
				var mount := display.get_parent().get_node("MagazineMount") as Node3D
				var insert := mount.get_node("DisplayMagazine") as MeshInstance3D
				var insert_bounds: AABB = mount.transform * insert.transform * insert.mesh.get_aabb()
				var captions := mount.find_children("*","Label3D",false,false)
				check(insert.mesh.get_surface_count()>0 and insert_bounds.position.x>bounds.end.x+.05
					and insert_bounds.end.x<=.72 and insert_bounds.end.z<-.08,
					"%s has a clearly separated accessory within the original bay"%display.name)
				check(captions.size()==1 and captions[0].text==("ISSUED MAG" if display==issued else "SUPER MAG"),
					"%s has a readable accessory caption"%display.name)
				if captions.size()==1:
					var label := captions[0] as Label3D
					var label_dimensions := SignFit.dimensions(label)
					var label_top := mount.position.y+label.position.y+label_dimensions.y*.5
					check(label_dimensions.x<=.261 and label_dimensions.y>=.025
						and label_top<insert_bounds.position.y and label.position.z<-.11
						and label.basis.z.dot(Vector3.FORWARD)>.99,
						"%s caption faces the aisle below the inset accessory"%display.name)
		if slot==1:
			# Gridline exhibit must come from the same approved exterior as
			# the equipped version, without the layer-zero legacy chassis.
			for display: MeshInstance3D in [issued,super_model]:
				var is_super := display==super_model
				var finishes: Array[String] = []
				for k in display.mesh.get_surface_count():
					var skin := display.mesh.surface_get_material(k) as ShaderMaterial
					check(skin!=null and skin.shader==preload("res://shaders/gridline_approved.gdshader"),
						"Gridline display contains no fallback chassis surfaces")
					if skin!=null:
						finishes.append(skin.resource_name)
						check(bool(skin.get_shader_parameter(&"super_shell"))==is_super,
							"display uses the actual selected shell, not a blend of both")
				check(finishes.has("Wood") and finishes.has("OpalBase") and finishes.has("OpalSuper")==is_super,
					"both display tanks match their issued and Super configuration")
		var issued_variant := issued
		var super_variant := super_model
		if slot==3:
			# The sniper's distinguishing trim is now on the separate mount.
			issued_variant = issued.get_parent().get_node("MagazineMount/DisplayMagazine")
			super_variant = super_model.get_parent().get_node("MagazineMount/DisplayMagazine")
		check(distinct_geometry(issued_variant.mesh,super_variant.mesh),
			"Super %d is geometrically distinct from its issued variant"%slot)
		var issued_low := (issued.transform * issued.mesh.get_aabb()).position.y
		check(ray(base,Vector3(Q.ARMORY_X,10.53,Q.ARMORY_Z-3.6),
			Vector3(Q.ARMORY_X+(float(slot)-1.5)*1.54,Q.ARMORY_Y+.66+issued_low,Q.ARMORY_Z-.48)).is_empty(),
			"issued row %d remains fully above furniture from the main aisle"%slot)
		check(ray(base,Vector3(Q.ARMORY_X+(float(slot)-1.5)*1.54,10.8,Q.ARMORY_Z-2.2),
			Vector3(Q.ARMORY_X+(float(slot)-1.5)*1.54,10.8,Q.ARMORY_Z-.48)).is_empty(),
			"approach to display column %d has no blocking wall or furniture"%slot)
	base.set_earned_gear_on_display({&"motorcycle":true,&"grapple":true,&"glider":false})
	await process_frame
	var bike: Node3D = rooms._bike
	check(is_instance_valid(bike) and bike.name==&"ParkedMotorcycle" and bike.get_node("Chassis/RearWheel")!=null,
		"a real parked bike appears if earned")
	await physics_frame
	await physics_frame
	var stock_display := Bike.new()
	stock_display.parked_display = true
	root.add_child(stock_display)
	var stock_bounds := bike_bounds(stock_display,stock_display)
	var showcase_bounds := bike_bounds(bike,bike)
	check(showcase_bounds.size.is_equal_approx(stock_bounds.size*1.25),
		"the reward exhibit is one quarter bigger in all three dimensions")
	check(bike.scale.is_equal_approx(Vector3.ONE),
		"display physics root is not scaled")
	var on_berth := bike_bounds(bike,rooms._park)
	check(on_berth.position.x>=-2.26 and on_berth.end.x<=2.26 and
		on_berth.position.z>=-.82 and on_berth.end.z<=.82 and
		absf(on_berth.position.y-.235)<.035,
		"showpiece still fits between tie-downs and its tires meet the berth: %s"%on_berth)
	stock_display.free()
	var proxy := bike.get_node_or_null("ParkedMotorcycleCollision") as StaticBody3D
	var front := proxy.get_child(0) as CollisionShape3D if is_instance_valid(proxy) else null
	check(is_instance_valid(front) and front.position.is_equal_approx(Bike.FRONT_VISUAL_AXLE*1.25) and
		(front.shape as BoxShape3D).size.is_equal_approx(Vector3(.38,.63,.58)*1.25),
		"showcase front-wheel collider follows enlarged wheel without scaling physics nodes")
	var berth_origin := rooms.to_local(rooms._park.global_position)
	var wheel := rooms.to_local(front.global_position) if is_instance_valid(front) else berth_origin
	check(is_instance_valid(front) and ray(base,wheel+Vector3(0,0,-1.2),wheel+Vector3(0,0,1.2)).get("collider")==proxy,
		"earned display has a physical silhouette rather than walking through the engine")
	check(ray(base,berth_origin+Vector3(0,1.8,-1.2),berth_origin+Vector3(0,1.8,.6)).is_empty(),
		"collision does not extend into empty air over the parked bike")
	check(ray(base,berth_origin+Vector3(-7,1.8,0),berth_origin+Vector3(0,1.8,0)).is_empty(),
		"the walk-up from the arrival aisle to the berth is clear of the rebuilt portal jamb")
	check(is_equal_approx(rooms._slots[&"grapple"].display.rotation.z,-.36),"gear keeps its diagonal orientation without brackets")
	check(bike.find_children("*","SubViewport",true,false).is_empty()
		and bike.find_children("*","AudioStreamPlayer",true,false).is_empty()
		and bike.find_children("*Rider*","MeshInstance3D",true,false).all(func(n): return n.name==&"RiderSaddle"),
		"parked model starts without an allocated mirror target, rider or sound")
	bike.tick_parked_mirrors(.016,bike.global_position,true)
	check(bike._mirrors.size()==2 and is_instance_valid(bike._rear_view) and not is_instance_valid(bike._rear_spare) and bike._view_live,
		"nearby hub exhibit uses a single bounded live mirror feed")
	check(bike._rear_camera.global_position.is_equal_approx(bike._assembly.to_global(Bike.MIRROR_LOCAL_OFFSET)),
		"reflection camera follows the scaled showcase rather than the unscaled root")
	check(not bike._rear_camera.get_cull_mask_value(Bike.MOTION_LAYER),"mirror capture excludes its own glass")
	bike.tick_parked_mirrors(.016,bike.global_position+Vector3(20,0,0),true)
	check(not bike._view_live and bike._rear_view.render_target_update_mode==SubViewport.UPDATE_DISABLED,
		"leaving the exhibit stops capture")
	bike.tick_parked_mirrors(.016,bike.global_position,false)
	check(not bike._view_live,"disabled graphics setting keeps exhibit mirrors idle")
	check(bike.find_children("*","SpotLight3D",true,false).is_empty(),"parked bike creates no light")
	check(rooms._slots[&"grapple"].display.visible and not rooms._slots[&"glider"].display.visible,
		"display is gated separately per reward and honors false values")
	check(not rooms._slots[&"grapple"].placeholder.visible and rooms._slots[&"glider"].placeholder.visible,
		"only unearned modules keep their translucent outline")
	base.set_earned_gear_on_display({&"motorcycle":true,&"grapple":true,&"glider":true})
	check(rooms._bike==bike and rooms._slots[&"glider"].display.visible,"later awards update in place")
	base.set_earned_gear_on_display({})
	check(not is_instance_valid(rooms._bike) and not rooms._slots[&"grapple"].display.visible and rooms._slots[&"grapple"].placeholder.visible,
		"clearing flags removes the earned item and restores its outline")
	base.free()
	await _exercise_rest_timeline()
	if failed==0:
		print("CRACKSHOT MERIDIAN QUARTERS PASS: upright walk-in charging pod, timed doors and recovery, safe lanes, tilted two-row armory with separate issued and Super displays, exact parked art and per-unlock gear displays")
	quit(failed)

func _exercise_rest_timeline() -> void:
	var game = Game.instantiate()
	var name_key := "user://qa-rest-%d" % OS.get_process_id()
	game.campaign_save_path = name_key + ".cfg"
	game.reward_save_path = name_key + ".rewards"
	root.add_child(game)
	await process_frame
	game._start(false)
	game._apply_capture_state(1.0,true)
	game.set_process(false)
	game.player.set_physics_process(false)
	game.arena.set_physics_process(false)
	var base_facility: Node3D = game.arena.open_world.base
	var pod_room: Node3D = base_facility._quarters
	await physics_frame
	await physics_frame
	_check_fixed_furnishing_headers(pod_room,game.player)
	var origin := Vector3(Q.BED_X,Q.DECK_Y,Q.WALL_Z)
	game.player.relocate_player(pod_room.to_global(origin+Vector3(0,.02,-1.8)))
	game._sync_zone()
	var skin: Node3D = game.player.first_person_rig()
	game.player._update_lower_suit(.016)
	check(is_instance_valid(skin._reflection_head) and skin._reflection_head.visible and skin._reflection_head.get_child_count()>0,"on-foot reflection includes a separate head")
	if is_instance_valid(skin._marshal):
		check(skin._reflection_head.has_node("MarshalHeadReflection"),"reflection uses actual Marshal head rather than old helmet")
		var head_piece := skin._reflection_head.get_node_or_null("MarshalHeadReflection") as MeshInstance3D
		if head_piece!=null:
			check(head_piece.mesh.get_meta(&"source_region","")=="head" and head_piece.mesh.get_aabb().size.y>.12,"head uses imported region geometry")
		check(is_instance_valid(skin._reflection_drape),"imported shoulder drape exists")
		if is_instance_valid(skin._reflection_drape):
			check(skin._reflection_drape.visible and skin._reflection_drape.layers==1<<(skin.REFLECTION_HEAD_LAYER-1) and skin._reflection_drape.transform.is_equal_approx(skin._chest_pose),"reflection drape follows live chest")
	check(not game.player.camera.get_cull_mask_value(skin.REFLECTION_HEAD_LAYER),"main camera excludes the reflection-only helmet")
	var wall = pod_room._wall_mirrors
	var mirror_panel: MeshInstance3D = wall._panels[0]
	wall.tick(.1,mirror_panel.global_position+mirror_panel.global_basis.z*3.,true)
	check(wall._camera.get_cull_mask_value(skin.REFLECTION_HEAD_LAYER),"wall reflection includes the helmet layer")
	for piece: MeshInstance3D in skin._reflection_head.get_children():
		check(piece.layers==1<<(skin.REFLECTION_HEAD_LAYER-1) and piece.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"helmet visuals do not affect ordinary rendering or shadows")
	skin.hide_for_action()
	check(not skin._reflection_head.visible,"hidden on-foot body also hides reflection helmet")
	if is_instance_valid(skin._reflection_drape):
		check(not skin._reflection_drape.visible,"hidden on-foot body also hides the drape")
	wall.tick(.1,Vector3.ZERO,false)
	game.player._update_lower_suit(.016)
	check(game._can_use_crew_bunk(),"player can use the real pod from the entry side")
	var old_clock: float = game.arena._basin_clock
	game._begin_bunk_rest()
	check(game._bunk_rest_elapsed<0.0 and pod_room._pod_target_open and game.player._finisher_locked,
		"first use starts the locked entry sequence without skipping time")
	check(not game._bunk_rest_choice.visible,"rest choice waits until the player enters and doors close")
	check(game._bunk_modal_active() and not game.arena._environment_motion_active,"scripted entry suspends the normal environment clock")
	game.set_physics_process(false)
	await physics_frame
	for i in 100:
		pod_room.tick_pod_door(.05)
		game._tick_bunk_entry(.05)
		if game._bunk_rest_choice.visible:
			break
		await physics_frame
	var inside: Vector3 = game.player.global_position
	check(pod_room.inside_rest_pod(inside),"scripted entry physically moves the player past the doorway")
	check(game._bunk_rest_choice.visible and pod_room.pod_fully_closed(),"one use enters the pod and closes the doors before offering rest")
	check(absf(wrapf(game.player.rotation.y-pod_room.rest_door_yaw(),-PI,PI))<.026,"player turns to face the actual door before choosing a rest time")
	check(game._bunk_modal_active() and not game.arena._environment_motion_active and is_equal_approx(game.arena._basin_clock,old_clock),"rest selection remains modal with no natural clock drift")
	game.arsenal.super_charge = 17
	game._bunk_rest_choice.get_node("DAWN").pressed.emit()
	pod_room.tick_pod_door(.5)
	check(game._bunk_rest_elapsed>=0.0 and not pod_room.pod_fully_open(),"chosen rest closes the door")
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	game._input(cancel)
	pod_room.tick_pod_door(.6)
	check(is_equal_approx(game.arena._basin_clock,old_clock) and pod_room.pod_fully_open()
		and not game.player._finisher_locked and not game._bunk_cancel.visible,
		"early cancel safely restores movement without skipping time")
	check(not game._bunk_modal_active() and game.arena._environment_motion_active,"cancel restores the previously active environment clock")
	check(game.arsenal.super_charge==17,"cancel before committed rest preserves the existing charge")
	pod_room.set_pod_open(false)
	pod_room.tick_pod_door(.6)
	game._process(.6)
	check(pod_room.pod_fully_open(),"loading or relocating into an idle closed pod automatically frees its exit")
	var upload := Stream.new()
	upload.spool_directory = name_key + "-chunks"
	game.add_child(upload)
	upload.set_process(false) # Never call the network; fixture uses local spool.
	check(upload.configure(true,"",""),"isolated local recorder configured")
	game._playtest_stream = upload
	game._playtest.set_enabled(true)
	game._playtest.tick(game.player,"MERIDIAN ATRIUM",1000,60)
	upload.tick(game.player,"MERIDIAN ATRIUM",1000,60,null)
	game.player.rotation.y=pod_room.rest_door_yaw()+PI
	game._begin_bunk_rest()
	for i in 100:
		pod_room.tick_pod_door(.05)
		game._tick_bunk_entry(.05)
		if game._bunk_rest_choice.visible:
			break
		await physics_frame
	check(game._bunk_rest_choice.visible and pod_room.pod_fully_closed() and absf(wrapf(game.player.rotation.y-pod_room.rest_door_yaw(),-PI,PI))<.026,"already-inside use turns toward the door before choice")
	game._bunk_rest_choice.get_node("DUSK").pressed.emit()
	pod_room.tick_pod_door(.5)
	check(game._bunk_rest_elapsed>=0.0 and not pod_room.pod_fully_open(),"confirmed dusk starts timed rest and shuts the real door")
	game._tick_bunk_rest(2.02)
	check(game.arsenal.super_charge==game.ARSENAL.SUPER_CHARGE_MAX,"committed rest restores full charge")
	check(is_equal_approx(game.arena._basin_cycle_phase,19.0/24.0)
		and game._bunk_rest_elapsed>=0.0 and pod_room._pod_target_open,
		"chosen dusk updates the real Basin clock before reopening")
	pod_room.tick_pod_door(.5)
	game._tick_bunk_rest(game.BUNK_REST_SECONDS+.04)
	check(game._bunk_rest_elapsed<0.0 and game._bunk_entry_phase==4 and game.player._finisher_locked and pod_room.pod_fully_open()
		and game.player.global_position.is_equal_approx(inside),"rest opens the door and starts a locked physical departure")
	check(game._bunk_modal_active() and not game.arena._environment_motion_active and not game._can_use_crew_bunk(),"departure remains modal and cannot retrigger the pod")
	var exit_point: Vector3 = pod_room.rest_exit_point(inside)
	for i in 100:
		game._tick_bunk_entry(.05)
		if not game._bunk_modal_active():
			break
		await physics_frame
	check(not game.player._finisher_locked and pod_room.pod_fully_open() and game.player.global_position.distance_to(exit_point)<.045
		and not pod_room.pod_contains_feet(game.player.global_position),"automatic departure walks clear of the doorway before restoring movement")
	check(not game._bunk_modal_active() and game.arena._environment_motion_active,"completed departure resumes the normal day cycle")
	game._playtest.tick(game.player,"MERIDIAN ATRIUM",3984,60)
	upload.tick(game.player,"MERIDIAN ATRIUM",3984,60,null)
	upload.inactive()
	var manual: Dictionary = JSON.parse_string(game._playtest.contents("0.0.0").get_string_from_utf8())
	check(manual.timeline.size()==2 and int(manual.timeline[-1].largest_frame_ms)==0,
		"manual report must not count intentional 2.984-second rest as a freeze: %s" % manual.timeline[-1].largest_frame_ms)
	var files = upload._queued()
	check(files.size()==2,"continuous report closes the first segment without discarding it")
	for file: String in files:
		var path := upload.spool_directory.path_join(file)
		var stored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		check(stored.timeline.size()==1 and int(stored.timeline[0].largest_frame_ms)==0,
			"continuous report excludes intentional cinematic gap and keeps both samples")
		DirAccess.remove_absolute(path)
	game.free()
