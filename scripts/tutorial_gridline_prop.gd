extends RefCounted
## Bakes the game's normal Gridline chassis into a shared display-only prop.
## The training actor's original hitboxes, action timing and muzzle stay separate.
const Art := preload("res://scripts/arsenal_models.gd")
const Finish := preload("res://scripts/gridline_finish.gd")
const Opalite := preload("res://scripts/gridline_opalite.gd")
static var _standard: PackedScene

static func instantiate() -> Node3D:
	if _standard==null:
		var artist := Art.new()
		var rig := artist.build(1,"Gridline Automatic",Color("#64e9d0"))
		Finish.apply(rig)
		var effect := Opalite.new()
		effect.install(rig)
		var whole: Node3D = rig.model
		var chassis: Node3D = rig.chassis
		whole.remove_child(chassis)
		whole.free()
		chassis.name = "GridlineAutomaticDisplay"
		_save_visible_children(chassis,chassis)
		_standard = PackedScene.new()
		var status := _standard.pack(chassis)
		chassis.free()
		if status!=OK:
			_standard = null
			push_error("Training Gridline display could not be prepared.")
			return Node3D.new()
	return _standard.instantiate()

static func _save_visible_children(parent: Node3D, root: Node3D) -> void:
	for node in parent.get_children():
		if node is not Node3D:
			continue
		if not node.visible:
			node.free()
		else:
			node.owner = root
			_save_visible_children(node,root)
