extends RefCounted
## Cosmetic Colt Navy assembly. Timers, capacity, damage and aim belong to Arsenal.
const Art := preload("res://art/pistol/blondie_navy.glb")
const Finish := preload("res://shaders/colt_navy_finish.gdshader")
const MUZZLE := Vector3(0,.0250594,-.456)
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
	return {"muzzle":MUZZLE,"action":hammer,"action_home":hammer.position,
		"feed":cylinder,"feed_home":cylinder.position,"hand_rest":Vector3(-.029,-.145,.059),
		"contact":hammer.position+Vector3(-.024,.025,.008),"shell":false,"foregrip":true,
		"recoil_move":0.0,"action_travel":0.0,"colt_navy":true}

static func pose(rig: Dictionary,t: float,loading: bool,shot: float) -> void:
	var hammer: Node3D = rig.action
	var cylinder: Node3D = rig.feed
	hammer.rotation.x = -.54*shot
	cylinder.rotation.z = -PI/3.0*shot
	if not loading:
		return
	# Animate the existing display mesh as a stylized silhouette only.
	# The arc is a screen-space art beat, not a model of a mechanism.
	var hand: Node3D = rig.offhand
	var home: Vector3 = rig.feed_home
	var rest: Vector3 = rig.hand_rest
	var fan := smoothstep(.13,.34,t)*(1.0-smoothstep(.61,.76,t))
	var brush := smoothstep(.35,.50,t)*(1.0-smoothstep(.57,.69,t))
	cylinder.position = home+Vector3(-.093,-.010,.054)*fan
	cylinder.rotation = Vector3(-.24,-.81,.12)*fan
	var entry := smoothstep(.18,.36,t)*(1.0-smoothstep(.70,.96,t))
	var glance := cylinder.position+Vector3(-.018,-.077,.085)
	hand.position = rest.lerp(glance,entry)+Vector3(.020,.049,-.030)*brush
	hand.rotation = Vector3(.28,-.06,-.48).lerp(Vector3(.80,-.29,-.49),entry)

static func dual_pose(rig: Dictionary,shot: float,side: int) -> void:
	var left_hammer: Node3D = rig.second_slide
	var left_cylinder: Node3D = rig.second_cylinder
	left_hammer.position = rig.second_slide_home
	left_hammer.rotation = Vector3(-.54*shot if side==1 else 0.0,0,0)
	left_cylinder.rotation = Vector3(0,0,-PI/3.0*shot if side==1 else 0.0)
	if rig.secondary.visible and side==1 and not bool(rig.get("reload_pose",false)):
		rig.action.rotation = Vector3.ZERO
		rig.feed.rotation = Vector3.ZERO
