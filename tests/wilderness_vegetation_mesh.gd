extends SceneTree
const Flora := preload("res://scripts/basin_flora.gd")
var failures := 0

func _initialize() -> void:
	var before := Flora.new()
	var after := Flora.new()
	var material := StandardMaterial3D.new()
	var added_trees := 0
	var added_plants := 0
	for i in Flora.LARGE_NAMES.size():
		var a := before.canopy(i,material)
		var b := after.canopy(i,material,true)
		_check(before.trunks[i].to_byte_array()==after.trunks[i].to_byte_array(),"unchanged trunk proxy "+str(i))
		added_trees+=_compare(a,b,"canopy "+str(i),1400)
	for i in Flora.GROUND_NAMES.size():
		var a := before.understory(i,material)
		var b := after.understory(i,material,true)
		added_plants+=_compare(a,b,"understory "+str(i),280)
	print("WILDERNESS VEGETATION: six canopies +",added_trees," triangles; 18 understories +",added_plants," triangles")
	if failures==0: print("CRACKSHOT WILDERNESS VEGETATION MESH PASS")
	quit(0 if failures==0 else 1)

func _compare(a: Mesh,b: Mesh,label: String,budget: int) -> int:
	var old_faces := a.get_faces()
	var new_faces := b.get_faces()
	var added := (new_faces.size()-old_faces.size()) / 3
	var surfaces: Array = b.get("_surfaces")
	var lods: Array = surfaces[0].get("lods",[])
	_check(lods.size()==2,label+" one coarse level")
	if lods.size()==2:
		var indices: PackedByteArray=lods[1]
		_check(indices.size()==old_faces.size()*2,label+" original coarse index count")
		if indices.size()==old_faces.size()*2:
			for i in old_faces.size():
				if indices.decode_u16(i*2)!=i:
					_check(false,label+" retained exact coarse indices")
					break
	_check(added>0 and added<=budget,"triangle budget "+label+" "+str(added))
	for i in old_faces.size():
		if new_faces[i]!=old_faces[i]:
			_check(false,"original geometry unchanged "+label)
			break
	for point in new_faces:
		if not point.is_finite():
			_check(false,"finite geometry "+label)
			break
	return added

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		printerr("VEGETATION MESH FAIL: ",label)
