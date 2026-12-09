extends SceneTree
const Game := preload("res://main.tscn")
const World := preload("res://scripts/open_world.gd")
const Frontier := preload("res://scripts/friendly_frontier.gd")
const Relays := preload("res://scripts/waypoint_towers.gd")
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var total := Vector3i.ZERO
	for mode in [0,1]:
		total += await _survey_layout(mode)
		if bad>0:
			quit(1)
			return
	print("CRACKSHOT WORLD PLAQUE BOUNDS PASS: ",total.x," Meridian and ",total.y," Basin labels; ",total.z," actual panel checks on both layouts")
	quit(0)

func _survey_layout(mode: int) -> Vector3i:
	var game := Game.instantiate()
	var fixture := "user://plaque-bounds-"+str(Time.get_ticks_usec())
	game.campaign_save_path = fixture+".cfg"
	game.reward_save_path = fixture+".rewards"
	game.audio_settings_path = fixture+".audio"
	game.graphics_settings_path = fixture+".graphics"
	game._world_layout_override = mode
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.arena.set_physics_process(false)
	game.player.set_physics_process(false)
	var world: Node3D = game.arena.open_world
	# Load the real authored tile for each point of interest rather than a
	# rotating sample. Include the Windows-only friendly outer shelf.
	for i: int in World.POIS.size():
		world._ensure_chunk(world._cell(world.site_map(i)))
	if mode==1:
		for site: Dictionary in Frontier.SITES:
			world._ensure_chunk(world._cell(site.position))
	await process_frame
	await process_frame
	# Stream the actual registered tower designs, not font-only fixtures.
	var towers: Node3D = game.waypoint_towers
	for row: Dictionary in towers._records:
		if not towers._live.has(row.id):
			towers._build_tower(row)
	await process_frame
	await process_frame
	var faces := 0
	for id: StringName in towers._live:
		var hub: Node = towers._live[id]
		faces += _check_face(hub.get_node("SummitChallenge"),hub.get_node("SummitSignBack"))
		if hub.has_node("RelaySign"):
			faces += _check_face(hub.get_node("RelaySign"),hub.get_node("RelaySignBack"))
		var kiosk := hub.get_node("SummitArena/SummitLinkTerminal")
		faces += _check_face(kiosk.get_node("TerminalStatus"),kiosk.get_node("RecessedTerminalScreen"))
		# Exercise the full text footprint, not just the idle line.
		var screen := kiosk.get_node("RecessedTerminalScreen") as MeshInstance3D
		var status := kiosk.get_node("TerminalStatus") as Label3D
		towers._hacking = id
		for gate: int in Relays.TERMINAL_GATES.size():
			towers._hack_gate = gate
			towers._hack_elapsed = Relays.TERMINAL_GATES[gate]
			towers._refresh_terminal(id)
			if status.text!=Relays.TERMINAL_SCREEN_ACTIONS[gate]:
				bad += 1
				printerr("WORLD PLAQUE FAIL: skipped a real relay action state for ",id)
			faces += _check_face(status,screen)
		towers._hacking = &""
		towers._hack_gate = 0
		towers._hack_elapsed = 0.0
		towers._refresh_terminal(id)

	var base: Node3D = world.base
	var keels := base.get_node("MeridianTwinKeels")
	var bridge := keels.find_child("BridgeRouteBoard",true,false)
	if bridge!=null:
		for face_name: String in ["BridgePortDestination","BridgeStarboardDestination"]:
			faces += _check_face(bridge.get_parent().get_node(face_name),bridge)
	# Individual item captions were removed at the owner's request. Check
	# the exact remaining wayfinding, not a count of old captions.
	var cinema := keels.find_child("WesternCinemaExhibit",true,false)
	var cinema_count := 0
	if cinema == null:
		bad += 1
		printerr("WORLD PLAQUE FAIL: missing Western Cinema exhibit")
	else:
		var expected := {
			&"CinemaMarqueeTitle": &"CinemaMarqueePlate",
			&"CinemaAtriumWayfindingTitle": &"CinemaAtriumWayfindingPlate",
			&"CinemaAftWayfindingTitle": &"CinemaAftWayfindingPlate",
		}
		for label: Label3D in cinema.find_children("*","Label3D",true,false):
			if not expected.has(label.name) or label.text.is_empty() or not label.has_meta(&"sign_safe_area"):
				bad += 1
				printerr("WORLD PLAQUE FAIL: unexpected or unbounded Cinema label ",label.get_path())
				continue
			var plate := label.get_parent().get_node_or_null(NodePath(expected[label.name])) as MeshInstance3D
			if plate == null:
				bad += 1
				printerr("WORLD PLAQUE FAIL: missing Cinema backing for ",label.get_path())
				continue
			faces += _check_face(label,plate)
			expected.erase(label.name)
			cinema_count += 1
		if not expected.is_empty():
			bad += 1
			printerr("WORLD PLAQUE FAIL: missing required Cinema signs ",expected.keys())
	if mode==1:
		for row: Dictionary in Frontier.SITES:
			var place := world.chunks[world._cell(row.position)].find_child(row.id,false,false) as Node3D
			if place==null:
				bad += 1
				printerr("WORLD PLAQUE FAIL: unsurveyed outer settlement ",row.id)
				continue
			var front := place.get_node("ArrivalName") as Label3D
			var nameplate: MeshInstance3D
			var message_wall: MeshInstance3D
			for part: MeshInstance3D in place.find_children("*","MeshInstance3D",false,false):
				match part.get_meta(&"structure_finish",&""):
					&"plaque": nameplate = part
					&"wall": message_wall = part
			if nameplate==null or message_wall==null:
				bad += 1
				printerr("WORLD PLAQUE FAIL: missing settlement face at ",row.id)
				continue
			faces += _check_face(place.get_node("PavilionName"),place.get_node("PavilionFascia"))
			faces += _check_face(front,nameplate)
			faces += _check_face(place.get_node("PavilionMessage"),message_wall)
	if faces<towers._records.size()*5:
		bad += 1
		printerr("WORLD PLAQUE FAIL: missing real backing checks ",faces)
	var counts := {"Meridian":0,"Basin":0}
	for n: Label3D in game.find_children("*","Label3D",true,false):
		if not n.has_meta(&"sign_safe_area") or n.text.is_empty():
			continue
		var area: Vector2 = n.get_meta(&"sign_safe_area")
		# Label3D exposes the actual shaped layout. Add the stroke, which
		# deliberately sits outside the generated typography rectangle.
		var a := n.get_aabb()
		var extent := Vector2(maxf(absf(a.position.x),absf(a.end.x)),maxf(absf(a.position.y),absf(a.end.y)))
		extent += Vector2.ONE*n.outline_size*n.pixel_size
		var zone := "Meridian" if game.arena.open_world.base.is_ancestor_of(n) else "Basin"
		counts[zone] += 1
		if a.size.x<.01 or a.size.y<.01 or extent.x>area.x*.5+.002 or extent.y>area.y*.5+.002:
			bad += 1
			printerr("WORLD PLAQUE FAIL: ",n.get_path()," rendered ",extent," exceeds ",area*.5)
	# The two former-gallery Workshop pointers were intentionally removed.
	# Keep the same survey floor for every other label and check their absence
	# directly rather than treating a smaller count as sufficient.
	var old_gallery_guides: Array[Node] = game._crew_quarters().find_children("WorkshopLiftWayfinding*","Node3D",false,false)
	if not old_gallery_guides.is_empty():
		bad += 1
		printerr("WORLD PLAQUE FAIL: removed atrium pointers are still present")
	# Retiring the seven material exhibits removed exactly two captions
	# per exhibit. The existing three Cinema signs are checked separately.
	var hall := keels.get_node("StarboardPanoramicMuseum")
	for prefix in ["MeridianFinishExhibit*", "FinishCaption*"]:
		if not hall.find_children(prefix,"",true,false).is_empty():
			bad += 1
			printerr("WORLD PLAQUE FAIL: retired material display signage remains: ",prefix)
	const RETAINED_MERIDIAN_WAYFINDING := 33 - 7 * 2
	if counts.Meridian-cinema_count<RETAINED_MERIDIAN_WAYFINDING or counts.Basin<(300 if mode==1 else 200):
		bad += 1
		printerr("WORLD PLAQUE FAIL: missing sampled locations ",counts)
	game.free()
	print("WORLD PLAQUE SURVEY layout=",mode,": ",World.POIS.size()," named sites; ",counts,"; ",faces," physical face checks")
	return Vector3i(counts.Meridian,counts.Basin,faces)


func _check_face(n: Label3D,plate: MeshInstance3D) -> int:
	var ink := n.get_aabb().grow(float(n.outline_size)*n.pixel_size)
	var relative := n.global_transform.affine_inverse()*plate.global_transform
	var surface := relative*plate.get_aabb()
	if ink.size.x<.01 or ink.size.y<.01 or ink.position.x<surface.position.x+.006 or ink.end.x>surface.end.x-.006 \
			or ink.position.y<surface.position.y+.006 or ink.end.y>surface.end.y-.006 or not surface.end.z<-.001:
		bad += 1
		printerr("WORLD PLAQUE FAIL: ",n.get_path()," ink ",ink," outside physical face ",surface)
	return 1
