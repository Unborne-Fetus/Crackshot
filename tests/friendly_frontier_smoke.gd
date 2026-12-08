extends SceneTree

const Frontier := preload("res://scripts/friendly_frontier.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const LEGACY_SIDE := 1609.344 * sqrt(40.0)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var failure := false
	var legacy := Rect2(Vector2(-LEGACY_SIDE*0.5,0),Vector2.ONE*LEGACY_SIDE)
	var windows := Rect2(Vector2(-LEGACY_SIDE,-LEGACY_SIDE*0.5),Vector2.ONE*LEGACY_SIDE*2.0)
	var registry := Frontier.sites()
	failure = _expect(registry.size()==7,"exactly seven friendly settlements") or failure
	var holder := Node3D.new()
	root.add_child(holder)
	Frontier.build_chunk(holder, Vector2.ZERO, Vector2.ONE*128.0, Callable(self,&"_height"))
	failure = _expect(holder.get_child_count()==0,"unrelated chunks remain empty") or failure
	var seen := {}
	var deck_casts := {}
	var wall_casts := {}
	var deck_materials := {}
	var wall_materials := {}
	for row: Dictionary in registry:
		var p: Vector2 = row["position"]
		var id: String = row["id"]
		failure = _expect(not seen.has(id),"unique settlement id: "+id) or failure
		seen[id] = true
		failure = _expect(not Frontier.clears_foundation(p),"settlement center protected from vegetation") or failure
		failure = _expect(windows.has_point(p) and not legacy.has_point(p),"site inside Windows-only frontier") or failure
		failure = _expect(Frontier.nearest_site(p).get("id") == row["id"],"nearest site registered") or failure
		# Half-open bounds: the shared right edge belongs to the next chunk only.
		var before := holder.get_child_count()
		Frontier.build_chunk(holder,p-Vector2(128,0),Vector2(128,128),Callable(self,&"_height"))
		failure = _expect(holder.get_child_count()==before,"excluded right edge: "+id) or failure
		Frontier.build_chunk(holder,p,Vector2(128,128),Callable(self,&"_height"))
		failure = _expect(holder.get_child_count()==before+1,"included left edge: "+id) or failure
		var site := holder.get_node_or_null(NodePath(id))
		failure = _expect(site != null,"named settlement attaches: "+id) or failure
		if site != null:
			var residents := 0
			var structure_counts := {}
			var site_finish: Array = Frontier.SITE_FINISHES[id]
			for child: Node in site.get_children():
				if child.is_in_group(&"friendly_frontier_citizen"):
					residents += 1
				if not child is MeshInstance3D or not child.has_meta(&"structure_finish"):
					continue
				var role: StringName = child.get_meta(&"structure_finish")
				structure_counts[role]=int(structure_counts.get(role,0))+1
				if role not in [&"deck",&"wall",&"roof",&"post"]: continue
				var mat := child.material_override as ShaderMaterial
				failure = _expect(mat!=null and mat.shader==Frontier.FIELD_FINISH and child.mesh.get_surface_count()==1,
					"regional finish stays on the original structural draw: "+id) or failure
				var box := child.mesh as BoxMesh
				var shapes := child.find_children("*","CollisionShape3D",true,false)
				failure = _expect(box!=null and shapes.size()==1 and shapes[0].shape.size.is_equal_approx(box.size),
					"painted structure retains its only exact collider: "+id) or failure
				if mat==null: continue
				match role:
					&"deck", &"wall":
						var which := 0 if role==&"deck" else 1
						var palette: Color = mat.get_shader_parameter(&"paint")
						var material := int(mat.get_shader_parameter(&"surface_material_id"))
						failure = _expect(palette.is_equal_approx(site_finish[which]) and material==Catalog.id(site_finish[3+which]),
							"both long-distance paint and near atlas match the regional recipe: "+id) or failure
						if role==&"deck":
							deck_casts[palette.to_html()] = true
							deck_materials[material] = true
						else:
							wall_casts[palette.to_html()] = true
							wall_materials[material] = true
					&"roof":
						failure = _expect(int(mat.get_shader_parameter(&"surface_material_id"))==Catalog.id(site_finish[5]),"regional canopy finish: "+id) or failure
					&"post":
						var cast: Color = mat.get_shader_parameter(&"paint")
						failure = _expect(cast.is_equal_approx(site_finish[2]),"regional post cast: "+id) or failure
			failure = _expect(structure_counts=={&"deck":1,&"footing":4,&"ramp":4,&"post":4,&"roof":1,&"wall":1,&"plaque":1},
				"preserve the original number of architectural draw objects at "+id) or failure
			failure = _expect(residents==2,"two residents at "+id) or failure
	failure = _expect(deck_casts.size()==7 and wall_casts.size()==7 and deck_materials.size()==7 and wall_materials.size()==7,
		"all seven stops have local structural casts and near materials") or failure
	failure = _expect(holder.get_child_count()==7,"seven sites attach once, including seam ownership") or failure
	failure = _expect(get_nodes_in_group(&"friendly_frontier_citizen").size()==14,"fourteen residents across seven settlements") or failure
	for npc: Node in get_nodes_in_group(&"friendly_frontier_citizen"):
		failure = _expect(not npc.is_in_group(&"arena_enemy"),"citizens are not hostile NPCs") or failure
		failure = _expect(not String(npc.get_meta(&"frontier_dialogue","")).is_empty(),"citizens have dialogue") or failure
	holder.free()
	failure = _expect(get_nodes_in_group(&"friendly_frontier_citizen").is_empty(),"stream-out releases all citizens") or failure
	if not failure:
		print("CRACKSHOT FRIENDLY FRONTIER SMOKE PASS: seven regional finishes, fourteen residents, unchanged collision, seam ownership and stream-out")
	quit(1 if failure else 0)

func _height(p: Vector2) -> float:
	return 5.0+0.008*p.x-0.02*p.y

func _expect(condition: bool, note: String) -> bool:
	if not condition:
		push_error("Friendly frontier smoke: " + note)
	return not condition
