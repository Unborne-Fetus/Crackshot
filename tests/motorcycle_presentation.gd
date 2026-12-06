extends SceneTree

const ART := preload("res://scripts/motorcycle_presentation.gd")
const SOUND := preload("res://scripts/motorcycle_audio.gd")
var _faults := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool,label: String) -> void:
	if not ok:
		_faults += 1
		printerr("Motorcycle presentation: "+label)

func _run() -> void:
	var bike := ART.new()
	root.add_child(bike)
	_expect(not bike.visible,"hidden when on foot")
	_expect(bike._front_rim != bike._rear_rim and bike._front_rim.global_position.z < bike._rear_rim.global_position.z - 1.0,"two tires at a motorcycle wheelbase")
	for tire in [bike._front_rim,bike._rear_rim]:
		_expect(tire.get_node("RubberTire").mesh is TorusMesh,"rounded tire silhouette")
		var smooth_tire := tire.get_node("RubberTire") as MeshInstance3D
		_expect(not tire.has_node("TrailTread") and smooth_tire.mesh is TorusMesh and smooth_tire.mesh.rings==48,"smooth road tire with no raised trail lugs")
	_expect(bike._assembly.get_node("FuelTank").mesh is ArrayMesh,"curved fuel tank")
	_expect(bike.find_children("*","CollisionObject3D",true,false).is_empty(),"art cannot interfere with gameplay collision")

	var eye := Camera3D.new()
	eye.fov = 76.0
	root.add_child(eye)
	eye.position.y=1.65
	for part: String in ["TankCap","HandlebarCross","InstrumentCluster","LeftMirror","RightMirror"]:
		var visual := bike.find_child(part,true,false) as Node3D
		_expect(visual!=null and eye.is_position_in_frustum(visual.global_position),"first-person reads "+part+" at default FOV")
	for glass: MeshInstance3D in bike._mirrors:
		var pod := glass.get_parent()
		var trim := pod.get_node("MirrorTrim") as MeshInstance3D
		var housing := pod.get_node("MirrorHousing") as MeshInstance3D
		for inset: Vector2 in [Vector2(-.021,.009),Vector2(.031,-.026),Vector2(-.070,-.019),Vector2(.073,.023)]:
			var to := glass.to_global(Vector3(inset.x,inset.y,.0085))
			var direction := eye.global_position.direction_to(to)
			var glass_hit := _first_ray_distance(glass,eye.global_position,direction)
			var trim_hit := _first_ray_distance(trim,eye.global_position,direction)
			var housing_hit := _first_ray_distance(housing,eye.global_position,direction)
			_expect(is_finite(glass_hit) and glass_hit+.0005<minf(trim_hit,housing_hit),
				"the reflective feed is the first mirror layer visible from the rider")
	# Check the whole visible inset against both stalks at several cockpit
	# poses, not just four glass points against the bezel.
	var obscured := 0
	var rays := 0
	var tested_stays: Array[Node] = bike.find_children("MirrorStay*","MeshInstance3D",true,false)
	for steer: float in [-.24,0,.24]:
		bike._fork.rotation.y = steer
		for look: Vector3 in [Vector3(0,1.65,0),Vector3(-.12,1.57,-.09),Vector3(.12,1.78,.09)]:
			for glass: MeshInstance3D in bike._mirrors:
				for ix in range(-5,6):
					for iy in range(-4,5):
						var point := glass.to_global(Vector3(ix*.019,iy*.0105,.0085))
						var ray := look.direction_to(point)
						var cut := _first_ray_distance(glass,look,ray)
						if not is_finite(cut):
							continue
						rays += 1
						for node in tested_stays:
							if _first_ray_distance(node,look,ray)<cut-.0001:
								obscured += 1
	bike._fork.rotation.y=0.0
	_expect(tested_stays.size()==2 and rays>1600 and obscured==0,
		"no mount pole overlaps either reflective inset (%d/%d rays)"%[obscured,rays])
	# The old pole passed the actual glass plane by ~1.04 mm at
	# ten triangle vertices on either side even when occluded from eye.
	for i in bike._mirrors.size():
		var glass := bike._mirrors[i]
		var stay := bike._fork.get_node("MirrorStayLeft" if i==0 else "MirrorStayRight") as MeshInstance3D
		var frontmost := -INF
		for vertex in stay.mesh.get_faces():
			frontmost=maxf(frontmost,glass.get_parent().to_local(stay.to_global(vertex)).z)
		_expect(frontmost<0.0,"metal stalk remains behind the glass, not merely occluded from the eye")
	var gauge := bike.find_child("SpeedReadout",true,false) as Label3D
	_expect(gauge.global_basis.z.dot(gauge.global_position.direction_to(eye.global_position))>.86,
		"digital gauge faces the body-mounted rider rather than the road")
	_expect(gauge.text=="000" and bike._rear_view==null,"gauge starts at zero; rear feed is not allocated while on foot")


	var clips: Array[AudioStreamWAV] = []
	for cue: StringName in [&"idle",&"drive",&"start",&"stop",&"ram"]:
		var clip := SOUND.clip(cue)
		_expect(clip.mix_rate==22050 and clip.data.size()>1000,"nonempty "+String(cue)+" PCM")
		_expect(SOUND.clip(cue)==clip,"cached "+String(cue))
		for other in clips:
			_expect(clip.data!=other.data,"distinct "+String(cue)+" PCM")
		clips.append(clip)
	for i in clips.size():
		var clip := clips[i]
		if i < 2:
			_expect(clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and clip.loop_end==(clip.data.size()>>1),"continuous engine loop")
			_expect(absi(clip.data.decode_s16(0)-clip.data.decode_s16(clip.data.size()-2))<1200,"loop edges near each other")
		else:
			_expect(clip.loop_mode==AudioStreamWAV.LOOP_DISABLED,"transients aren't looped")

	bike.set_mounted(true)
	var upright_pitch: float = bike._rider_spine.rotation.x
	for shell: MeshInstance3D in bike._rider_upper_shells:
		_expect(shell.layers==1<<(ART.BIKE_BODY_LAYER-1),"rider shell can appear in the wall reflection")
	for glass: MeshInstance3D in bike._mirrors:
		_expect(glass.layers==1<<(ART.MOTION_LAYER-1),"glass remains on the recursion exclusion layer")
	# A full hierarchy includes labels and lights, not just MeshInstance3D.
	# Exercising this traversal must not log a TypedArray validation error.
	bike._mark_bike_visuals(bike._assembly)
	for kind: String in ["Label3D","SpotLight3D"]:
		for visual in bike._assembly.find_children("*",kind,true,false):
			_expect(visual.layers==1<<(ART.BIKE_BODY_LAYER-1),"non-mesh bike visuals are safely assigned to the body layer")
	if is_instance_valid(bike._rear_camera):
		_expect(not bike._rear_camera.get_cull_mask_value(ART.BIKE_BODY_LAYER) and not bike._rear_camera.get_cull_mask_value(ART.MOTION_LAYER),"rear capture excludes bike body and recursive glass separately")
	_expect(bike.visible and bike._transition.stream==clips[2],"mount reveals bike and ignition plays")
	var initial := bike._needle.rotation.y
	var zero_screen := eye.unproject_position(bike._needle.to_global(Vector3(0.,0.,-.075))).x
	for i in 40:
		bike.update_ride(1.0/60.0,1.,0.,0.)
	var full_screen := eye.unproject_position(bike._needle.to_global(Vector3(0.,0.,-.075))).x
	_expect(is_equal_approx(initial,ART.DIAL_ZERO) and full_screen>zero_screen+2.,
		"rider sees clockwise left-to-right sweep from zero to full speed")
	bike._speed=0.0
	bike._pose_tuck=0.0
	bike._pose_rider_arms()
	eye.queue_free()
	for _i in 20:
		bike.update_ride(1.0/60.0,.95,.90,.80)
	_expect(bike._needle.rotation.y<initial-1.0,"speedometer follows wheel speed")
	_expect(bike._rider_spine.rotation.x<upright_pitch-.16,"speed visibly tucks torso toward handlebars")
	_expect(is_instance_valid(bike._rider_neck) and bike._rider_neck.mesh is CylinderMesh and not bike._rider_neck.visible,
		"full-width neckline insert is reserved for an actual player camera")
	_expect(is_instance_valid(bike._reflection_neck) and bike._reflection_neck.mesh==bike._rider_neck.mesh and not bike._reflection_neck.visible,
		"standalone preview hides the reflection neckline as well")
	_expect(bike._reflection_neck.layers==1<<(bike.PLAYER.LOWER_SUIT.REFLECTION_HEAD_LAYER-1),
		"reflection neckline retains its dedicated layer even in standalone presentation")
	_expect(bike._rider_spine.has_node("RiderPaddedCollar") and bike._rider_spine.rotation.x>=-.341,
		"padded collar follows the same bounded seated torso tuck")
	_expect(bike._rider_spine.has_node("RiderJacket") and bike._rider_hips.mesh is ArrayMesh,
		"rider has a covered chest and seated pelvis, with no mesh at eye level")
	_expect(bike._rider_trousers.size()==2 and bike._rider_boots.size()==2,"both trouser legs terminate in boots")
	var down := Camera3D.new()
	down.fov=76.0
	down.position=Vector3(0,1.65,0)
	down.rotation.x=-.99
	root.add_child(down)
	for i in 2:
		var knee: Vector3 = bike._assembly.to_global(Vector3(-.308 if i==0 else .308,.872,-.264))
		_expect(down.is_position_in_frustum(knee) and down.is_position_in_frustum(bike._rider_hips.global_position+Vector3.UP*.94),
			"knee and seated rider frame are visible when looking down")
		_expect(bike._rider_shoulders[i].global_position.y<down.global_position.y-.11,
			"bank and speed never rotate the shoulders through the hand camera")
	down.queue_free()
	_expect(gauge.text=="152","on-bike digital speed uses active MPH, not engine RPM or outdated 90 MPH gearing")
	_expect(bike._mirrors.size()==2 and bike._rear_view.size==ART.MIRROR_SIZE
		and not bike._rear_camera.get_cull_mask_value(ART.MOTION_LAYER),
		"both mirrors share the bounded active viewport which excludes its own bike and glass")
	_expect((-bike._rear_camera.global_basis.z).dot(bike.global_basis.z)>.98,
		"mirror camera genuinely faces back down the road")
	for i in 2:
		var mirror: MeshInstance3D = bike._mirrors[i]
		var glass := mirror.material_override as ShaderMaterial
		_expect(glass.get_shader_parameter("rear_view")==bike._rear_view.get_texture()
			and is_equal_approx(float(glass.get_shader_parameter("side_offset")),ART.MIRROR_SIDE_OFFSET if i==0 else -ART.MIRROR_SIDE_OFFSET),
			"distinct crops reflect each side behind the rider")
	_expect(absf(bike._assembly.rotation.z)>.05 and absf(bike._fork.rotation.y)>.05,"chassis leans and fork responds")
	_expect(absf(bike._front_rim.rotation.x)>.05 and absf(bike._rear_rim.rotation.x)>.05,"both tires rotate")
	_expect(bike._idle.stream==clips[0] and bike._drive.stream==clips[1] and bike._drive.pitch_scale>1.1,"engine changes pitch with load")
	for turn: float in [.95,-.95,0.0]:
		for i in 28:
			bike.update_ride(1.0/60.0,.92,.90,turn)
		_check_hands_on_grips(bike)
	for i in 60:
		bike.update_ride(1.0/60.0,ART.DIAL_MAX_FRACTION,.9,0.)
	_expect(gauge.text=="%03d"%roundi(ART.PLAYER.MOTORCYCLE_NITROUS_SPEED*ART.MPS_TO_MPH),"boosted speed is not clamped to ordinary gearing")
	_expect(absf(bike._needle.rotation.y-ART.DIAL_FULL)<.01,"analog gauge includes the extended range")
	bike.ram_impact()
	_expect(bike._impacts.stream==clips[4] and is_equal_approx(bike._impact_dip,1.0),"ram has unique audio and bite")
	bike.update_ride(1.0/60.0,0,0,0,false)
	_expect(not bike._idle.playing and not bike._drive.playing and not bike._impacts.playing,"pause stops loops and transients")
	_expect(bike._rear_view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"pause also stops reflection renders")
	bike.update_ride(1.0/60.0,0,0,0)
	bike.set_mounted(false)
	_expect(not bike.visible and not bike._idle.playing and not bike._drive.playing and bike._transition.stream==clips[3],"dismount hides bike with cutoff cue")
	_expect(gauge.text=="000" and bike._rear_view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"dismount resets gauge and idles shared feed")
	bike.set_mounted(true,true,true)
	_expect(bike.visible and bike._assembly.position.y<-.20 and bike._assembly.scale.is_equal_approx(ART.COMPACT_ART),"animated entry starts in a compact cosmetic configuration")
	for frame in 24:
		bike.update_ride(1.0/60.0,0,0,0)
	_expect(bike._assembly.position.is_zero_approx() and bike._assembly.scale.is_equal_approx(Vector3.ONE),"mount visual unfolds to the original rider pose")
	bike.set_mounted(false,true,true)
	bike.tick_dismount_visual(.1,true)
	_expect(bike.visible and not bike._mounted and bike._assembly.position.y<0.0,"dismount leaves only a temporary cosmetic exit")
	bike.tick_dismount_visual(.3,true)
	_expect(not bike.visible and bike._assembly.position.is_zero_approx() and bike._assembly.scale.is_equal_approx(Vector3.ONE),"dismount art compacts, hides and resets after the short animation")
	var rim := bike._front_rim.get_node("AlloyRimFlange") as MeshInstance3D
	_expect(rim.material_override is ShaderMaterial and rim.material_override.shader==ART.CARBON_WEAVE,"wheel rim has the woven carbon finish")
	bike.queue_free()
	await create_timer(.20).timeout
	await process_frame
	if _faults==0:
		print("Motorcycle presentation: PASS")
	quit(int(_faults!=0))

