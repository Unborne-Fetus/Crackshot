extends SceneTree

const Hub := preload("res://scripts/meridian_twin_keels.gd")
const Player := preload("res://scripts/player.gd")
const CAPSULE_MARGIN := .002

var hub: Node3D
var walker: CharacterBody3D
var spaces: PhysicsDirectSpaceState3D
var samples := 0
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _floor(point: Vector3, max_normal_error: float = .28) -> bool:
	var query := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.15,point-Vector3.UP*.15,1,[walker.get_rid()])
	var hit := spaces.intersect_ray(query)
	return not hit.is_empty() and absf(hit.position.y-point.y)<.075 and hit.normal.y>1-max_normal_error

func _walk(from: Vector3, to: Vector3, tag: String) -> void:
	walker.position=from+Vector3.UP*.07
	var intervals := maxi(1,ceili(from.distance_to(to)/.28))
	for i in range(intervals+1):
		var floor_witness := from.lerp(to,float(i)/intervals)
		if absf(floor_witness.z-96.)>.001 and not _floor(floor_witness):
			failures+=1
			printerr(tag, " unsupported at ", floor_witness)
			return
		var hit := walker.move_and_collide(floor_witness+Vector3.UP*.07-walker.position, false, CAPSULE_MARGIN)
		if hit!=null:
			failures+=1
			printerr(tag, " blocked at ",walker.position," by ",hit.get_collider())
			return
		samples+=1

func _blocked(from: Vector3, to: Vector3, name_hint: String) -> void:
	walker.position=from+Vector3.UP*.07
	var hit := walker.move_and_collide(to-from,false,CAPSULE_MARGIN)
	var name_:=String(hit.get_collider().name) if hit else ""
	var matched:=false
	for expected in name_hint.split("|"):
		matched=matched or name_.contains(expected)
	if not matched:
		failures+=1
		printerr("Boundary ", name_hint, " from ", from, " to ", to," hit ", hit.get_collider() if hit else "nothing")
	samples+=1

