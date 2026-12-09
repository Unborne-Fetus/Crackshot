extends SceneTree
const World:=preload("res://scripts/open_world.gd")
const Towers:=preload("res://scripts/waypoint_towers.gd")
const Player:=preload("res://scripts/player.gd")
const Save:=preload("res://scripts/campaign_save.gd")
const Arsenal:=preload("res://scripts/arsenal.gd")
const RelayHand:=preload("res://scripts/relay_hand.gd")
const SignFit:=preload("res://scripts/physical_sign_fit.gd")
var failures:=0
var activated:Array[StringName]=[]

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,note:String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT RELAY TERMINAL FAIL: ",note)

func _check_relay_presentation(kit: Node3D,hand: Node3D,owns: bool,tag: String) -> void:
	kit._process(1.0/60.0)
	_check(kit._view.is_visible_in_tree()==(not owns),"ordinary held view yields only while "+tag)
	_check((is_instance_valid(hand) and hand.is_visible_in_tree())==owns,"relay glove visibility: "+tag)
	if owns:
		for overlay: Node3D in [kit._glove,kit._grab_glove,kit._melee_palm,kit._melee_boot,kit._utility_hand]:
			_check(not overlay.is_visible_in_tree(),"no overlapping camera hand: "+tag)

func _check_terminal_caption(kiosk:Node3D,expected:String) -> void:
	var status:=kiosk.get_node("TerminalStatus") as Label3D
	var panel:=kiosk.get_node("RecessedTerminalScreen") as MeshInstance3D
	var extent:=SignFit.dimensions(status)
	var bounds:=panel.get_aabb()
	_check(status.text==expected and extent.x<=1.001 and extent.y<=(.331 if "\n" in expected else .171),"fitted terminal status: "+expected)
	_check(absf(status.position.x-panel.position.x)+extent.x*.5<bounds.size.x*.5 and
		absf(status.position.y-panel.position.y)+extent.y*.5<bounds.size.y*.5 and
		status.position.z>panel.position.z+bounds.end.z,"terminal caption remains inside and in front of its screen")

	if "\n" in expected:
		var drawn := status.get_aabb()
		var stroke := status.outline_size*status.pixel_size
		var cells_top := -INF
		for cell: Node in kiosk.find_children("HandshakeCell*","MeshInstance3D",false,false):
			cells_top=maxf(cells_top,cell.position.y+cell.get_aabb().end.y)
		_check(drawn.size.y>.16 and status.pixel_size>=.00315 and status.pixel_size<=.00401,
			"two-line 34 px glyphs %s at pitch %.6f must retain readable height" % [drawn.size,status.pixel_size])
		_check(status.position.x+drawn.position.x-stroke>=panel.position.x+bounds.position.x+.02
			and status.position.x+drawn.end.x+stroke<=panel.position.x+bounds.end.x-.02
			and status.position.y+drawn.position.y-stroke>=cells_top+.015
			and status.position.y+drawn.end.y+stroke<=panel.position.y+bounds.end.y-.015,
			"shaped action glyphs and outline fit actual screen above handshake cells")

func _frames(count:int) -> void:
	for _i in count:
		await physics_frame

