extends Node3D
## Virtual costume prop; no gameplay, collision, or real-world geometry fitting.
const Shell := preload("res://art/player/bold_seal_holster.glb")
const ExistingSidearmArt := preload("res://art/pistol/blondie_navy.glb")
const SHELL_SCALE := .235
const BELT_OFFSET := Vector3(.218,.004,-.016)
var _grip: Node3D

static func attach(parent: Node3D, mount: Transform3D) -> Node3D:
	var holder := Node3D.new()
	holder.name = "BoldSealRightHip"
	holder.set_script(load("res://scripts/player_holster.gd"))
	holder.transform = mount
	parent.add_child(holder)
	holder.call("_build")
	return holder

func _build() -> void:
	var shell := Shell.instantiate() as Node3D
	shell.name = "BoldSealLeather"
	add_child(shell)
	shell.transform = Transform3D(Basis(Vector3.UP,PI*.5).scaled_local(Vector3.ONE*SHELL_SCALE),Vector3(.016,-.326,-.025))
	for mesh: MeshInstance3D in shell.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Reuse only the visible game-art handle, not a second full held model.
	_grip = Node3D.new()
	_grip.name = "RestingSidearmHandle"
	add_child(_grip)
	var original := ExistingSidearmArt.instantiate() as Node3D
	var bounds := AABB()
	for label: String in ["WalnutLeft","WalnutRight","SilverSnakeRight","SilverSnakeLeft"]:
		var old := original.find_child(label,true,false) as MeshInstance3D
		if old==null or old.mesh==null:
			continue
		var view := MeshInstance3D.new()
		view.name = label
		view.mesh = old.mesh
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_grip.add_child(view)
		view.transform = old.transform
		var part: AABB = old.transform*old.get_aabb()
		bounds = part if bounds.size.is_zero_approx() else bounds.merge(part)
	original.free()
	var art_pose := (Basis(Vector3.UP,PI*.5)*Basis(Vector3.RIGHT,-PI*.5)).scaled_local(Vector3.ONE*.64)
	_grip.transform = Transform3D(art_pose,Vector3(.017,.006,.01)-art_pose*bounds.get_center())
	set_seated(true)

func set_seated(seated: bool, arrival := 1.0) -> void:
	_grip.visible = seated
	# A small costume-only settle sells the swap without adding input delay.
	if not has_meta(&"grip_rest"):
		set_meta(&"grip_rest",_grip.position)
	var rest: Vector3 = get_meta(&"grip_rest")
	_grip.position = rest+Vector3.UP*.052*(1.0-clampf(arrival,0.0,1.0))

func reference_point() -> Vector3:
	return to_global(Vector3(.018,.042,.006))

static func attach_standing_preview(wrapper: Node3D) -> void:
	var skeleton := wrapper.find_children("*","Skeleton3D",true,false)
	if skeleton.is_empty():
		return
	var host := skeleton[0] as Skeleton3D
	if host.find_bone("pelvis")<0:
		return
	var anchor := BoneAttachment3D.new()
	anchor.name = "AccessoryPelvisAnchor"
	anchor.bone_name = "pelvis"
	host.add_child(anchor)
	attach(anchor,Transform3D(Basis.IDENTITY.scaled_local(Vector3.ONE/.72),BELT_OFFSET/.72))
