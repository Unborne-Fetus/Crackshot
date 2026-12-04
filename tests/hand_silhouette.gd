extends SceneTree
const Models = preload("res://scripts/arsenal_models.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("HAND SILHOUETTE FAIL: ",label)

func fingerprints(hand: Node3D,dir: float,label: String) -> void:
	var padded := hand.get_node("PaddedGlove")
	var palm := padded.get_node("PaddedPalm") as MeshInstance3D
	var box := palm.mesh.get_aabb()
	check(box.size.x>.076 and box.size.x<.099 and box.size.y<.067,"adult palm proportions: "+label)
	var surface := palm.mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
	var indexed: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	check(normals.size()>60 and indexed.size()>200,"curved padded palm uses varied smooth normals: "+label)
	check(not palm.material_override.emission_enabled,"gloves don't use emissive geometry: "+label)
	var middle := padded.get_node("Finger1") as Node3D
	var pinky := padded.get_node("Finger3") as Node3D
	var thumb := padded.get_node("OpposedThumb") as Node3D
	var middle_mesh := middle.get_child(0) as MeshInstance3D
	var pinky_mesh := pinky.get_child(0) as MeshInstance3D
	var digits := Vector2((middle_mesh.mesh.get_aabb().size as Vector3).z,(pinky_mesh.mesh.get_aabb().size as Vector3).z)
	check(digits.x>digits.y+.007,"separate finger lengths, not four matching blocks: "+label)
	check(thumb.position.x*dir>0.0,"thumb opposes on the correct hand: "+label)
	check(padded.has_node("Finger0") and padded.has_node("Finger2"),"all four finger paths are present: "+label)

func _run() -> void:
	var artist := Models.new()
	var stage := Node3D.new()
	root.add_child(stage)
	var shotgun := artist.build(0,"Visual Test Shotgun",Color.CORAL)
	root.add_child(shotgun.model)
	var pistol := artist.build(2,"Visual Test Pistol",Color.CORAL)
	root.add_child(pistol.model)
	fingerprints(shotgun.firing,-1,"shotgun trigger")
	fingerprints(shotgun.offhand,1,"shotgun foregrip")
	check(absf(shotgun.offhand.get_node("PaddedGlove").rotation.z)>.63,"foregrip palm cups the rail")
	var relaxed := shotgun.firing.get_node("PaddedGlove/Finger0").get_child(0) as MeshInstance3D
	var wrapped := shotgun.firing.get_node("PaddedGlove/Finger1").get_child(0) as MeshInstance3D
	check(wrapped.mesh.get_aabb().size.y>relaxed.mesh.get_aabb().size.y+.014,"trigger pose extends index and curls gripping fingers")
	var finisher := artist.build_field_glove(stage,"MeleeBrace",true,true)
	fingerprints(finisher.node,1,"finisher brace")
	check(finisher.fingers.size()==4 and finisher.fingers[0]==finisher.node.get_node("PaddedGlove/Finger0"),"curled finisher animations still steer loaded digits")
	artist.apply_form(pistol,1.0,0.0)
	check(pistol.offhand_skin.visible and not pistol.offhand.get_node("PaddedGlove").visible,"dual stance swaps palm cup to a real left trigger grip")
	fingerprints(pistol.offhand_skin,1,"offhand trigger")
	artist.apply_pose(pistol,0.0,false,0.0)
	artist.apply_form(pistol,0.0,0.0)
	check(not pistol.offhand_skin.visible and pistol.offhand.get_node("PaddedGlove").visible,"dual expiry restores the pistol support palm")
	var sleeve := artist.build_suit_link(stage,"Forearm",true,false)
	var surface := sleeve.get_child(0) as MeshInstance3D
	var vertices: PackedVector3Array = surface.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(absf(vertices[0].x)>absf(vertices[vertices.size()-15].x)+.004,"sleeve narrows toward a fitted wrist")
	check(sleeve.get_child_count()==1,"forearm silhouette uses continuous cloth, not hard prongs")
	if failures==0:
		print("CRACKSHOT HAND SILHOUETTE PASS: rounded human palms, uneven digits, mirrored thumbs and tapered sleeves")
	quit(1 if failures else 0)