func _run() -> void:
	hub=Hub.new()
	root.add_child(hub)
	hub.set_physics_process(false)
	walker=CharacterBody3D.new()
	walker.collision_mask=1
	walker.collision_layer=0
	var capsule:=CapsuleShape3D.new()
	capsule.radius=Player.BODY_RADIUS
	capsule.height=Player.STAND_HEIGHT
	var body:=CollisionShape3D.new()
	body.shape=capsule
	body.position.y=Player.STAND_HEIGHT*.5
	walker.add_child(body)
	root.add_child(walker)
	await physics_frame
	await physics_frame
	spaces=hub.get_world_3d().direct_space_state

	var deck_y:=Hub.DECK_Y
	for x: float in [87.,88.5,91.,93.5,95.]:
		var outside:=Vector3(x,deck_y*23./55.,128.)
		var threshold:=Vector3(x,deck_y,96.)
		var inside:=Vector3(x,deck_y,86.)
		_walk(outside,threshold,"arrival uphill")
		_walk(threshold,inside,"arrival threshold inward")
		_walk(inside,threshold,"arrival threshold outward")
		_walk(threshold,outside,"arrival downhill")
	for dx: float in [-1.,1.]:
		for z: float in [98.,102.,115.,130.,144.]:
			var y:=lerpf(deck_y,0.,(z-96.)/55.)
			_blocked(Vector3(91.+dx*4.7,y,z),Vector3(91.+dx*7.7,y,z),"RoadGuard")
		# Starboard arrival wing glazing is a shoulder-height hard boundary,
		# not a one-way wall. Sweep across the actual diagonal pane.
		var profile:=Hub._bow_shoulder_profile(dx)
		var pane:=profile[0].lerp(profile[1],.45)
		pane.y=deck_y+.85
		var cross:=Vector3(1,0,-(profile[1].x-profile[0].x)/(profile[1].z-profile[0].z)).normalized()
		_blocked(pane-cross,pane+cross,"HubGlazedWing")
		_blocked(pane+cross,pane-cross,"HubGlazedWing")
	# The exposed service walk runs behind the panoramic museum, on the
	# outside of its glazing. It has its own lower-keel deck and retaining rim.
	var rear_start:=Vector3(111.,deck_y,-77.)
	var rear_end:=Vector3(111.,deck_y,34.)
	_walk(rear_start,rear_end,"starboard exterior walk forward")
	_walk(rear_end,rear_start,"starboard exterior walk back")
	for z: float in [-79.,-67.,-46.,-36.,-22.,-7.,0.,12.,28.,40.,48.]:
		_blocked(Vector3(114.7,deck_y,z),Vector3(118.,deck_y,z),"RecessedDeckRim")
	# Test diagonal stern/corner miters, not just rectangular straight spans.
	var plan:=Hub._keel_footprint
	for i: int in [0,1,2,3]:
		var a:=plan[i]
		var b:=plan[i+1]
		var mid:=a.lerp(b,.55)
		var out:=(b-a).normalized().orthogonal()
		if out.dot(mid-Vector2(91.,0.))<0.:
			out=-out
		for along: float in [-.30,0.,.30]:
			var m:=mid+(b-a).normalized()*along
			var from:=m-out*.85
			var to:=m+out*1.3
			_blocked(Vector3(from.x,deck_y,from.y),Vector3(to.x,deck_y,to.y),"RecessedDeckRim")
	# Verify the *exact* rail miters from both sides of both keels.
	for side: float in [-1.,1.]:
		for corner: Vector2 in plan:
			var radial:=Vector2(corner.x-91.,corner.y).normalized()
			var tangent:=radial.orthogonal()
			for offset: float in [-.32,-.16,0.,.16,.32]:
				var aim:=corner+tangent*offset
				var from:=aim-radial*1.25
				var to:=aim+radial*1.15
				var inside:=Vector3(side*from.x,deck_y,from.y)
				var outside:=Vector3(side*to.x,deck_y,to.y)
				var expected: String = "RecessedDeckRim|IntegratedOutboardSill|PortBowMullion|PortBowSill"
				# On this specific port miter, the authored stern inner sill
				# overlaps the rim and may win the sweep from inside.
				var inside_expected: String = expected+"|PortSternInnerSillBody" if side<0.0 and corner==Vector2(110.,-101.) else expected
				_blocked(inside,outside,inside_expected)
				_blocked(outside,inside,expected)
	# Standalone port ramp retains all five clear lanes to its paved foot.
	for x: float in [-95.,-93.5,-91.,-88.5,-87.]:
		var threshold:=Vector3(x,deck_y,96)
		var lower:=Vector3(x,0.,Hub.PORT_RAMP_FOOT.z-.2)
		var interior:=Vector3(x,deck_y,90.)
		_walk(lower,threshold,"port ramp uphill")
		_walk(threshold,interior,"port threshold inward")
		_walk(interior,threshold,"port threshold outward")
		_walk(threshold,lower,"port ramp downhill")
	# Lower bridge returns must remain supported across both end seams
	# and keep the full intended aisle open in both travel directions.
	for z: float in [-3.6,-2.,0.,2.,3.6]:
		_walk(Vector3(-70.,deck_y,z),Vector3(74.,deck_y,z),"lower bridge eastbound")
		_walk(Vector3(74.,deck_y,z),Vector3(-70.,deck_y,z),"lower bridge westbound")
	# The two side paths of a deck fixture are visible standing clearance.
	# These offsets are outside the housing and mount but inside the old
	# construction placeholder during genuine show poses.
	for witness: Vector3 in [Vector3(5.,0.,1.75),Vector3(5.,4.,-1.75),
			Vector3(6.,0.,-1.75),Vector3(6.,2.,1.75)]:
		var index:=int(witness.x)
		hub._party_sweep=witness.y
		hub._update_party_beam_pose(index)
		await physics_frame
		await physics_frame
		var head:MeshInstance3D=hub._party_beam_heads[index]
		var z:=head.position.z+witness.z
		_walk(Vector3(110.7,deck_y,z),Vector3(114.7,deck_y,z),"outboard searchlight clearance")
		_walk(Vector3(114.7,deck_y,z),Vector3(110.7,deck_y,z),"inboard searchlight clearance")
		# Jump-height contact above the .60 m plinth must still stop the capsule.
		_blocked(Vector3(110.7,deck_y+.8,head.position.z),Vector3(114.7,deck_y+.8,head.position.z),"SearchlightHead")
	print("MERIDIAN PUBLIC BOUNDARIES: ",samples," samples; ",failures," failures")
	if failures==0:
		print("CRACKSHOT MERIDIAN PUBLIC BOUNDARIES PASS")
	quit(0 if failures==0 else 1)
