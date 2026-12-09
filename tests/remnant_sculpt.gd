extends SceneTree
const Enemy = preload("res://scripts/enemy.gd")
const Art = preload("res://scripts/remnant_sculpt.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT REMNANT SCULPT FAIL: ",label)

func _make(archetype: int, crowd: bool, x: float) -> Enemy:
	var guard := Enemy.new()
	guard.remnant_archetype = archetype
	guard.exterior_creature = true
	guard.fortress_crowd = crowd
	guard.position.x = x
	root.add_child(guard)
	guard.active = false
	return guard

func _triangles(instance: MeshInstance3D) -> int:
	return instance.mesh.surface_get_array_index_len(0) / 3

func _back_folds(instance: MeshInstance3D, shape: int) -> int:
	var points: PackedVector3Array = instance.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var count := 0
	for sign_: float in [-1.,1.]:
		for row in 2:
			var point := Vector3(sign_*(.16+.018*shape+.009*row),.210+.084*row,.279-.016*row)
			for p: Vector3 in points:
				if p.distance_to(point)<.008:
					count+=1
					break
	return count

func _check_saddle_detail() -> void:
	var pivot := Node3D.new()
	root.add_child(pivot)
	var paint := StandardMaterial3D.new()
	var coarse_hasher := HashingContext.new()
	coarse_hasher.start(HashingContext.HASH_SHA256)
	var added_total := 0
	for form in Art.FORM_COUNT:
		for side: float in [-1.0,1.0]:
			var near := Art.part(pivot,"ShoulderSaddle",form,side,paint)
			var distant := Art.part(pivot,"ShoulderSaddle",form,side,paint,true)
			var data: Dictionary = near.mesh.get_meta(&"fitted_seam_contact",{})
			var coarse: Array=distant.mesh.surface_get_arrays(0)
			for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_COLOR]:
				coarse_hasher.update(var_to_bytes(coarse[channel]))
			_expect(not distant.mesh.has_meta(&"fitted_seam_contact") and distant.mesh.get_surface_count()==1,
				"crowd keeps the plain one-draw shoulder; no relief geometry")
			if "--saddle-baseline" in OS.get_cmdline_user_args():
				continue
			var crests: PackedVector3Array = data.get("crest",PackedVector3Array())
			var seats: PackedVector3Array = data.get("anchors",PackedVector3Array())
			var prior_bounds: AABB = data.get("prior_bounds",AABB())
			var extra: int = _triangles(near)-int(data.get("prior_triangles",0))
			var count := 1 if form%3==0 else 2
			_expect(crests.size()==count and seats.size()==count*4 and extra==count*6 and near.mesh.get_surface_count()==1
				and near.get_aabb().is_equal_approx(prior_bounds),
				"fitted sacrificial scales in one draw with same close silhouette bounds for form %d and side %d"%[form,int(side)])
			added_total+=extra
			var arrays := near.mesh.surface_get_arrays(0)
			var draw_points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var draw_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for crest: Vector3 in crests:
				var front_faces := 0
				for i in draw_points.size():
					if draw_points[i].distance_to(crest)<.001 and draw_normals[i].y>.10:
						front_faces+=1
				_expect(front_faces==4,"top relief faces wind toward the visible side of the shoulder")
			var faces:=near.mesh.get_faces()
			var original_faces:=faces.slice(0,int(data.get("prior_triangles",0))*3)
			for seat: Vector3 in seats:
				var witnessed := Art._saddle_contact(original_faces,Vector2(seat.x,seat.z))
				_expect(witnessed.is_finite() and seat.distance_to(witnessed)<.001,
					"shoulder scale corner reaches original shell rather than floating")
			for crest: Vector3 in crests:
				var skin:=Art._saddle_contact(original_faces,Vector2(crest.x,crest.z))
				var actual:=Art._saddle_contact(faces,Vector2(crest.x,crest.z))
				_expect(actual.is_finite() and skin.is_finite() and actual.y-skin.y>.010,
					"authored raised scale has at least 10mm of real depth")
	print("REMNANT SHOULDER: close added ",added_total," triangles over 12 cached shoulders; far mesh hash ",coarse_hasher.finish().hex_encode())
	pivot.free()

func _check_reach_scales() -> void:
	var pivot := Node3D.new()
	root.add_child(pivot)
	var paint := StandardMaterial3D.new()
	var total := 0
	for form in Art.FORM_COUNT:
		for side: float in [-1.,1.]:
			var near := Art.part(pivot,"FoldedReach",form,side,paint)
			var crowd := Art.part(pivot,"FoldedReach",form,side,paint,true)
			var witness: Dictionary = near.mesh.get_meta(&"fitted_reach_scales",{})
			var seats: PackedVector3Array = witness.get("seats",PackedVector3Array())
			var crests: PackedVector3Array = witness.get("ridges",PackedVector3Array())
			var prior: AABB = witness.get("prior_bounds",AABB())
			var old_count := int(witness.get("prior_triangles",0))
			var all_faces := near.mesh.get_faces()
			_expect(not crowd.mesh.has_meta(&"fitted_reach_scales") and crowd.mesh.get_surface_count()==1,
				"distant Remnants retain exactly one coarse forearm draw")
			_expect(crests.size()>=2 and crests.size()==seats.size() and _triangles(near)==old_count+6*crests.size()
				and near.mesh.get_surface_count()==1 and near.get_aabb().is_equal_approx(prior),
				"nearby forearm has real layered armor in its original draw and bounds, form %d"%form)
			for i in crests.size():
				var point := crests[i]
				var uv := Vector2(point.x,point.y)
				var old_surface := Art._reach_contact(all_faces.slice(0,old_count*3),uv)
				var new_surface := Art._reach_contact(all_faces,uv)
				_expect(old_surface.is_finite() and new_surface.is_finite() and old_surface.distance_to(seats[i])<.001
					and old_surface.z-new_surface.z>.010,
					"visible ridge actually rises from the existing shell")
			total+=crests.size()
	print("REMNANT REACH: ",total," attached close-range scales across all six forms")
	pivot.free()

