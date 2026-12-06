extends RefCounted
## Cosmetic Colt Navy assembly. Timers, capacity, damage and aim belong to Arsenal.
const Art := preload("res://art/pistol/blondie_navy.glb")
const Finish := preload("res://shaders/colt_navy_finish.gdshader")
const MUZZLE := Vector3(0,.0250594,-.456)
const VISUAL_ANCHOR := Vector3(.026,-.026,-.028)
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
	# A small cluster of stylized in-game refill props, hidden outside this pose.
	var refill := Node3D.new()
	refill.name = "ReloadRefillVisual"
	parent.add_child(refill)
	refill.hide()
	var glint := BoxMesh.new()
	glint.size = Vector3(.009,.017,.009)
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color("#c69b5b")
	finish.metallic = .54
	finish.roughness = .43
	glint.material = finish
	for i in 6:
		var bit := MeshInstance3D.new()
		bit.mesh = glint
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		refill.add_child(bit)
		bit.position = Vector3(.013 * (i%3-1),0,.014 * (i/3.0-.83))
	return {"refill_visual":refill,"muzzle":MUZZLE,"action":hammer,"action_home":hammer.position,
		"feed":cylinder,"feed_home":cylinder.position,"hand_rest":Vector3(-.029,-.145,.059),
		"contact":hammer.position+Vector3(-.024,.025,.008),"shell":false,"foregrip":true,
		"recoil_move":0.0,"action_travel":0.0,"colt_navy":true}

static func pose(rig: Dictionary,t: float,loading: bool,shot: float) -> void:
	var hammer: Node3D = rig.action
	var cylinder: Node3D = rig.feed
	var refill: Node3D = rig.refill_visual
	refill.hide()
	hammer.rotation.x = -.54*shot
	cylinder.rotation.z = -PI/3.0*shot
	if not loading:
		return
	# The existing cylinder pivots about a fixed art-space contact, rather
	# than translating away. This is only a posed game mesh.
	var hand: Node3D = rig.offhand
	var home: Vector3 = rig.feed_home
	var rest: Vector3 = rig.hand_rest
	var opened := smoothstep(.068,.185,t) * (1.0-smoothstep(.785,.865,t))
	var turn := Basis.from_euler(Vector3(-.17,-.39,.64)*opened)
	cylinder.transform = Transform3D(turn,home+VISUAL_ANCHOR-turn*VISUAL_ANCHOR)
	var hammer_back := smoothstep(.095,.19,t)*(1.0-smoothstep(.805,.87,t))
	var hammer_settle := smoothstep(.846,.88,t)*(1.0-smoothstep(.897,.965,t))
	hammer.rotation.x = -.76*hammer_back+.18*hammer_settle
	var reach := smoothstep(.445,.595,t)*(1.0-smoothstep(.705,.81,t))
	var seat := smoothstep(.58,.675,t)
	var below := rest + Vector3(-.11,-.21,.055)
	var staged := cylinder.position+Vector3(-.041,-.051,.092)
	var place := cylinder.position+Vector3(-.008,-.043,.044)
	hand.position = below.lerp(staged.lerp(place,seat),reach)
	hand.rotation = Vector3(.22,.14,-.52).lerp(Vector3(.78,-.28,-.58),reach)
	hand.visible = t>.448 and t<.797
	refill.visible = t>.515 and t<.677
	if refill.visible:
		refill.position = hand.position+Vector3(.036,.051,-.046)
		refill.rotation = hand.rotation*.60

static func dual_pose(rig: Dictionary,shot: float,side: int) -> void:
	var left_hammer: Node3D = rig.second_slide
	var left_cylinder: Node3D = rig.second_cylinder
	left_hammer.position = rig.second_slide_home
	left_hammer.rotation = Vector3(-.54*shot if side==1 else 0.0,0,0)
	left_cylinder.rotation = Vector3(0,0,-PI/3.0*shot if side==1 else 0.0)
	if rig.secondary.visible and side==1 and not bool(rig.get("reload_pose",false)):
		rig.action.rotation = Vector3.ZERO
		rig.feed.rotation = Vector3.ZERO
