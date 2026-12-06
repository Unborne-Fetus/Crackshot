extends RefCounted
## Render-only asset; existing stylized poses and game rules remain unmodified.
const Art := preload("res://art/sniper/crimson_jasper.glb")
const SOURCE_SPAN := 8.928634
const VIEW_SPAN := 1.281
const SCALE := VIEW_SPAN / SOURCE_SPAN

static func install(rig: Dictionary) -> void:
	var chassis: Node3D = rig.chassis
	var feed: Node3D = rig.feed
	var cosmetic := Art.instantiate() as Node3D
	var mounted_part := cosmetic.find_child("vss 10rnd mag empty_2",true,false) as Node3D
	if mounted_part==null:
		cosmetic.free()
		return
	cosmetic.name = "CrimsonJasperExterior"
	cosmetic.transform = Transform3D(Basis(Vector3.UP,PI*.5).scaled(Vector3.ONE*SCALE),
		Vector3(0.0,-0.006,-.333))
	var local_feed := mounted_part.transform
	var parent := mounted_part.get_parent() as Node3D
	while parent!=cosmetic:
		local_feed = parent.transform*local_feed
		parent = parent.get_parent() as Node3D
	for child: Node in chassis.get_children():
		if child==rig.feed or child==rig.action:
			for legacy: Node3D in child.get_children():
				legacy.hide()
		elif child!=rig.sleek_mag and child is Node3D:
			child.hide()
	chassis.add_child(cosmetic)
	mounted_part.owner = null
	for child: Node in mounted_part.find_children("*","",true,false):
		child.owner = null
	mounted_part.get_parent().remove_child(mounted_part)
	mounted_part.name = "ForgedCarbonDisplay"
	feed.add_child(mounted_part)
	mounted_part.transform = feed.transform.affine_inverse()*cosmetic.transform*local_feed
	for group: Node3D in [cosmetic,mounted_part]:
		for piece: MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