func _first_ray_distance(piece: MeshInstance3D,origin: Vector3,direction: Vector3) -> float:
	var faces := piece.mesh.get_faces()
	var closest := INF
	for i in range(0,faces.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin,direction,
			piece.to_global(faces[i]),piece.to_global(faces[i+1]),piece.to_global(faces[i+2]))
		if hit is Vector3:
			closest = minf(closest,origin.distance_to(hit))
	return closest

func _check_hands_on_grips(bike: Node3D) -> void:
	var wrists: Array = bike._rider_wrists
	var sleeves: Array = bike._rider_forearms
	var grips: Array[Node] = bike.find_children("HandlebarGrip*","MeshInstance3D",true,false)
	_expect(wrists.size()==2 and sleeves.size()==2 and grips.size()==2,"both forearms stay connected to the two grips")
	if wrists.size()!=2 or sleeves.size()!=2 or grips.size()!=2:
		return
	for i in 2:
		var wrist := wrists[i] as Node3D
		var sleeve := sleeves[i] as Node3D
		var grip := grips[i] as Node3D
		var palm := wrist.get_parent() as Node3D
		_expect(palm.global_position.distance_to(grip.global_position)<.048,"gloved palm stays on the rubber grip while steering")
		_expect(sleeve.to_global(Vector3.UP*.5).distance_to(wrist.global_position)<.003,"forearm cuff ends at the wrist through steer and bank")
		var fabric: MeshInstance3D = bike._rider_continuous_sleeves[i]
		var curve: PackedVector3Array = fabric.endpoints()
		var shoulder: Node3D = bike._rider_shoulders[i]
		var marshal_arm: MeshInstance3D = bike._marshal_arm_parts[i*2+1]
		if is_instance_valid(marshal_arm):
			_expect(not sleeve.visible and not fabric.visible and marshal_arm.visible,
				"the Marshal forearm replaces the old cloth sleeve")
			_expect(marshal_arm.to_global(Vector3.UP).distance_to(wrist.to_global(Vector3(0,0,-.020)))<.003,
				"rigid forearm preserves the original animated cuff contact")
		else:
			_expect(not sleeve.visible and fabric.visible,"one seamless fallback sleeve renders")
		_expect(bike._assembly.to_global(curve[0]).distance_to(shoulder.global_position)<.003
			and bike._assembly.to_global(curve[3]).distance_to(wrist.to_global(Vector3(0,0,-.020)))<.003,
			"continuous cloth remains seated in jacket and glove throughout banking")
		var ankle: Marker3D = bike._rider_ankles[i]
		var hip: Node3D = bike._rider_hips_joints[i]
		var leg: MeshInstance3D = bike._rider_trousers[i]
		var cloth_vertices: PackedVector3Array = leg.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		_expect(leg.to_global(cloth_vertices[-1]).distance_to(ankle.global_position)<.002
			and leg.to_global(cloth_vertices[-2]).distance_to(hip.global_position)<.002,
			"each curved trouser mesh is physically closed at the hip and boot cuff")
		_expect(bike._rider_feet[i].global_position.distance_to(bike._peg_contacts[i].global_position)<.003,
			"banking cannot separate boot from the footpeg")
		var thumb := palm.get_node("HookedThumb") as Node3D
		_expect(absf(bike._fork.to_local(thumb.global_position).x)<absf(bike._fork.to_local(palm.global_position).x),"each thumb is on the inner hand edge")