func _run() -> void:
	for action:StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"jump",&"dash",&"crouch",&"sprint",&"run"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world:=World.new()
	root.add_child(world)
	var towers:=Towers.new()
	root.add_child(towers)
	towers.setup(world)
	towers.unlocked.connect(func(id:StringName): activated.append(id))
	var id:=Towers.GHOSTLIGHT
	var row:Dictionary=towers._items[id]
	var center:=towers._center(row)
	towers.update_view(center,true)
	var hub:Node3D=towers._live[id]
	var roof:Node3D=towers._roofs[id]
	var kiosk:=roof.get_node("SummitLinkTerminal") as StaticBody3D
	var guide:=towers.nearest_command_guide(towers._access_point(row))
	_check(guide.get("hoist",false),"all approach cues still lead to the real Ghostlight hoist")
	var player:=Player.new()
	root.add_child(player)
	var kit:=Arsenal.new()
	root.add_child(kit)
	kit.setup(player,player.camera)
	kit.held_scenery_clearance=false
	kit.set_process(false)
	kit.set_physics_process(false)
	var front:=kiosk.to_global(Vector3(0,.05,1.34))
	player.relocate_player(front)
	await _frames(8)
	_check(player.is_on_floor() and towers.terminal_prompt(front).begins_with("Terminal locked") and not towers.start_terminal(player),
		"a grounded player cannot start hacking before defeating the guard")
	_check(not towers.landing(id).is_finite(),"terminal interaction cannot fake or pre-unlock Atlas travel")
	_check_terminal_caption(kiosk,"GUARD LOCK")
	_check(not player.camera.has_node("RelayActionHand"),"rejected input cannot spawn an animation")
	_check_relay_presentation(kit,null,false,"locked input is rejected")
	var deckwork:=roof.get_node_or_null("GhostlightFoundryDeckwork") as Node3D
	_check(deckwork!=null and deckwork.get_child_count()>=50 and deckwork.find_children("*","CollisionObject3D",true,false).is_empty(),
		"new forge rooftop uses fitted visible armor and floor markings but adds no traversal collision")
	# Trigger, then kill the actual rooftop guard, not a mocked status flip.
	player.relocate_player(towers._challenge_point(row))
	towers.update_summit_encounter(player.global_position,true)
	var boss:CharacterBody3D=world._commander
	_check(is_instance_valid(boss),"entering the old threshold engages the real guard")
	if is_instance_valid(boss):
		boss._arena_stage=2
		boss._arena_exposed=1.0
		boss.take_damage(10000)
	await _frames(5)
	_check(not world.command_arena_active() and id in towers.pending_ids() and activated.is_empty(),"victory opens the arena but leaves the link offline")
	towers.update_summit_encounter(towers._challenge_point(row),true)
	_check(not world.command_arena_active(),"returning before hacking cannot respawn the defeated guard")
	var saved:="user://relay-terminal-%d.save"%Time.get_ticks_usec()
	_check(Save.write(saved,{"position":front,"waypoints":[&"basin_relay_23"],"relay_pending":towers.pending_ids(),"relay_dropped_cards":towers.dropped_cards()}),"post-victory pending link enters the ordinary checkpoint format")
	var state:=Save.read(saved)
	towers.set_unlocked(state.get("waypoints",[]))
	towers.set_pending(state.get("relay_pending",[]),state.get("relay_dropped_cards",{}))
	_check(id in towers.pending_ids() and &"basin_relay_23" in towers.unlocked_ids() and towers.landing(&"basin_relay_23").is_finite(),
		"reload restores pending hack while pre-existing travel unlock needs no re-hack")
	towers.update_view(center,true)
	hub=towers._live[id]
	roof=towers._roofs[id]
	kiosk=roof.get_node("SummitLinkTerminal") as StaticBody3D
	front=kiosk.to_global(Vector3(0,.05,1.34))
	player.relocate_player(front)
	await _frames(8)
	_check(towers.terminal_prompt(front)=="Retrieve the security keycard" and not towers.start_terminal(player),"a newly defeated guard's saved card cannot be skipped")
	_check_terminal_caption(kiosk,"CARD REQUIRED")
	var card:=roof.get_node("DroppedSecurityKeycard") as Node3D
	player.relocate_player(card.global_position)
	await _frames(8)
	_check(towers.terminal_prompt(player.global_position)=="Pick up security keycard" and towers.start_terminal(player) and towers.dropped_cards().is_empty(),
		"the streamed physical card can be collected exactly once")
	_check(not player.camera.has_node("RelayActionHand"),"collecting the physical card does not trigger a terminal swipe")
	player.relocate_player(front)
	await _frames(8)
	_check(towers.terminal_prompt(front)=="Swipe security keycard","collected cards unlock the terminal swipe")
	_check_terminal_caption(kiosk,"SWIPE CARD")
	towers.set_pending([id])
	_check(towers.terminal_prompt(front)=="Swipe security keycard","old saves already pending do not require a retroactive pickup")
	_check(towers.start_terminal(player),"post-fight action starts a timed visible terminal handshake")
	var hand:=player.camera.get_node_or_null("RelayActionHand") as RelayHand
	_check(hand!=null and hand.visible and hand._card.visible and hand._action==RelayHand.Action.SWIPE,"accepted swipe shows a view-space glove holding the card")
	_check_relay_presentation(kit,hand,true,"swipe starts")
	_check(hand!=null and hand._hand==hand._hands[1] and hand._card.get_parent().get_parent()==hand._hands[1] and hand._control.name=="SecurityCardReader",
		"the right glove handles the card at the reader on the right")
	if hand!=null:
		hand._pose(.35)
		var from:=hand._hand.position.x
		hand._pose(.60)
		_check(hand._hand.position.x>from+.24,"the swipe visibly crosses the reader")
		_check_relay_presentation(kit,hand,true,"swipe crosses the reader")
		hand._elapsed=.2
		_check(towers.start_terminal(player) and is_equal_approx(hand._elapsed,.2),"an early input doesn't restart the swipe")
		player.set_report_pose_frozen(true)
		hand._process(.10)
		_check(is_equal_approx(hand._elapsed,.2),"report capture keeps the hand pose still")
		player.set_report_pose_frozen(false)
	await _frames(38)
	_check_terminal_caption(kiosk,"VERIFYING LINK")
	var animated:Dictionary=towers._terminals[id]
	var actuator:MeshInstance3D=animated.lever
	var bars:Array[MeshInstance3D]=animated.bars
	_check(towers.terminal_prompt(front).contains("%") and actuator.rotation.x<-.45 and bars[0].mesh!=bars[-1].mesh and activated.is_empty(),
		"scan bar and lever animate before one-shot unlock")
	player.relocate_player(kiosk.to_global(Vector3(0,.05,3.12)))
	await _frames(8)
	_check(towers._hacking==&"" and id in towers.pending_ids() and id not in towers.unlocked_ids(),
		"walking away cancels only the handshake and safely preserves the defeated guard")
	_check(hand!=null and not hand.visible,"walking away leaves no lingering glove")
	_check_relay_presentation(kit,hand,false,"walking away aborts")
	player.relocate_player(front)
	await _frames(8)
	_check(towers.start_terminal(player),"canceled handshake can be restarted")
	await _frames(62)
	_check(activated.is_empty() and towers.terminal_prompt(front)=="Tune relay channel",
		"first scan stops until addressed; idle or early inputs cannot unlock")
	await process_frame
	_check_terminal_caption(kiosk,"TUNE RELAY\nCHANNEL")
	_check_relay_presentation(kit,hand,true,"waiting for the tune input without a weapon flash")
	var held_poses: Array[Transform3D] = [hand._hands[0].transform,hand._hands[1].transform]
	_check(towers.start_terminal(player),"interact tunes the prompted relay channel")
	if hand!=null:
		_check(hand.visible and not hand._card.visible and hand._action==RelayHand.Action.TUNE,"tuning is visible without a redundant card")
		_check_relay_presentation(kit,hand,true,"tuning starts")
		_check(hand._hand==hand._hands[0] and hand._control.name=="RelayHandshakeLever" and hand._hands[0].transform.is_equal_approx(held_poses[0])
			and hand._hands[1].transform.is_equal_approx(held_poses[1]),
			"the left glove takes over at the left lever without snapping")
		hand._pose(.35)
		var start_turn:=hand._hand.rotation.z
		hand._pose(.60)
		_check(hand._hand.rotation.z>start_turn+.65,"tuning has a distinct visible wrist turn")
	await _frames(65)
	_check(activated.is_empty() and towers.terminal_prompt(front)=="Transmit relay code",
		"second scan requires a separate explicit transmission")
	await process_frame
	_check_terminal_caption(kiosk,"TRANSMIT\nRELAY CODE")
	_check_relay_presentation(kit,hand,true,"waiting for transmit without a weapon flash")
	_check(towers.start_terminal(player),"interact transmits the pending code")
	if hand!=null:
		_check(hand.visible and not hand._card.visible and hand._action==RelayHand.Action.TRANSMIT,"transmit has an independent glove cue")
		_check(hand._hand==hand._hands[1] and hand._control.name=="RelayTransmitButton","the right index finger uses the physical transmit button")
		hand._pose(.39)
		var start_tap:=hand._hand.position.z
		hand._pose(.47)
		_check(hand._hand.position.z<start_tap-.04,"transmission taps forward then releases")
		_check_relay_presentation(kit,hand,true,"transmit taps")
	await _frames(60)
	_check(hand!=null and not hand.visible and not hand.is_processing(),"both gloves stow after the link settles with no idle update")
	_check_relay_presentation(kit,hand,false,"terminal completes")
	_check(activated==[id] and id not in towers.pending_ids() and id in towers.unlocked_ids() and towers.landing(id).is_finite(),
		"full physical handshake emits exactly one matching travel unlock")
	_check(towers.terminal_prompt(front)=="Relay online" and not towers.start_terminal(player),"published online state is readable and cannot repeat rewards")
	_check_terminal_caption(kiosk,"LINKED")
	var sign:=hub.get_node("SummitChallenge") as Label3D
	var spine:=hub.get_node("BeaconSpine") as MeshInstance3D
	var backing:=hub.get_node("SummitSignBack") as MeshInstance3D
	_check(sign.text=="RELAY ONLINE" and sign.position.z>backing.position.z+backing.get_aabb().end.z
		and backing.position.z+backing.get_aabb().position.z>spine.position.z+spine.get_aabb().end.z,
		"online letters and backing really project in front of the central post that covered them")
	var standing:=center+Vector3(-.77,towers.summit_height(row)+1.64,sign.position.z+5.00)
	for x:float in [-1.6,0,1.6]:
		var face:=sign.to_global(Vector3(x,0,.01))
		var ray:=PhysicsRayQueryParameters3D.create(standing,face,1,[player.get_rid()])
		_check(world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"marked direction unobstructed across left, middle and right text")
	towers.update_view(towers._access_point(towers._items[&"basin_relay_24"]),true)
	var other:Node3D=towers._live[&"basin_relay_24"]
	_check(other.has_node("RemnantCrestTooth") and other.has_node("RelayLadder") and other.get_node("BeaconLens").mesh.material.albedo_color==Towers.HOSTILE_RED,
		"other locked towers read as hostile without changing their original climb")
	var other_id:=&"basin_relay_24"
	var other_roof:=towers._roofs[other_id] as Node3D
	var other_kiosk:=other_roof.get_node("SummitLinkTerminal") as StaticBody3D
	_check_terminal_caption(other_kiosk,"GUARD LOCK")
	var ordinary_cabinet:=other_kiosk.get_node("SealedRelayCabinet") as MeshInstance3D
	var desired_center:=ordinary_cabinet.global_position
	var walkon:=towers._challenge_point(towers._items[other_id])
	await _frames(2)
	var space:=world.get_world_3d().direct_space_state
	var front_ray:=PhysicsRayQueryParameters3D.create(desired_center+Vector3.BACK*2.,desired_center,1,[player.get_rid()])
	_check(space.intersect_ray(front_ray).get("collider")==other_kiosk,
		"ordinary relay control screen and actuator now belong to a grounded physical cabinet")
	var fittings:=other_roof.get_node("RelayCrestDeckwork")
	var authored_count:=0
	for mesh:Node in fittings.get_children():
		authored_count+=(mesh as MultiMeshInstance3D).multimesh.instance_count
	_check(fittings.get_child_count()==7 and authored_count==60 and fittings.find_children("*","CollisionObject3D",true,false).is_empty(),
		"60 roof fittings are batched in seven draws without collision inflation")
	var pitch:=other_roof.to_global(Vector3(0,.75,16))
	var lane:=PhysicsRayQueryParameters3D.create(walkon+Vector3.UP*.75,pitch,1,[player.get_rid()])
	_check(space.intersect_ray(lane).is_empty(),"central arena lane retains the approach and ascent clearance")
	var approach:=towers._access_point(towers._items[other_id])
	var warning:=other.get_node("WarningIndicatorL") as MeshInstance3D
	var labels:=other.find_children("PerimeterWarning*","Label3D",false,false)
	var post_ray:=PhysicsRayQueryParameters3D.create(warning.global_position+Vector3(0,-.35,2.0),warning.global_position+Vector3(0,-.35,-.30),1,[player.get_rid()])
	_check(space.intersect_ray(post_ray).get("collider")==other and labels.size()==2 and labels[0].text.contains("PERIMETER"),
		"both grounded warning posts flank the marked climbing approach")
	_check(space.intersect_ray(PhysicsRayQueryParameters3D.create(approach+Vector3.UP*.7,approach+Vector3.DOWN*.4,1,[player.get_rid()])).get("collider")==other,
		"the original apron access point stays grounded")
	towers.set_unlocked([other_id])
	_check(warning.mesh.material.albedo_color==Towers.MINT and labels[0].text=="LINKED",
		"an allied relay visibly turns off its hostile perimeter warning")
	Save.clear([saved])
	if failures==0:
		print("CRACKSHOT RELAY TERMINAL PASS: real boss gate, visible cancelable handshake, safe legacy progress, fitted summit architecture and sign")
	quit(int(failures>0))
