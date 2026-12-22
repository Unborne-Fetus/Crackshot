extends RefCounted
## Render-only asset; existing stylized poses and game rules remain unmodified.
# The pistol-only export does not ship this optional model.
static var Art: PackedScene:
	get:
		return load("res://art/sniper/crimson_jasper.glb") as PackedScene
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
	_extend_gold_exterior(cosmetic)
	_add_decorative_nose(chassis)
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



# Stretch only the existing gold visual from its rear edge. This is an
# instance transform for the display mesh, not an edit to the source
# asset, the dark tip, the shot origin, or any gameplay geometry.
static func _extend_gold_exterior(cosmetic: Node3D) -> void:
	var gold := cosmetic.find_child("Object_28",true,false) as MeshInstance3D
	if gold==null or gold.mesh==null or gold.mesh.get_surface_count()==0:
		return
	var finish := gold.mesh.surface_get_material(0)
	if finish==null or finish.resource_name!="Dark brass-gold":
		return
	var bounds := gold.get_aabb()
	var back := Vector3(bounds.position.x,0,0)
	var previous := gold.transform
	var stretched := previous.basis*Basis.from_scale(Vector3(1.17,1.0,1.0))
	gold.transform = Transform3D(stretched,previous.origin+previous.basis*back-stretched*back)


# Render-only stylized side trim: no tube, central volume, or gameplay nodes.
static func _add_decorative_nose(chassis: Node3D) -> void:
	var trim := Node3D.new()
	trim.name = "LongbreathDecorativeKeels"
	chassis.add_child(trim)
	var graphite := StandardMaterial3D.new()
	graphite.albedo_color = Color("#30323c")
	graphite.roughness = .48
	graphite.metallic = .39
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("#ad6844")
	enamel.roughness = .37
	enamel.metallic = .56
	for sign_x: float in [-1.0,1.0]:
		var piece := _trim_fin(Vector3(sign_x*.034,.026,-.91),Vector3(sign_x*.036,.006,-1.087),
			Vector2(.016,.018),Vector2(.008,.010),graphite)
		piece.name = "PortGraphiteKeel" if sign_x<0.0 else "StarboardGraphiteKeel"
		trim.add_child(piece)
		var inlay := _trim_fin(Vector3(sign_x*.048,.032,-.919),Vector3(sign_x*.042,.011,-1.075),
			Vector2(.0035,.0065),Vector2(.002,.003),enamel)
		inlay.name = "PortCopperAccent" if sign_x<0.0 else "StarboardCopperAccent"
		trim.add_child(inlay)

static func _trim_fin(base: Vector3, tip: Vector3, broad: Vector2, narrow: Vector2, finish: Material) -> MeshInstance3D:
	var corners := PackedVector3Array()
	for anchor: int in 2:
		var center := base if anchor==0 else tip
		var half_width := broad if anchor==0 else narrow
		for uv: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			corners.append(center+Vector3(half_width.x*uv.x,half_width.y*uv.y,0.0))
	var faces := [Vector4i(0,3,2,1),Vector4i(4,5,6,7),Vector4i(0,1,5,4),
		Vector4i(1,2,6,5),Vector4i(2,3,7,6),Vector4i(3,0,4,7)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for quad: Vector4i in faces:
		surface.set_smooth_group(-1)
		for i: int in [quad.x,quad.y,quad.z,quad.x,quad.z,quad.w]:
			surface.add_vertex(corners[i])
	surface.generate_normals()
	var piece := MeshInstance3D.new()
	piece.mesh = surface.commit()
	piece.material_override = finish
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece
