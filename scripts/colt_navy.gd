extends RefCounted
## Cosmetic Colt Navy assembly. Timers, capacity, damage and aim belong to Arsenal.
const Art := preload("res://art/pistol/blondie_navy.glb")
const Finish := preload("res://shaders/colt_navy_finish.gdshader")
const MUZZLE := Vector3(0,.0250594,-.456)
const VISUAL_ANCHOR := Vector3(.026,-.026,-.028)
const DROP_PHASE := .395
const SEAT_PHASE := .662
const PALM := Vector3(-.042,-.012,.012)
static var _finishes: Dictionary = {}

static func build(parent: Node3D) -> Dictionary:
	var exterior := Art.instantiate() as Node3D
	exterior.name = "ColtNavyExterior"
	parent.add_child(exterior)
	for mesh: MeshInstance3D in exterior.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if original==null or original.resource_name=="Navy dark recess":
				continue
			var label := original.resource_name
			if not _finishes.has(label):
				var material := ShaderMaterial.new()
				material.shader = Finish
				material.resource_name = label
				material.set_shader_parameter(&"base_tint",original.albedo_color)
				material.set_meta(&"workshop_bake_tint",original.albedo_color)
				material.set_shader_parameter(&"finish",["Navy blued steel","Navy case hardened steel",
					"Navy oiled walnut","Navy aged brass","Navy silver snake"].find(label))
				_finishes[label] = material
			mesh.set_surface_override_material(surface,_finishes[label])
	var hammer := exterior.find_child("ArticulatedHammer",true,false) as Node3D
	var cylinder := exterior.find_child("ReloadCylinder",true,false) as Node3D
	for part: Node3D in [hammer,cylinder]:
		var local := part.transform
		part.owner = null
		for descendant: Node in part.find_children("*","",true,false):
			descendant.owner = null
		part.get_parent().remove_child(part)
		parent.add_child(part)
		part.transform = local
	# Paired game-only visual groups: face highlights and the matching
	# moving refill. No colliders, inventory, or imported model edits.
	var seated := _round_visuals(cylinder,"SeatedRoundVisuals",false)
	var refill := _round_visuals(parent,"ReloadRefillVisual",true)
	return {"refill_visual":refill,"seated_visual":seated,"muzzle":MUZZLE,"action":hammer,"action_home":hammer.position,
		"feed":cylinder,"feed_home":cylinder.position,"hand_rest":Vector3(-.029,-.145,.059),
		"contact":hammer.position+Vector3(-.024,.025,.008),"shell":false,"foregrip":true,
		"recoil_move":0.0,"action_travel":0.0,"colt_navy":true}

