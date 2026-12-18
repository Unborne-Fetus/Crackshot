extends SceneTree
const FLORA = preload("res://scripts/basin_flora.gd")
const MOSAIC = preload("res://scripts/meridian_plant_mosaic.gd")

## The dummy renderer does not return retained MultiMesh transforms. Audit
## the same transforms sent to the renderer and used to build each tile.
class RecordWorld extends "res://scripts/open_world.gd":
	var safe := true
	var watched := Vector2i(-1,-1)
	var routed := 0
	var port_ribbonwood_tops := PackedFloat32Array()
	var port_ribbonwood_heights := PackedFloat32Array()
	var port_ribbonwood_neighbors := 0
	func _batch(holder: Node3D,label: String,mesh: Mesh,instances: Array,colors: Array=[]) -> void:
		super._batch(holder,label,mesh,instances,colors)
		if watched.x<0 or str(holder.name)!="Frontier_%d_%d"%[watched.x,watched.y]:
			return
		var canopy := label in FLORA.LARGE_NAMES.map(func(n): return n.replace(" ",""))
		var grass := label in FLORA.GROUND_NAMES.map(func(n): return n.replace(" ",""))
		var cover := label.begins_with(FIELD_COVER_PREFIX)
		if not (canopy or grass or cover):
			return
		for transform: Transform3D in instances:
			var pos := transform.origin
			var q := _origin(watched)+Vector2(pos.x,-pos.z)
			if watched==Vector2i(41,38) and label=="RibbonwoodGroves":
				if q.distance_squared_to(Vector2(172.4533,4956.989))<.0025:
					var bounds := (holder.global_transform*transform)*mesh.get_aabb()
					port_ribbonwood_tops.append(bounds.end.y)
					port_ribbonwood_heights.append(transform.basis.get_scale().y)
				elif q.distance_squared_to(Vector2(170.82,4963.41))<576.0:
					port_ribbonwood_neighbors += 1
			if not _growth_clearance(q,20.0 if canopy else (12.0 if cover else 9.5)):
				safe = false
			if cover:
				var kind:int=int(label.trim_prefix(FIELD_COVER_PREFIX))
				var envelope:Vector4=FLORA.field_growth_envelope(kind)
				var measured:Vector3=transform.basis.get_scale()
				if measured.x<envelope.x-.001 or measured.x>envelope.y+.001 or measured.y<envelope.z-.001 or measured.y>envelope.w+.001 or absf(measured.x-measured.z)>.001:
					if safe:
						printerr("BASIN FIELD TRANSFORM FAIL: ",label," scale ",measured," expected ",envelope," at ",q)
					safe=false
			if _trail_distance(q,watched)<24.0:
				routed += 1

func _initialize() -> void:
	call_deferred("_run")

func _resident_meadow_placement(world: RecordWorld) -> bool:
	# The resident shortcut must match the ordinary terrain sampler for
	# both meadow regions, including a live rim tap into the next tile.
	var checked := {}
	for patch: Rect2 in [MOSAIC.PATCH,MOSAIC.SOUTH_PATCH]:
		var lo: Vector2i = world._cell(patch.position)
		var hi: Vector2i = world._cell(patch.end)
		for z in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key := Vector2i(x,z)
				if checked.has(key):
					continue
				checked[key] = true
				var sample_tile := Rect2(world._origin(key),world._cell_extent(key))
				world._ensure_chunk(key)
				var ordinary: Array = MOSAIC.sample(sample_tile,world._growth_clearance,world._rendered_height,world.WATER_LEVEL)
				var resident: Array = world._sample_meridian_meadow(sample_tile)
				if var_to_bytes(resident)!=var_to_bytes(ordinary):
					return false
				var end_x := sample_tile.end.x
				var mid_z := sample_tile.get_center().y
				for probe: Vector2 in [Vector2(end_x-.2,mid_z),Vector2(end_x,mid_z),Vector2(end_x+.5,mid_z)]:
					var from_grid: float = world._cover_height(probe,sample_tile.position,sample_tile.end,sample_tile.size/world.SUBDIVISIONS,world._terrain_samples[key])
					if from_grid!=world._rendered_height(probe):
						return false
	print("MERIDIAN RESIDENT MEADOW PASS: eight streamed tiles retain exact transforms, order, pigments and rim samples")
	return checked.size()==8

