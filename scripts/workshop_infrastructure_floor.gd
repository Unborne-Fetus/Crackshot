extends RefCounted
const SignFit := preload("res://scripts/physical_sign_fit.gd")
## An enclosed walkable mezzanine over the south wing, with two access points.
## Using the relay ladder marker keeps ordinary movement, descent and pose.
const HEIGHT := 6.6
const CEILING := HEIGHT + 6.3
const SHAFT_LENGTH := 2.70
const RUNG_SPACING := .39
const FIRST_RUNG := .23
# A second shaft is just beyond the central rotunda, not at the end of the gallery.
const NEAR_LIP := 8.60
const NEAR_HALF_WIDTH := .95

static func build(room: Node3D, start_z: float, end_z: float, half_width: float,
		shell: Material, steel: Material, amber: Material, lamp: Material) -> void:
	var lip := end_z-SHAFT_LENGTH
	var depth := end_z-start_z
	var center := (start_z+end_z)*.5
	var span := half_width*2.0
	var wall_bottom := HEIGHT-.34 # overlap the lower side walls at the shaft
	var upper := (wall_bottom+CEILING)*.5
	var upper_h := CEILING-wall_bottom+.08
	# The original lower roof serves as the deck. Only the climb bay has
	# an opening in it. A half-width advance through the ladder is clear.
	room._box(Vector3(0,CEILING+.15,center),Vector3(span,.30,depth),shell,"InfrastructureRoof",true)
	for side: float in [-1.0,1.0]:
		room._box(Vector3(side*(half_width+.16),upper,center),Vector3(.32,upper_h,depth+.32),shell,"InfrastructureWall",true)
		var rail_width := half_width-.87
		room._box(Vector3(side*(half_width+.87)*.5,HEIGHT+.54,lip-.10),
			Vector3(rail_width,1.08,.16),steel,"InfrastructureShaftGuard",true)
	for end: float in [start_z,end_z]:
		room._box(Vector3(0,upper,end),Vector3(span+.64,upper_h,.32),shell,"InfrastructureEndWall",true)
	var rungs: Array[Vector3] = []
	_ladder(room,"InfrastructureLadder",lip,steel,rungs)
	_ladder(room,"CentralInfrastructureLadder",NEAR_LIP,steel,rungs)
	room._display_batch(rungs,Vector3(1.25,.07,.10),amber,"InfrastructureLadderRungs")
	# Guard the three closed edges of the near shaft and leave the central
	# north opening clear for the existing forward dismount/backward descent.
	for side: float in [-1.,1.]:
		room._box(Vector3(side*(NEAR_HALF_WIDTH+.08),HEIGHT+.54,NEAR_LIP+SHAFT_LENGTH*.5),
			Vector3(.13,1.08,SHAFT_LENGTH+.16),steel,"CentralShaftSideGuard",true)
	room._box(Vector3(0,HEIGHT+.54,NEAR_LIP+SHAFT_LENGTH+.07),
		Vector3(NEAR_HALF_WIDTH*2.+.27,1.08,.13),steel,"CentralShaftEndGuard",true)
	var central_guide: Label3D = room._cloth_label("UPPER FLOOR / INFRASTRUCTURE",Vector3(0,2.9,NEAR_LIP+.3),Color("#ffe1ab"),.008,13.)
	central_guide.rotation.y = PI
	central_guide.name = "CentralUpperGuide"
	SignFit.fit(central_guide,Vector2(5.6,.42))
	var guide: Label3D = room._cloth_label("UPPER FLOOR / INFRASTRUCTURE\n  WALK AROUND, THEN MOVE TOWARD RUNGS",Vector3(0,2.62,lip+.35),Color("#ffe1ab"),.008,16.)
	guide.rotation.y = PI
	guide.name = "FarUpperGuide"
	SignFit.fit(guide,Vector2(6.2,.82))
	var descent: Label3D = room._cloth_label("FACE THE EXHIBITS / BACK UP TO DESCEND",Vector3(0,HEIGHT+2.05,lip-1.65),Color("#ffe1ab"),.007,11.)
	descent.rotation.y = PI
	descent.name = "UpperDescentGuide"
	SignFit.fit(descent,Vector2(6.2,.40))
	# Keep the horizontal approach legible even though the nearest former
	# south ceiling fixture had to stay clear of the climb opening.
	room._box(Vector3(0,HEIGHT-.40,lip-2.1),Vector3(span*.55,.10,.15),lamp,"InfrastructureApproachFixture")
	var approach := OmniLight3D.new()
	approach.name = "InfrastructureApproachLight"
	approach.position = Vector3(0,HEIGHT-.68,lip-2.1)
	approach.light_color = Color("#ffdfb0")
	approach.light_energy = 1.65
	approach.omni_range = 11.0
	room.add_child(approach)
	# Space the light banks across the extended exhibit hall.
	var light_count := maxi(3,ceili(depth/8.0))
	# One decorative mesh keeps the mounting row to one additional draw.
	var seats := SurfaceTool.new()
	seats.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seat_box := BoxMesh.new()
	seat_box.size = Vector3(span*.72+.10,.15,.20)
	for i in light_count:
		var z := lerpf(start_z+2.,end_z-2.,float(i)/float(light_count-1))
		# Recess the backing into both surfaces without lowering the lens.
		seats.append_from(seat_box,0,Transform3D(Basis.IDENTITY,Vector3(0,CEILING-.065,z)))
		room._box(Vector3(0,CEILING-.18,z),Vector3(span*.72,.10,.15),lamp,"InfrastructureFixture%d" % i)
		var omni := OmniLight3D.new()
		omni.name = "InfrastructureLight%d" % roundi(z*10.)
		omni.position = Vector3(0,CEILING-.44,z)
		omni.light_color = Color("#e4effa")
		omni.light_energy = .96
		omni.omni_range = 10.
		room.add_child(omni)
	var mounting_row := MeshInstance3D.new()
	mounting_row.name = "UpperCeilingLensSeats"
	mounting_row.mesh = seats.commit()
	mounting_row.material_override = steel
	mounting_row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(mounting_row)

static func _ladder(room: Node3D, label: String, lip: float, steel: Material, rungs: Array[Vector3]) -> void:
	var marker := Marker3D.new()
	marker.name = label
	marker.position = Vector3(0,0,lip+.70)
	marker.set_meta(&"rise",HEIGHT)
	if label=="CentralInfrastructureLadder":
		marker.set_meta(&"north_approach_only",true)
		# Keep the active bay at the actual ladder, not across the two
		# lower walk guides 1.32 m from the centerline.
		marker.set_meta(&"mount_half_width",NEAR_HALF_WIDTH-.10)
	marker.set_meta(&"rung_origin",Vector3(0,FIRST_RUNG,-.28))
	marker.set_meta(&"rung_spacing",RUNG_SPACING)
	var count := ceili((HEIGHT+.65-FIRST_RUNG)/RUNG_SPACING)
	marker.set_meta(&"rung_count",count)
	room.add_child(marker)
	marker.add_to_group(&"relay_ladder")
	for i in count:
		rungs.append(marker.position+Vector3(0,FIRST_RUNG+i*RUNG_SPACING,-.28))
	for side: float in [-1.0,1.0]:
		room._box(marker.position+Vector3(side*.66,(HEIGHT+.84)*.5,-.28),
			Vector3(.11,HEIGHT+.84,.13),steel,label+"Upright")
