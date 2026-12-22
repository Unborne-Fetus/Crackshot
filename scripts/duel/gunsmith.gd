extends Node3D
## The preview and the player's rig use independent copies of the Navy materials.
const Navy := preload("res://scripts/colt_navy.gd")
const NAMES := ["OLD FAITHFUL","COPPERHEAD","GLACIER","JADE ACE","WILDFIRE","EL DORADO"]
const GOALS := ["Standard finish","Win a campaign bounty","Land 5 duel headshots","Score 4,000 in Gallery","Score 1,000 in Crossfire","Earn all 15 bounty stars"]
# Barrel, frame, grip, furniture and inlay.
const COLORS := [
	[],
	["b96038","512529","59291c","f8bb53","ffe4a1"],
	["b5e2ff","487899","234363","ddddef","5bddff"],
	["138472","164748","172a34","fbc45e","ffe5a2"],
	["a32132","58131c","2d1c27","f59939","ffe27a"],
	["ffbb40","b77319","ffead0","fff2ba","30243a"]
]
var index := 0
var display: Array[ShaderMaterial] = []
var equipped: Array[ShaderMaterial] = []
var profile
var pivot: Node3D

func setup(weapon: Node3D, ledger) -> void:
	profile = ledger
	equipped = _copy_finishes(weapon)
	if not available(profile.finish):
		profile.finish = 0
	_color(equipped,profile.finish)
	hide()

func _copy_finishes(model: Node3D) -> Array[ShaderMaterial]:
	var painted := {}
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh:
			continue
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as ShaderMaterial
			if not mat or mat.shader!=Navy.Finish:
				continue
			if not painted.has(mat):
				painted[mat] = mat.duplicate()
			mesh.set_surface_override_material(i,painted[mat])
	var unique: Array[ShaderMaterial] = []
	unique.assign(painted.values())
	return unique

func open() -> void:
	if display.is_empty():
		pivot = Node3D.new()
		add_child(pivot)
		var model := Node3D.new()
		model.position = Vector3(0,.046,.172)
		pivot.add_child(model)
		var rig := Navy.build(model)
		rig.refill_visual.hide()
		display = _copy_finishes(model)
		var backing := MeshInstance3D.new()
		var cloth := StandardMaterial3D.new()
		cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cloth.albedo_texture = preload("res://art/basin_cloud_detail.png")
		cloth.albedo_color = Color("27314a")
		backing.mesh = QuadMesh.new()
		backing.mesh.size = Vector2(8.,5.)
		backing.material_override = cloth
		backing.position.z = -.64
		backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(backing)
		var light := OmniLight3D.new()
		light.position = Vector3(-.15,.31,.32)
		light.light_color = Color("ffe8c7")
		light.omni_range = .92
		light.light_energy = .66
		add_child(light)
	index = profile.finish
	browse(0)
	show()

func layout(aspect: float, time: float) -> void:
	position = Vector3(aspect*.16,0,-1.)
	scale = Vector3.ONE*minf(.85,aspect*.428)
	if aspect<1.36:
		position = Vector3(0,.21,-1.)
		scale = Vector3.ONE*minf(.56,aspect*.79)
	pivot.rotation = Vector3(.12,1.36+sin(time*.72)*.33,-.18)

func available(i: int) -> bool:
	return [true,profile.medal_count()>=1,profile.stats.precision>=5,profile.stats.gallery>=4000,profile.stats.crossfire>=1000,profile.medal_count()==15][i]

func browse(step: int) -> void:
	index = posmod(index+step,NAMES.size())
	_color(display,index)

func reset_finish() -> void:
	index = 0
	_color(display,0)
	_color(equipped,0)

func equip() -> void:
	if available(index):
		profile.finish = index
		_color(equipped,index)
		profile.save()

func _color(materials: Array[ShaderMaterial], skin: int) -> void:
	for mat in materials:
		var kind: int = mat.get_shader_parameter("finish")
		var tint: Color = mat.get_meta("workshop_bake_tint")
		if skin>0:
			tint = Color(COLORS[skin][kind])
		mat.set_shader_parameter("base_tint",tint)
		mat.set_shader_parameter("custom_finish",skin!=0)