func _meadow_placement(world: RecordWorld) -> bool:
	var ok := true
	var half: Vector2 = MOSAIC.PATCH.size*.5
	var seen := {}
	var kinds := {}
	var count := 0
	var actual_count := 0
	var actual_kinds := {}
	var clear := func(_p: Vector2,_distance: float) -> bool: return true
	var blocked := func(_p: Vector2,_distance: float) -> bool: return false
	var level := func(_p: Vector2) -> float: return 12.0
	var submerged := func(_p: Vector2) -> float: return -2.0
	var steep := func(p: Vector2) -> float: return 2.0*p.x
	for x in 2:
		for y in 2:
			var tile := Rect2(MOSAIC.PATCH.position+Vector2(x,y)*half,half)
			var batches: Array = MOSAIC.sample(tile,clear,level,0.0)
			if batches.size()!=5 or batches!=MOSAIC.sample(tile,clear,level,0.0):
				ok=false
			var tile_count := 0
			for kind in batches.size():
				var previous := -1.0
				for record: Array in batches[kind]:
					var pose: Transform3D = record[1]
					var point := tile.position+Vector2(pose.origin.x,-pose.origin.z)
					if not tile.has_point(point) or not MOSAIC.PATCH.has_point(point) or MOSAIC.coverage(point)<.12 or seen.has(point):
						ok=false
					if not is_equal_approx(pose.origin.y,11.975) or pose.basis.determinant()<=0.0 or float(record[0])<previous:
						ok=false
					previous=float(record[0])
					seen[point]=true
					kinds[kind]=true
					tile_count+=1
			if tile_count<=0 or tile_count>MOSAIC.TILE_CAP:
				ok=false
			count+=tile_count
			for excluded: Array in [MOSAIC.sample(tile,blocked,level,0.0),MOSAIC.sample(tile,clear,submerged,0.0),MOSAIC.sample(tile,clear,steep,0.0)]:
				if excluded.any(func(batch): return not batch.is_empty()):
					ok=false
			var live: Array = MOSAIC.sample(tile,world._growth_clearance,world._rendered_height,world.WATER_LEVEL)
			var live_count := 0
			for kind in live.size():
				for record: Array in live[kind]:
					var pose: Transform3D = record[1]
					var point := tile.position+Vector2(pose.origin.x,-pose.origin.z)
					if not tile.has_point(point) or not world._growth_clearance(point,9.5) or not is_equal_approx(pose.origin.y,world._rendered_height(point)-.025):
						ok=false
					live_count+=1
					actual_kinds[kind]=true
			if live_count>MOSAIC.TILE_CAP:
				ok=false
			actual_count+=live_count
	if MOSAIC.sample(Rect2(MOSAIC.PATCH.end+Vector2.ONE,half),clear,level,0.0).any(func(batch): return not batch.is_empty()):
		ok=false
	# Sample the recorded report's separate southern meadow with the real
	# tile partition, not merely a synthetic flat rectangle.
	var south_seen := {}
	var south_kinds := {}
	var south_count := 0
	var start: Vector2i = world._cell(MOSAIC.SOUTH_PATCH.position)
	var end: Vector2i = world._cell(MOSAIC.SOUTH_PATCH.end-Vector2.ONE*.01)
	for tx in range(start.x,end.x+1):
		for ty in range(start.y,end.y+1):
			var key := Vector2i(tx,ty)
			var tile := Rect2(world._origin(key),world._cell_extent(key))
			var live: Array = MOSAIC.sample(tile,world._growth_clearance,world._rendered_height,world.WATER_LEVEL)
			var tile_total := 0
			for kind in live.size():
				for record: Array in live[kind]:
					tile_total+=1
					var pose: Transform3D = record[1]
					var point := tile.position+Vector2(pose.origin.x,-pose.origin.z)
					if not MOSAIC.SOUTH_PATCH.has_point(point):
						continue
					if south_seen.has(point) or not tile.has_point(point) or not world._growth_clearance(point,9.5) or not is_equal_approx(pose.origin.y,world._rendered_height(point)-.025):
						ok=false
					south_seen[point]=true
					south_kinds[kind]=true
					south_count+=1
			if tile_total>MOSAIC.TILE_CAP:
				ok=false
	# The v253 sparse southern field had 197 eligible plants. Require
	# meaningful improvement without relaxing the geometric exclusions.
	if south_count<=197 or south_kinds.size()!=5:
		ok=false
	print("BASIN SOUTH MEADOW: ",south_count," real terrain placements, ",south_kinds.size()," species")
	if count<800 or kinds.size()!=5 or actual_count<=0:
		ok=false
	print("BASIN MEADOW PLACEMENT: ",count," controlled placements, ",kinds.size()," species; ",actual_count," real terrain placements, ",actual_kinds.size()," species")
	return ok

func _west_meadow_placement(world: RecordWorld) -> bool:
	var start: Vector2i = world._cell(MOSAIC.WEST_PATCH.position)
	var finish: Vector2i = world._cell(MOSAIC.WEST_PATCH.end-Vector2.ONE*.01)
	var hits: Array[int] = [0,0,0]
	var species := {}
	var seen := {}
	for y in range(start.y,finish.y+1):
		for x in range(start.x,finish.x+1):
			var key := Vector2i(x,y)
			var tile := Rect2(world._origin(key),world._cell_extent(key))
			var live: Array = world._sample_meridian_meadow(tile)
			var count := 0
			for kind in live.size():
				for record: Array in live[kind]:
					var pose: Transform3D = record[1]
					var point := tile.position+Vector2(pose.origin.x,-pose.origin.z)
					if not MOSAIC.WEST_PATCH.has_point(point) or not tile.has_point(point) or seen.has(point) \
							or MOSAIC.coverage(point)<.119 or not world._growth_clearance(point,9.5) \
							or absf(pose.origin.y-world._rendered_height(point)+.025)>.002:
						printerr("MERIDIAN WEST MEADOW invalid plant at ",point," in ",tile)
						return false
					seen[point]=true
					species[kind]=true
					hits[0 if point.y<5080. else (1 if point.y<5190. else 2)]+=1
					count+=1
			if count>MOSAIC.WEST_TILE_CAP:
				printerr("MERIDIAN WEST MEADOW per-tile overload: ",tile," ",count)
				return false
	print("MERIDIAN WEST MEADOW: ",seen.size()," seated plants; north/middle/south ",hits,"; ",species.size()," species")
	return seen.size()>=100 and hits[0]>=12 and hits[2]>=12 and species.size()==5