func _check_mantle_folds() -> void:
	var total := 0
	for form in Art.FORM_COUNT:
		var close := _make(form,false,70.0+float(form)*4.0)
		var distant := _make(form,true,105.0+float(form)*4.0)
		for mantle: Node3D in [close.leg_left,close.leg_right]:
			var skin := mantle.get_node("SplitMantle") as MeshInstance3D
			var data: Dictionary = skin.mesh.get_meta(&"fitted_mantle_folds",{})
			var peaks: PackedVector3Array = data.get("peaks",PackedVector3Array())
			var roots: PackedVector3Array = data.get("roots",PackedVector3Array())
			var old_count := int(data.get("prior_triangles",0))
			var old_bounds: AABB = data.get("prior_bounds",AABB())
			_expect(peaks.size()>=2 and roots.size()==peaks.size()*4 and _triangles(skin)==old_count+peaks.size()*6
				and skin.mesh.get_surface_count()==1 and skin.get_aabb().is_equal_approx(old_bounds),
				"near moving mantle has depth without more draws or expanded bounds, form %d"%form)
			var faces := skin.mesh.get_faces()
			var old_faces := faces.slice(0,old_count*3)
			for point: Vector3 in roots:
				var fitted := Art._reach_contact(old_faces,Vector2(point.x,point.y))
				_expect(fitted.distance_to(point)<.001,"mantle fold root is seated on the actual underlying skin")
			for peak: Vector3 in peaks:
				var uv := Vector2(peak.x,peak.y)
				var before := Art._reach_contact(old_faces,uv)
				var after := Art._reach_contact(faces,uv)
				var depth := before.z-after.z
				_expect(is_finite(depth) and depth>.010 and depth<.017,
					"mantle folds add 11–16 mm of visible, fitted raised detail")
			total+=peaks.size()
		for mantle: Node3D in [distant.leg_left,distant.leg_right]:
			var skin := mantle.get_node("SplitMantle") as MeshInstance3D
			_expect(not skin.mesh.has_meta(&"fitted_mantle_folds") and skin.mesh.get_surface_count()==1,
				"fortress crowd mantle retains the original coarse draw")
		close.free()
		distant.free()
	print("REMNANT MANTLE: ",total," fitted folds on the close moving lobes of all six forms")

func _run() -> void:
	_check_mantle_folds()
	_check_saddle_detail()
	_check_reach_scales()
	var scout := _make(0,false,-4.0)
	var reach := _make(1,false,0.0)
	var bulwark := _make(2,false,4.0)
	var ranked := _make(2,true,8.0)
	var other_ranked := _make(2,true,12.0)
	var scoutshell := scout._finisher_torso.get_node("ThoraxCarapace") as MeshInstance3D
	var reach_shell := reach._finisher_torso.get_node("ThoraxCarapace") as MeshInstance3D
	var bulwark_shell := bulwark._finisher_torso.get_node("ThoraxCarapace") as MeshInstance3D
	var ranked_shell := ranked._finisher_torso.get_node("ThoraxCarapace") as MeshInstance3D
	var other_ranked_shell := other_ranked._finisher_torso.get_node("ThoraxCarapace") as MeshInstance3D
	_expect(scoutshell.get_aabb().size.x < reach_shell.get_aabb().size.x
		and reach_shell.get_aabb().size.x < bulwark_shell.get_aabb().size.x, "different chest profiles are geometric, not just dye")
	var scout_mask := scout._head.get_node("BuriedMask") as MeshInstance3D
	var bulwark_mask := bulwark._head.get_node("BuriedMask") as MeshInstance3D
	_expect(bulwark_mask.get_aabb().size.y > scout_mask.get_aabb().size.y,
		"heavy silhouette grows its head crown")
	_expect(ranked_shell.mesh == other_ranked_shell.mesh and ranked_shell.material_override != other_ranked_shell.material_override
		and _triangles(ranked_shell) < _triangles(bulwark_shell), "crowd mesh is shared and coarser; damage materials remain per guard")
	_expect(_back_folds(scoutshell,0)==4 and _back_folds(reach_shell,1)==4 and _back_folds(bulwark_shell,2)==4,
		"nearby full shells have four measured rear folds in their one draw")
	_expect(_back_folds(ranked_shell,2)<4 and bulwark_shell.mesh.get_surface_count()==1,
		"distant crowds keep the prior lower-complexity silhouette")
	for foe: Enemy in [scout,reach,bulwark,ranked,other_ranked]:
		for parent in foe._forearms:
			var reach_mesh := parent.get_node("FoldedReach") as MeshInstance3D
			_expect(reach_mesh.get_aabb().size.y > .26 and reach_mesh.mesh.get_surface_count() == 1, "arm anatomy is one posed draw surface")
		_expect(foe._head.has_node("VeiledEyes") and foe._forearms[1].is_ancestor_of(foe.cannon)
			and foe._charge_light.get_parent() == foe.cannon and foe._knees.is_empty(),
			"mask, lower mantle and held spectral attack retain a common gameplay rig")
		_expect(is_equal_approx(foe.collision.shape.radius,.28) and foe._head_collision.shape.radius < .20,
			"body and head gameplay volumes retain authored fit")
	if failures == 0:
		print("CRACKSHOT REMNANT SCULPT PASS: three role silhouettes, independent pose rig, shared lower-cost crowd art")
	quit(0 if failures == 0 else 1)