static func _reload_paint(tint: Color, metal: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.metallic = metal
	paint.roughness = .47
	paint.emission_enabled = true
	paint.emission = tint
	paint.emission_energy_multiplier = .12
	return paint

static func _reload_shape(parent: Node3D, label: String, shape: Mesh, at: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = shape
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)

static func _round_visuals(parent: Node3D, label: String, incoming: bool) -> Node3D:
	var group := Node3D.new()
	group.name = label
	parent.add_child(group)
	group.position.z = .0364
	group.hide()
	# Readable, stylized props. The moving group has colored depth, while
	# seated markers remain shallow enough not to protrude through the art.
	var rim := CylinderMesh.new()
	rim.top_radius = .0069
	rim.bottom_radius = .0071
	rim.height = .003
	rim.radial_segments = 12
	rim.rings = 0
	rim.material = _reload_paint(Color("#dcb06b"),.62)
	var inset := CylinderMesh.new()
	inset.top_radius = .0037
	inset.bottom_radius = .0037
	inset.height = .0013
	inset.radial_segments = 10
	inset.rings = 0
	inset.material = _reload_paint(Color("#715342"),.36)
	var body := CapsuleMesh.new()
	body.radius = .00565
	body.height = .024
	body.radial_segments = 12
	body.rings = 3
	body.material = _reload_paint(Color("#bb864e"),.61)
	var crown := SphereMesh.new()
	crown.radius = .0051
	crown.height = .010
	crown.radial_segments = 12
	crown.rings = 4
	crown.material = _reload_paint(Color("#645650"),.47)
	for i in 6:
		var bit := Node3D.new()
		bit.name = "ReloadProp%d"%i
		group.add_child(bit)
		var angle := float(i)*TAU/6.0
		bit.position = Vector3(cos(angle)*.017,sin(angle)*.017,0)
		bit.rotation.x = -PI*.5
		_reload_shape(bit,"BrassRim",rim,Vector3.ZERO)
		_reload_shape(bit,"Inset",inset,Vector3(0,-.0017,0))
		if incoming:
			_reload_shape(bit,"Volume",body,Vector3(0,.012,0))
			_reload_shape(bit,"ContrastTip",crown,Vector3(0,.023,0))
	return group

static func pose(rig: Dictionary,t: float,loading: bool,shot: float) -> void:
	var hammer: Node3D = rig.action
	var cylinder: Node3D = rig.feed
	var refill: Node3D = rig.refill_visual
	var seated: Node3D = rig.seated_visual
	refill.hide()
	seated.hide()
	hammer.rotation.x = -.54*shot
	cylinder.rotation.z = -PI/3.0*shot
	if not loading:
		return
	# The existing cylinder pivots about a fixed art-space contact, rather
	# than translating away. This is only a posed game mesh.
	var hand: Node3D = rig.offhand
	var home: Vector3 = rig.feed_home
	var rest: Vector3 = rig.hand_rest
	var opened := smoothstep(.121,.154,t) * (1.0-smoothstep(.824,.844,t))
	var turn := Basis.from_euler(Vector3(-.17,-.39,.64)*opened)
	var art_scale: float = rig.get("sidearm_scale",1.0)
	var anchor := VISUAL_ANCHOR*art_scale
	cylinder.transform = Transform3D(turn.scaled_local(Vector3.ONE*art_scale),home+anchor-turn*anchor)
	seated.visible = opened>.10 and (t<DROP_PHASE or t>=SEAT_PHASE)
	var hammer_back := smoothstep(.095,.19,t)*(1.0-smoothstep(.805,.87,t))
	var hammer_settle := smoothstep(.846,.88,t)*(1.0-smoothstep(.897,.965,t))
	hammer.rotation.x = -.76*hammer_back+.18*hammer_settle
	var reach := smoothstep(.45,.60,t)*(1.0-smoothstep(.707,.81,t))
	var seat := smoothstep(.565,SEAT_PHASE,t)
	var below := rest + Vector3(-.11,-.21,.055)
	var staged := cylinder.transform*Vector3(-.016,-.042,.108)
	var place := cylinder.transform*Vector3(-.012,-.019,.042)
	var contact := staged.lerp(place,seat)
	var palm: Node3D = hand.get_node("PaddedGlove")
	var palm_mark := palm.transform*Vector3(.007,.012,-.030)
	hand.rotation = Vector3(.22,.14,-.52).lerp(Vector3(.66,-.31,-.51),reach)
	hand.position = below.lerp(contact-hand.basis*palm_mark,reach)
	hand.visible = t>.448 and t<.797
	refill.visible = t>.52 and t<SEAT_PHASE
	if refill.visible:
		refill.transform = cylinder.transform*Transform3D(Basis.IDENTITY,
			Vector3(-.012,-.020,.100).lerp(seated.position,seat))

static func dual_pose(rig: Dictionary,shot: float,side: int) -> void:
	var left_hammer: Node3D = rig.second_slide
	var left_cylinder: Node3D = rig.second_cylinder
	left_hammer.position = rig.second_slide_home
	left_hammer.rotation = Vector3(-.54*shot if side==1 else 0.0,0,0)
	left_cylinder.rotation = Vector3(0,0,-PI/3.0*shot if side==1 else 0.0)
	if rig.secondary.visible and side==1 and not bool(rig.get("reload_pose",false)):
		rig.action.rotation = Vector3.ZERO
		rig.feed.rotation = Vector3.ZERO