func _run() -> void:
	var world := RecordWorld.new()
	root.add_child(world)

	var found: Dictionary = {}
	var samples := 0
	var all_canopy := 0
	var original_canopy := 0
	var all_understory := 0
	var supplemental := 0
	var max_supplement := 0
	var legacy_supplement := 0
	var enhanced_samples := 0
	var secondary_seen := {}
	var collision_vertices := 0
	var shapes := {}
	var art_failed := FLORA.LARGE_NAMES.size()+FLORA.GROUND_NAMES.size()!=24
	var mature_profiles := {}
	for species_index in FLORA.GROUND_NAMES.size():
		var growth: Vector2 = FLORA.mature_understory_scale(species_index,0,true)
		if growth.x<1.10 or growth.x>1.20 or growth.y<1.25 or growth.y>1.50 or mature_profiles.has(growth):
			art_failed=true
		mature_profiles[growth]=true
		for maturity_slot in 10:
			var expected_growth: Vector2 = growth if maturity_slot%5<2 else Vector2.ONE
			if FLORA.mature_understory_scale(species_index,maturity_slot,true)!=expected_growth or FLORA.mature_understory_scale(species_index,maturity_slot,false)!=Vector2.ONE:
				art_failed=true
	if mature_profiles.size()!=18:
		art_failed=true
	print("BASIN MATURE UNDERSTORY: ",mature_profiles.size()," unique bounded species profiles; protected placements unchanged")
	if not _meadow_placement(world) or not _west_meadow_placement(world):
		art_failed=true
	# Audit the same production transform and collision inputs at the marked
	# port corner. The original leaf mesh reached y123.95, above the live floor.
	var port_tile:=Vector2i(41,38)
	world.watched=port_tile
	world._ensure_chunk(port_tile)
	var port:Node3D=world.chunks[port_tile]
	var port_floor:float=world.base.new_hub_anchor(&"PortLanding").y-.05
	var shortened_trunks := 0
	for fixture:Array in port.get_meta(&"growth_collision",[]):
		var pose:Transform3D=fixture[1]
		var q:=world._origin(port_tile)+Vector2(pose.origin.x,-pose.origin.z)
		var size:Vector3=fixture[2]
		if fixture[0]==9 and q.distance_squared_to(Vector2(172.4533,4956.989))<.0025 and absf(size.y-16.4262)<.02:
			shortened_trunks += 1
	if world.port_ribbonwood_tops.size()!=1 or world.port_ribbonwood_tops[0]>port_floor-.75 or absf(world.port_ribbonwood_heights[0]-16.4262)>.02 or world.port_ribbonwood_neighbors<4 or shortened_trunks!=1:
		printerr("MERIDIAN PORT FOLIAGE FAIL: marked crown, neighboring stands, or trunk clearance changed")
		art_failed=true
	else:
		print("MERIDIAN PORT FOLIAGE PASS: marked crown below flight deck; four neighboring trees and matching trunk retained")
	if not await _check_dormant_flora(world,port_tile):
		printerr("MERIDIAN DORMANT FLORA FAIL: reuse, exact shape, or eviction violated")
		art_failed=true
	world._forget_chunk(port_tile)
	if world._dormant_flora.has(port_tile) or world._dormant_flora_face_bytes != 0:
		printerr("MERIDIAN DORMANT FLORA FAIL: forgotten tile retained its shape")
		art_failed=true
	# Compare the actual reported tile against the original field-cover
	# budget, using the same live height, trail and clearance queries.
	var foothill_key: Vector2i = world._cell(world.FOOTHILL_COVER_REFERENCE)
	world.watched=foothill_key
	world._ensure_chunk(foothill_key)
	var foothill: Node3D = world.chunks[foothill_key]
	var boosted := int(foothill.get_meta(&"flora_supplement_count",0))
	var baseline := Node3D.new()
	world.add_child(baseline)
	world._field_cover(baseline,foothill_key,world._origin(foothill_key),world._cell_extent(foothill_key),false)
	var baseline_count := int(baseline.get_meta(&"flora_supplement_count",0))
	baseline.free()
	if boosted<=baseline_count or boosted>world.field_cover_budget(foothill_key).y or baseline_count>world.LEGACY_FIELD_COVER_CAP:
		art_failed=true
	print("BASIN FOOTHILL COVER: ",baseline_count," original, ",boosted," dense placements")
	world._forget_chunk(foothill_key)
	await process_frame
	# The earlier v145 density report records a different tile. Compare
	# that exact tile independently without changing solid canopy.
	var reference_key: Vector2i = world._cell(world.FIELD_COVER_REFERENCE)
	world.watched=reference_key
	world._ensure_chunk(reference_key)
	var reference_tile: Node3D = world.chunks[reference_key]
	var denser := int(reference_tile.get_meta(&"flora_supplement_count",0))
	var reference_baseline := Node3D.new()
	world.add_child(reference_baseline)
	world._field_cover(reference_baseline,reference_key,world._origin(reference_key),world._cell_extent(reference_key),false)
	var reference_count := int(reference_baseline.get_meta(&"flora_supplement_count",0))
	reference_baseline.free()
	if denser<=reference_count or denser>world.field_cover_budget(reference_key).y or reference_count>world.LEGACY_FIELD_COVER_CAP:
		art_failed=true
	print("BASIN V145 COVER: ",reference_count," original, ",denser," dense placements")
	world._forget_chunk(reference_key)
	await process_frame
	# Explicit platform budgets, independent of the test runner platform.
	for key: Vector2i in [foothill_key,reference_key]:
		if world.field_cover_budget(key,true,false)!=Vector2(2.05,1680) or world.field_cover_budget(key,true,true)!=Vector2(2.40,1120):
			art_failed=true
	var ordinary_key: Vector2i = world._cell(Vector2(-3350.0,300.0))
	if world.field_cover_budget(ordinary_key,true,false)!=Vector2(2.35,1260) or world.field_cover_budget(ordinary_key,true,true)!=Vector2(2.75,840) or world.field_cover_budget(ordinary_key,false)!=Vector2(3.35,630):
		art_failed=true
	var envelopes:Dictionary={}
	for biome in 6:
		var envelope:Vector4=FLORA.field_growth_envelope(biome)
		# Vector4 components are stored as float32 on the standard
		# build; decimal endpoints can differ by a few ULPs.
		if envelopes.has(envelope) or envelope.x<1.45-.00001 or envelope.y>4.70+.00001 or envelope.z<.48-.00001 or envelope.w>2.45+.00001 or envelope.x>=envelope.y or envelope.z>=envelope.w:
			printerr("BASIN FIELD ENVELOPE FAIL: biome ",biome," bounds ",envelope)
			art_failed=true
		envelopes[envelope]=true
	if envelopes.size()!=6:
		art_failed=true
	print("BASIN FIELD GROWTH: six distinct bounded visual envelopes; original placement budget preserved")
	var cover_profiles := {}
	var textured_cover := 0
	var textured_understory := 0
	for biome in 6:
		var live_cover: Mesh = world._field_cover_meshes[biome]
		var cover: Mesh = FLORA.new().field_cover(biome,live_cover.surface_get_material(0))
		var lods: Array = (live_cover.get("_surfaces") as Array)[0].get("lods",[])
		if live_cover.get_faces().size()!=48*3 or lods.size()!=2:
			art_failed=true
		elif (lods[1] as PackedByteArray).size()!=cover.get_faces().size()*2:
			art_failed=true
		var faces: PackedVector3Array = cover.get_faces()
		var uv: PackedVector2Array = cover.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var uv_valid := uv.size()==faces.size() and not uv.is_empty()
		for q: Vector2 in uv:
			uv_valid=uv_valid and q.x>=-4.001 and q.x<=-2.999 and q.y>=-.001 and q.y<=1.001
		if not uv_valid:
			art_failed=true
		else:
			textured_cover+=1
		var signed_volume := 0.0
		for j in range(0,faces.size(),3):
			signed_volume+=faces[j].dot(faces[j+1].cross(faces[j+2]))/6.0
		if faces.size()!=24*3 or absf(signed_volume)<.0001 or not cover.get_aabb().has_volume():
			art_failed=true
		# Each leaf is an independent closed eight-triangle solid.
		if faces.size()==72:
			for leaf in 3:
				var edges := {}
				for j in range(leaf*24,(leaf+1)*24,3):
					for k in 3:
						var ak := str(faces[j+k])
						var bk := str(faces[j+(k+1)%3])
						var key := ak+"|"+bk if ak<bk else bk+"|"+ak
						edges[key]=int(edges.get(key,0))+1
				if edges.size()!=12 or edges.values().any(func(n): return n!=2):
					art_failed=true
		var bounds := cover.get_aabb().size
		cover_profiles[Vector2i(roundi(bounds.y*100.),roundi(maxf(bounds.x,bounds.z)*100.))]=true
		# Four original age/pigment casts for ground and canopy plants.
		# Exact alpha and bounded channels preserve motion and lighting.
		for tint_kind in 2:
			var palette: Array[Color] = []
			for roll: float in [0.0,.25,.62,1.0]:
				var tint := FLORA.ground_tint(biome,roll) if tint_kind==0 else FLORA.canopy_tint(biome,roll)
				if not is_equal_approx(tint.a,1.0) or minf(tint.r,minf(tint.g,tint.b))<0.0 or maxf(tint.r,maxf(tint.g,tint.b))>1.0:
					art_failed=true
				for prior: Color in palette:
					if Vector3(tint.r-prior.r,tint.g-prior.g,tint.b-prior.b).length()<.025:
						art_failed=true
				palette.append(tint)
			var repeated := FLORA.ground_tint(biome,0.0) if tint_kind==0 else FLORA.canopy_tint(biome,0.0)
			if not palette[0].is_equal_approx(repeated):
				art_failed=true
		var vein := FLORA.ground_tint(biome,.45)
		var dry := FLORA.ground_tint(biome,.25)
		var fresh := FLORA.ground_tint(biome,.62)
		if not is_equal_approx(vein.a,1.0) or minf(vein.r,minf(vein.g,vein.b))<0.0 or maxf(vein.r,maxf(vein.g,vein.b))>1.0:
			art_failed=true
		if Vector3(vein.r-dry.r,vein.g-dry.g,vein.b-dry.b).length()<.025 or Vector3(vein.r-fresh.r,vein.g-fresh.g,vein.b-fresh.b).length()<.025:
			art_failed=true
		var stained := FLORA.canopy_tint(biome,.43)
		var original := Color.WHITE.lerp(FLORA.DRY_CAST[biome].lerp(FLORA.WET_CAST[biome],smoothstep(.22,.78,.43)),.74)
		if not is_equal_approx(stained.a,1.0) or Vector3(stained.r-original.r,stained.g-original.g,stained.b-original.b).length()<.08:
			art_failed=true
		for roll:float in [.25,.62]:
			var neighbor:=FLORA.canopy_tint(biome,roll)
			var baseline_cast:=Color.WHITE.lerp(FLORA.DRY_CAST[biome].lerp(FLORA.WET_CAST[biome],smoothstep(.22,.78,roll)),.74)
			if not neighbor.is_equal_approx(baseline_cast) or Vector3(stained.r-neighbor.r,stained.g-neighbor.g,stained.b-neighbor.b).length()<.05:
				art_failed=true
	print("BASIN PIGMENT PALETTES: six habitats, five ground and five canopy casts")
	if cover_profiles.size()!=6 or textured_cover!=6:
		art_failed=true
	for mesh: Mesh in world._undergrowth_mesh:
		var leaf_uvs: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var mapped := 0
		for q: Vector2 in leaf_uvs:
			if q.x<-2.9:
				mapped+=1
				if q.x<-4.001 or q.x>-2.999 or q.y<-.001 or q.y>1.001:
					art_failed=true
		if mapped>0:
			textured_understory+=1
	if textured_understory<6:
		art_failed=true
	print("BASIN LEAF DETAIL: ",textured_cover," cover profiles, ",textured_understory," mapped understory species")
	# All six canopy silhouettes now use the existing close-range leaf
	# detail channel, including the filter crowns and Moonspindle ribs.
	# The actual six world canopy meshes must share the pause-aware
	# environment clock; the source preview material must stay independent.
	var preview_material := preload("res://materials/basin_canopy_bark.tres") as ShaderMaterial
	var world_canopy_material: ShaderMaterial
	for kind in FLORA.LARGE_NAMES.size():
		var world_mesh: Mesh = world._growth_mesh[6+kind]
		var clock_material := world_mesh.surface_get_material(0) as ShaderMaterial
		if clock_material==null:
			art_failed=true
			continue
		if kind==0:
			world_canopy_material=clock_material
		if clock_material!=world_canopy_material or clock_material==preview_material or clock_material.get_shader_parameter(&"use_environment_clock")!=true:
			art_failed=true
	if preview_material.get_shader_parameter(&"use_environment_clock")==true:
		art_failed=true
	print("BASIN CANOPY CLOCK: six world meshes share the environment clock")
	var canopy_detail := FLORA.new()
	var canopy_mapped := 0
	for kind in FLORA.LARGE_NAMES.size():
		var canopy_mesh: Mesh = canopy_detail.canopy(kind,world._field_cover_meshes[0].surface_get_material(0))
		var coordinates: PackedVector2Array = canopy_mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var mapped_count := 0
		if coordinates.size()!=canopy_mesh.get_faces().size() or coordinates.size()%3!=0:
			art_failed=true
			continue
		for j in range(0,coordinates.size(),3):
			var mapped := coordinates[j].x<-2.9
			for k in 3:
				var q := coordinates[j+k]
				if (q.x<-2.9)!=mapped:
					art_failed=true
				if mapped:
					mapped_count+=1
					if q.x<-4.001 or q.x>-2.999 or q.y<-.001 or q.y>1.001:
						art_failed=true
		if mapped_count==0:
			art_failed=true
		else:
			canopy_mapped+=1
		if kind==2 and mapped_count!= (5*30+28)*3:
			art_failed=true
		if kind==5 and mapped_count<6*16*3:
			art_failed=true
	if canopy_mapped!=6:
		art_failed=true
	print("BASIN CANOPY DETAIL: ",canopy_mapped," mapped canopy silhouettes")
	# Previous mapped blades used 20/16/12 triangles per leaf. Keep
	# those budgets or lower once the added near silhouettes drop out.
	for kind: int in [0,1,3,4]:
		var count: int = int(world._growth_mesh[6+kind].get_meta(&"base_foliage_indices",0))/3
		var previous_max: int = {0:416,1:300,3:426,4:358}[kind]
		if count<=0 or count>previous_max:
			push_warning("CANOPY TRIANGLE BUDGET: %s uses %d vs %d"%[FLORA.LARGE_NAMES[kind],count,previous_max])
			art_failed=true
	# Independent regressions for marked blunt tops, open branch ends,
	# and the exact six material swatches sampled by the gameplay shader.
	if not _check_canopy_endings_and_bark(world_canopy_material):
		art_failed=true
	else:
		print("BASIN CANOPY ENDINGS: five tapered leaders, 15 pointed shoots, and six periodic bark profiles")
	if not _check_closed_crown_blades(canopy_detail):
		push_warning("CANOPY CLOSED LEAVES: zero thickness, detached base, or open topology")
		art_failed=true
	else:
		print("BASIN CLOSED CANOPY LEAVES: volumetric blades meet the twig; no added draw batches")

	# All five local meadow specimens have closed leaf and seed surfaces.
	# Verify topology and cap triangles independently of placement density.
	var meadow_shapes := {}
	# Seven needles, four forked fans, four leaves plus three pods,
	# five silver leaves, and five crown leaves plus one pod respectively.
	var expected_triangles: Array[int] = [56,48,56,40,48]
	var expected_leaf_triangles: Array[int] = [56,48,32,40,40]
	for kind in MOSAIC.LABELS.size():
		var meadow: Mesh = MOSAIC.make(kind,world._undergrowth_mesh[0].surface_get_material(0))
		var meadow_faces: PackedVector3Array = meadow.get_faces()
		var meadow_uvs: PackedVector2Array = meadow.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var mapped_vertices := 0
		var seed_vertices := 0
		var seen_coordinates := {}
		for q: Vector2 in meadow_uvs:
			if q.x<-2.9:
				mapped_vertices+=1
				seen_coordinates[q]=true
				if q.x<-4.001 or q.x>-2.999 or q.y<-.001 or q.y>1.001:
					art_failed=true
			elif q.is_equal_approx(Vector2(-2,-2)):
				seed_vertices+=1
			else:
				art_failed=true
		if meadow_uvs.size()!=meadow_faces.size() or mapped_vertices!=expected_leaf_triangles[kind]*3 or seed_vertices!=(expected_triangles[kind]-expected_leaf_triangles[kind])*3 or seen_coordinates.size()<5:
			art_failed=true
		for j in range(0,meadow_uvs.size(),3):
			if j+2>=meadow_uvs.size():
				art_failed=true
				break
			var mapped := meadow_uvs[j].x<-2.9
			if mapped!=(meadow_uvs[j+1].x<-2.9) or mapped!=(meadow_uvs[j+2].x<-2.9):
				art_failed=true
		var edges := {}
		for j in range(0,meadow_faces.size(),3):
			for k in 3:
				var ak := str(meadow_faces[j+k])
				var bk := str(meadow_faces[j+(k+1)%3])
				var key := ak+"|"+bk if ak<bk else bk+"|"+ak
				edges[key]=int(edges.get(key,0))+1
		meadow_shapes[hash(meadow_faces)]=true
		if meadow_faces.is_empty() or meadow_faces.size()!=expected_triangles[kind]*3 or not meadow.get_aabb().has_volume() or edges.values().any(func(n): return n!=2):
			art_failed=true
	if meadow_shapes.size()!=5:
		art_failed=true
	for kind in range(FLORA.ORIGINAL_GROUND_COUNT,FLORA.GROUND_NAMES.size()):
		var mesh: Mesh = world._undergrowth_mesh[kind]
		var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		shapes[hash(vertices)] = true
		if vertices.is_empty() or mesh.get_faces().size()>6000 or not mesh.get_aabb().has_volume():
			art_failed = true
	if shapes.size()!=12:
		art_failed = true
	# The three open cups should not cost more than the former needle
	# mesh. Only the unchanged stalk is allowed to drive collision.
	var censer: Mesh = world._growth_mesh[10]
	var stalk: PackedVector3Array = world._flora_species.trunks[4]
	var failed := int(censer.get_meta(&"base_foliage_indices",0))>360*3 or stalk.size()!=96*3 or censer.get_aabb().end.y>1.02
	for y: float in [300.0,1430.0,2930.0,4850.0,7260.0,9100.0]:
		for x: float in [-3350.0,-2650.0,3020.0]:
			var q := Vector2(x,y)
			var key: Vector2i = world._cell(q)
			world.watched=key
			world._ensure_chunk(key)
			var h := world.chunks[key] as Node3D
			var a := int(h.get_meta(&"flora_canopy_count"))
			var b := int(h.get_meta(&"flora_understory_count"))
			var extra := int(h.get_meta(&"flora_supplement_count",0))
			supplemental+=extra
			max_supplement=maxi(max_supplement,extra)
			if extra>world.field_cover_budget(key).y:
				art_failed=true
			if x==-3350.0:
				var old := Node3D.new()
				world.add_child(old)
				world._field_cover(old,key,world._origin(key),world._cell_extent(key),false)
				legacy_supplement+=int(old.get_meta(&"flora_supplement_count",0))
				enhanced_samples+=extra
				old.free()
			var biome := world.biome_at(q)
			if a>0 and b>0:
				found[biome] = true
			all_canopy += a
			original_canopy += int(h.get_meta(&"flora_original_canopy_count",0))
			all_understory += b
			for kind in range(FLORA.ORIGINAL_GROUND_COUNT,FLORA.GROUND_NAMES.size()):
				var label: String = FLORA.GROUND_NAMES[kind].replace(" ","")
				var plant := h.get_node_or_null(label) as MultiMeshInstance3D
				if is_instance_valid(plant):
					secondary_seen[kind]=true
			samples += 1
			if a>world.CANOPY_CAP or b>112 or int(h.get_meta(&"flora_original_canopy_count",0))>world.ORIGINAL_CANOPY_CAP:
				failed = true
			var fixtures: Array = h.get_meta(&"growth_collision",[])
			var reference := PackedVector3Array()
			for data: Array in fixtures:
				var original: PackedVector3Array = world._growth_faces[data[0]]
				var placement: Transform3D = data[1]
				var scale_by: Vector3 = data[2]
				for vertex: Vector3 in original:
					reference.append(placement*(vertex*scale_by))
			var packed: PackedVector3Array = world._growth_collision_faces(fixtures)
			if packed!=reference or hash(packed)!=hash(reference):
				failed = true
			collision_vertices+=packed.size()
			world._forget_chunk(key)
			await process_frame
	print("BASIN GLOBAL COVER: ",legacy_supplement," legacy versus ",enhanced_samples," enhanced placements across six ordinary sites")
	if legacy_supplement<=0 or enhanced_samples<=legacy_supplement:
		failed=true
	if supplemental<=0 or max_supplement<=0 or world.FIELD_COVER_CAP!=1260 or world.CANOPY_CAP!=48 or all_canopy<=original_canopy:
		failed=true
	if art_failed or secondary_seen.size()!=12 or found.size()!=6 or all_canopy<60 or all_understory<500 or not world.safe or collision_vertices<1000:
		failed=true
	var detail := "%d tiles, %d/6 biomes, %d canopy and %d understory, %d road-adjacent and %d identical collision vertices" % [samples,found.size(),all_canopy,all_understory,world.routed,collision_vertices]
	if not _resident_meadow_placement(world):
		failed = true
		push_error("Meridian resident meadow differs from ordinary terrain")
	if failed:
		printerr("CRACKSHOT BASIN FLORA FAIL: placement, density, or budget mismatch; ",detail)
	else:
		print("CRACKSHOT BASIN FLORA PASS: ",detail)
	quit(int(failed))

func _check_closed_crown_blades(flora: RefCounted) -> bool:
	# Isolate the production geometry helper: distinguish a real solid
	# from a merely double-sided sheet with identical opposing triangles.
	var low := Color("#574b3a")
	var high := Color("#b49269")
	for n in [3,4,5]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var root := Vector3(.04,.32,.02)
		var tip := Vector3(.38,.54,.08)
		var axis := (tip-root).normalized()
		flora._crown_blade(surface,root,tip,Vector3.BACK,.08,low,high,.04,.23,n)
		var mesh := surface.commit()
		var arrays := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var coords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var edges := {}
		var volume := 0.0
		for i in range(0,vertices.size(),3):
			volume+=(vertices[i]-root).dot((vertices[i+1]-root).cross(vertices[i+2]-root))/6.
			for j in 3:
				var a: Vector3 = vertices[i+j]
				var b: Vector3 = vertices[i+(j+1)%3]
				var sa := str(a)
				var sb := str(b)
				var key := sa+"|"+sb if sa<sb else sb+"|"+sa
				edges[key]=int(edges.get(key,0))+1
				if is_zero_approx(coords[i+j].y) and ((a-root).dot(axis)>=-.015 or a.distance_to(root)>.022):
					return false
		if (vertices.size()!= (8 if n==3 else 16)*3 or absf(volume)<.00010
				or edges.values().any(func(count): return count!=2)):
			return false
	return true

func _check_dormant_flora(world: RecordWorld,key: Vector2i) -> bool:
	world._set_flora_collision(key,true)
	var original := world._flora_collision.get(key) as StaticBody3D
	if not is_instance_valid(original):
		return false
	var collider := original.get_child(0) as CollisionShape3D
	var original_shape := collider.shape as ConcavePolygonShape3D
	var faces := original_shape.get_faces()
	if original.collision_layer!=1 or original.collision_mask!=0 or not original_shape.backface_collision or faces.size()<3:
		return false
	var a := collider.to_global(faces[0])
	var b := collider.to_global(faces[1])
	var c := collider.to_global(faces[2])
	var normal := (b-a).cross(c-a).normalized()
	if normal.is_zero_approx():
		return false
	var center := (a+b+c)/3.0
	var ray := PhysicsRayQueryParameters3D.create(center+normal*.065,center-normal*.065,1)
	await physics_frame
	var space := world.get_world_3d().direct_space_state
	var before := space.intersect_ray(ray)
	if before.get("collider")!=original:
		return false
	# Probe the reverse side of the same triangle while the fresh shape is live.
	var reverse_ray := PhysicsRayQueryParameters3D.create(ray.to,ray.from,1)
	var reverse_hit := space.intersect_ray(reverse_ray)
	if reverse_hit.get("collider")!=original or not Vector3(reverse_hit.position).is_equal_approx(before.position):
		return false
	world._set_flora_collision(key,false)
	if original.collision_layer!=0 or world._flora_collision.has(key) or not world._dormant_flora.has(key):
		return false
	await physics_frame
	var while_dormant := space.intersect_ray(ray)
	if not while_dormant.is_empty():
		return false
	world._set_flora_collision(key,true)
	var resumed := world._flora_collision.get(key) as StaticBody3D
	var resumed_shape := (resumed.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D
	if resumed==original or resumed.collision_layer!=1 or resumed.collision_mask!=0 or resumed_shape!=original_shape or resumed_shape.get_faces()!=faces or world._dormant_flora.has(key):
		return false
	await physics_frame
	var after := space.intersect_ray(ray)
	if after.get("collider")!=resumed or not Vector3(after.position).is_equal_approx(before.position):
		return false
	world._set_flora_collision(key,false)
	var fake_keys: Array[Vector2i] = []
	for n in range(world.FLORA_DORMANT_TILE_LIMIT + 1):
		var fake_key := Vector2i(-1000-n,-1000)
		fake_keys.append(fake_key)
		world._remember_dormant_flora(fake_key,original_shape,faces.size()*12)
		if world._dormant_flora.size()>world.FLORA_DORMANT_TILE_LIMIT or world._dormant_flora_face_bytes>world.FLORA_DORMANT_FACE_BYTES:
			return false
	var retained_recently := world._dormant_flora.has(fake_keys[-1]) and not world._dormant_flora.has(key)
	for fake_key in fake_keys:
		world._forget_dormant_flora(fake_key)
	if not retained_recently or world._dormant_flora_face_bytes!=0:
		return false
	world._set_flora_collision(key,true)
	world._set_flora_collision(key,false)
	print("MERIDIAN DORMANT FLORA PASS: exact shape reused, same active ray hit, inactive collision off, cache bounded")
	return world._dormant_flora.has(key)


func _check_canopy_endings_and_bark(paint: ShaderMaterial) -> bool:
	if paint==null:
		return false
	var atlas := paint.get_shader_parameter(&"bark_relief") as Texture2D
	if atlas==null or atlas.get_size()!=Vector2(768,512):
		return false
	var image: Image = atlas.get_image()
	if image==null or not image.has_mipmaps():
		return false
	var factory := FLORA.new()
	var fingerprints := {}
	for kind in 6:
		var tree := factory.canopy(kind,paint)
		var arrays: Array = tree.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var last_ring := -INF
		for v: Vector3 in factory.trunks[kind]:
			last_ring=maxf(last_ring,v.y)
		var leader := -INF
		var edges := {}
		for j in range(0,points.size(),3):
			if uv[j].x>=0.0:
				for k in 3:
					if not is_equal_approx(uv2[j+k].y,float(kind)):
						return false
					leader=maxf(leader,points[j+k].y)
			elif kind in [0,3] and uv[j].x==-2.0 and points[j].y>.35 and points[j+1].y>.35 and points[j+2].y>.35:
				for k in 3:
					var a := str(points[j+k])
					var b := str(points[j+(k+1)%3])
					var edge := a+"|"+b if a<b else b+"|"+a
					edges[edge]=int(edges.get(edge,0))+1
		if kind!=2 and (leader<last_ring+.035 or leader>last_ring+.15):
			push_warning("Canopy leader outside visual taper bounds for %d: %s vs %s"%[kind,leader,last_ring])
			return false
		if kind in [0,3]:
			var boundaries := int(edges.values().count(1))
			if boundaries!=(20 if kind==0 else 40) or edges.values().any(func(value): return value>2):
				push_warning("Canopy branch ends not closed for %d: %d boundary edges"%[kind,boundaries])
				return false
		var base := Vector2i((kind%3)*256,floori(float(kind)/3.0)*256)+Vector2i(24,24)
		var swatch := PackedByteArray()
		for i in 32:
			var p := base+Vector2i((i*27)%208,(i*87)%208)
			var pixel := image.get_pixelv(p)
			swatch.append(roundi(pixel.b*255))
		fingerprints[swatch.hex_encode()]=true
		for i in range(0,208,13):
			# Left/right gutters repeat the opposite edge, not neighboring art.
			if image.get_pixelv(base+Vector2i(-1,i))!=image.get_pixelv(base+Vector2i(207,i)) or image.get_pixelv(base+Vector2i(208,i))!=image.get_pixelv(base+Vector2i(0,i)):
				return false
	return fingerprints.size()==6
