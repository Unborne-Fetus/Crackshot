extends Node3D
## Shared arena deck and cover, also used as the walk-on roof of relay towers.
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const DECK_Y := 900.0
const HALF_WIDTH := 29.0
const HALF_LENGTH := 32.0
const OUTPOST_HALF_WIDTH := 40.0
const OUTPOST_REAR_Z := -52.0
const OUTPOST_LIFT_X := 5.4
const OUTPOST_LIFT_HALF_OPENING := 1.28
const OUTPOST_LIFT_OPENING_HEIGHT := 2.70
const CEILING := 11.0
const RELAY_LOCK_HEIGHT := 15.0
const SHIFT_HEALTH_FRACTION := .55
const SHIFT_WARNING_SECONDS := .8
const SHIFT_RISE_SECONDS := .65
const SHIFT_HEIGHT := 2.8
const SHIFT_FULL_Y := SHIFT_HEIGHT*.5
const SHIFT_STORED_Y := -SHIFT_FULL_Y
const SHIFT_LOCATIONS := [Vector3(-9,0,3),Vector3(9,0,3)]

var _rooftop_lock: Node3D
var _outpost_rooftop := false
var _deck_half_width := HALF_WIDTH
var _deck_rear := -HALF_LENGTH
var _deck_center_z := 0.0
var _deck_span := HALF_LENGTH*2.0
var seals_during_fight := false
var ghostlight_foundry := false
var _phase_commander: CharacterBody3D
var _phase_cover: Array[StaticBody3D] = []
var _phase_guides: Array[MeshInstance3D] = []
var _phase_amount: Array[float] = [0.,0.]
var _phase_warning := 0.0
var _phase_started := false
const ENTRY := Vector3(0,.10,27)
const BOSS := Vector3(0,.11,-11)
const EXIT_DISTANCE := 4.5
const COVER := [
	Vector3(-12,0,-15),Vector3(12,0,-15),
	Vector3(-15,0,0),Vector3(15,0,0),
	Vector3(-7,0,14),Vector3(7,0,14),
]

# Ordinary rooftop covers share a dependable east refuge but present
# different central lanes, opposed sightlines and paths around the next bay.
# x, z, width, depth, height, yaw (degrees); no changes to boundaries.
const RELAY_COVER_PLANS := [
	[[-11,-12,5.6,2.4,3.6,-27],[10,-11,4.8,2.4,3.6,24],[-14,2,5.4,2.2,3.3,57],
	 [15,0,4.9,2.4,3.6,0],[-6,10,4.2,2.2,2.6,-27],[8,13,4.0,2.4,3.4,37]],
	[[-8,-14,5.1,2.4,3.6,12],[12,-10,4.7,2.4,3.6,-45],[-6,-1,3.2,5.6,3.1,0],
	 [15,0,4.9,2.4,3.6,0],[-12,11,4.4,2.4,3.6,20],[6,10,3.4,3.2,2.6,0]],
	[[-14,-8,4.3,3.4,3.6,33],[9,-13,5.4,2.4,3.6,5],[5,2,4.8,2.5,3.5,-36],
	 [15,0,4.9,2.4,3.6,0],[-10,8,4.8,2.5,3.3,32],[9,13,3.7,2.3,2.6,-27]],
]
var _cover_plan:Array[Array]=[]

func _choose_cover_plan(plan:int) -> void:
	_cover_plan.clear()
	if plan>=0:
		_cover_plan.assign(RELAY_COVER_PLANS[plan%RELAY_COVER_PLANS.size()])
		return
	for i in COVER.size():
		_cover_plan.append([COVER[i].x,COVER[i].z,4.9 if i<4 else 3.7,2.4,3.6,0])


func build(title: String,tint: Color,rooftop := false,relay_plan := -1,outpost_tower := false) -> void:
	_outpost_rooftop = rooftop and outpost_tower
	_deck_half_width = OUTPOST_HALF_WIDTH if _outpost_rooftop else HALF_WIDTH
	_deck_rear = OUTPOST_REAR_Z if _outpost_rooftop else -HALF_LENGTH
	_deck_center_z = (_deck_rear+HALF_LENGTH)*.5
	_deck_span = HALF_LENGTH-_deck_rear
	var ordinary_plan := relay_plan if rooftop and not ghostlight_foundry else -1
	_choose_cover_plan(ordinary_plan)
	if _outpost_rooftop:
		# Extend the playable space away from the established approach.
		# Distinct side pockets leave the front arrival and rear center clear.
		for side:float in [-1.,1.]:
			_cover_plan.append([side*29.0,-6.0,5.2,2.5,3.4,side*32.0])
			_cover_plan.append([side*15.0,-34.0,6.0,2.6,3.6,side*24.0])
	var steel := _material(Color("#273343"),.26,.53)
	var floor := _material(Color("#3b434c"),.32,.44)
	var cover := _material(Color("#505864"),.35,.47)
	var glow_strip := _material(tint,.80,.18)
	_slab("Deck",Vector3(2.0*_deck_half_width+2.,1,_deck_span+2.),Vector3(0,-.5,_deck_center_z),floor)
	if not rooftop:
		_slab("Roof",Vector3(60,1,66),Vector3(0,CEILING+.5,0),steel)
	var barrier_height := 2.4 if rooftop else CEILING
	for side: float in [-1.0,1.0]:
		_slab("LongBarrier",Vector3(1,barrier_height,_deck_span+2.),Vector3(side*(_deck_half_width+.5),barrier_height*.5,_deck_center_z),steel)
		if rooftop and not _outpost_rooftop:
			# A relay's entrance spans the same central opening as its ladder.
			_slab("EntryBarrier",Vector3(29.0,barrier_height,1),Vector3(side*15.50,barrier_height*.5,HALF_LENGTH+.5),steel)
		elif not rooftop:
			_slab("EndBarrier",Vector3(60,CEILING,1),Vector3(0,CEILING*.5,side*(HALF_LENGTH+.5)),steel)
			_slab("CeilingStrip",Vector3(1.1,.08,57),Vector3(side*16,CEILING-.06,0),glow_strip,false)
		_slab("WallLight",Vector3(.08,.18,_deck_span-7.),Vector3(side*(_deck_half_width-.06),barrier_height-.31 if rooftop else 4.2,_deck_center_z),glow_strip,false)
		_slab("FloorGuide",Vector3(.12,.018,_deck_span-12.),Vector3(side*(_deck_half_width-4.),.012,_deck_center_z),glow_strip,false)
	if _outpost_rooftop:
		_outpost_front_jambs("EntryBarrier",barrier_height,1.,HALF_LENGTH+.5,steel,self)
	if rooftop:
		_slab("RearBarrier",Vector3(_deck_half_width*2.+2.,barrier_height,1),Vector3(0,barrier_height*.5,_deck_rear-.5),steel)
	for spec:Array in _cover_plan:
		var at:=Vector3(spec[0],0,spec[1])
		var size:=Vector3(spec[2],spec[4],spec[3])
		var facing:=Basis(Vector3.UP,deg_to_rad(spec[5]))
		_slab("BlastCover",size,at+Vector3.UP*size.y*.5,cover,true,self,facing)
		_slab("CoverBand",Vector3(size.x+.02,.10,size.z+.02),at+Vector3.UP*(size.y-.85),glow_strip,false,self,facing)
	if rooftop:
		_slab("WalkOnThreshold",Vector3(4.0,.024,.25),Vector3(0,.015,ENTRY.z-.8),glow_strip,false)
		_fit_crest_deck(tint)
		if ghostlight_foundry:
			_skin_ghostlight_rooftop()
			_build_phase_cover()
		elif _outpost_rooftop:
			_slab("TowerLiftSill",Vector3(2.48,.022,1.15),Vector3(OUTPOST_LIFT_X,.013,HALF_LENGTH+.20),glow_strip,false)
		elif ordinary_plan>=0:
			_build_relay_return_marks()
		if not outpost_tower:
			return
	_slab("LiftThreshold",Vector3(7,.024,.32),ENTRY+Vector3(0,-.08,-2),glow_strip,false)
	var plaque := _material(Color("#17232c"),.14,.48)
	var lift_x := OUTPOST_LIFT_X if _outpost_rooftop else 0.0
	var lift_rise := 1.40 if _outpost_rooftop else 0.0
	_slab("ArenaTitleBacking",Vector3(18.0,2.05,.10),Vector3(0,6.4,_deck_rear+.05),plaque,false)
	_slab("LiftReturnBacking",Vector3(8.8,2.0,.10),Vector3(lift_x,2.44+lift_rise,31.95),plaque,false)
	_label("ArenaTitle",title,Vector3(0,6.4,_deck_rear+.13),tint,110,.014,Vector2(17.45,1.72))
	_label("LiftHeading","COMMAND LIFT",Vector3(lift_x,2.82+lift_rise,31.87),tint,72,.014,Vector2(8.25,.86),PI)
	_label("LiftReturn","RETURN  /  X",Vector3(lift_x,1.94+lift_rise,31.87),Color.WHITE,52,.013,Vector2(8.25,.63),PI)
	if outpost_tower:
		# Tie each fitted sign to the summit railing rather than floating
		# where the enclosed arena used to have a full-height wall.
		for side: float in [-1.0,1.0]:
			_slab("SummitTitleStanchion",Vector3(.24,5.85,.30),Vector3(side*7.5,3.58,_deck_rear-.12),steel,false)
			_slab("SummitLiftStanchion",Vector3(.22,4.28,.30),Vector3(lift_x+side*3.75,2.24,32.14),steel,false)
		return
	for side: float in [-1.0,1.0]:
		for station: float in [-18.0,0.0,19.0]:
			var light := OmniLight3D.new()
			light.position = Vector3(side*14,8.6,station)
			light.light_color = Color.WHITE.lerp(tint,.22)
			light.light_energy = 1.25
			light.omni_range = 31
			light.shadow_enabled = false
			add_child(light)


func contains_feet(at: Vector3) -> bool:
	var p := to_local(at)
	return absf(p.x)<=_deck_half_width and p.z>=_deck_rear and p.z<=HALF_LENGTH \
		and p.y>=-.45 and p.y<=(RELAY_LOCK_HEIGHT if is_instance_valid(_rooftop_lock) else CEILING)

func _outpost_front_jambs(label:String,height:float,thickness:float,z:float,material:Material,holder:Node3D) -> void:
	var left := OUTPOST_LIFT_X-OUTPOST_LIFT_HALF_OPENING
	var right := OUTPOST_LIFT_X+OUTPOST_LIFT_HALF_OPENING
	var outer := _deck_half_width+1.
	_slab(label,Vector3(left+outer,height,thickness),Vector3((left-outer)*.5,height*.5,z),material,true,holder)
	_slab(label,Vector3(outer-right,height,thickness),Vector3((right+outer)*.5,height*.5,z),material,true,holder)
	if height>OUTPOST_LIFT_OPENING_HEIGHT:
		_slab(label+"Header",Vector3(right-left+.02,height-OUTPOST_LIFT_OPENING_HEIGHT,thickness),
			Vector3(OUTPOST_LIFT_X,(height+OUTPOST_LIFT_OPENING_HEIGHT)*.5,z),material,true,holder)

func _crest_batch(parent:Node3D,label:String,size:Vector3,mat:Material,poses:Array[Transform3D])->void:
	var box:=BoxMesh.new()
	box.size = size
	box.material = mat
	var batch:=MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = box
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
	var visual:=MultiMeshInstance3D.new()
	visual.name = label
	visual.multimesh = batch
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)

# Fit deck surfaces to the authored cover; markings have no collision.
func _fit_crest_deck(tint:Color) -> void:
	var finish := Node3D.new()
	finish.name = "RelayCrestDeckwork"
	add_child(finish)
	var slate := _material(Color("#202932"),.042,.47)
	var rail := _material(Color("#62707a").lerp(tint,.18),.075,.35)
	var inlay := _material(tint,.38,.20)
	var oxide := _material(Color("#9b5036"),.17,.28)
	var lanes:Array[Transform3D]=[]
	var boundaries:Array[Transform3D]=[]
	var keys:Array[Transform3D]=[]
	var hatches:Array[Transform3D]=[]
	var wide_frames:Array[Transform3D]=[]
	var narrow_frames:Array[Transform3D]=[]
	var tags:Array[Transform3D]=[]
	for side:float in [-1.0,1.0]:
		lanes.append(Transform3D(Basis.IDENTITY,Vector3(side*(_deck_half_width-3.35),.011,_deck_center_z+.2)))
		boundaries.append(Transform3D(Basis.IDENTITY,Vector3(side*(_deck_half_width-6.2),.024,_deck_center_z+.2)))
		for station:float in [-23.0,-11.5,0.0,11.5,23.0]:
			keys.append(Transform3D(Basis.IDENTITY,Vector3(side*(_deck_half_width-.032),.74,_deck_center_z+station*_deck_span/64.)))
		for i in range(5):
			var point := Vector3(side*(2.82+float(i)*.45),.013,24.88)
			hatches.append(Transform3D(Basis(Vector3.UP,side*.55),point))
	for i in _cover_plan.size():
		var spec:=_cover_plan[i]
		var at:=Vector3(spec[0],0,spec[1])
		var width:=float(spec[2])
		var depth:=float(spec[3])
		var facing:=Basis(Vector3.UP,deg_to_rad(spec[5]))
		for face:float in [-1.0,1.0]:
			var scaled:=facing.scaled_local(Vector3(width-.10,1,1))
			var fitted:=Transform3D(scaled,at+facing*Vector3(0,.17,face*(depth*.5+.005)))
			if i<4:
				wide_frames.append(fitted)
			else:
				narrow_frames.append(fitted)
			for side:float in [-1.0,1.0]:
				tags.append(Transform3D(facing,at+facing*Vector3(side*(width*.5-.18),.48,face*(depth*.5+.008))))
	_crest_batch(finish,"EdgeServiceLane",Vector3(5.68,.018,_deck_span-4.2),slate,lanes)
	_crest_batch(finish,"InlaidServiceBoundary",Vector3(.095,.012,_deck_span-4.2),inlay,boundaries)
	_crest_batch(finish,"RailKeys",Vector3(.048,.88,3.80),rail,keys)
	_crest_batch(finish,"EntryHazardHatch",Vector3(.16,.018,.84),oxide,hatches)
	_crest_batch(finish,"WideCoverBaseFrame",Vector3(1,.29,.042),slate,wide_frames)
	_crest_batch(finish,"NarrowCoverBaseFrame",Vector3(1,.29,.042),slate,narrow_frames)
	_crest_batch(finish,"CoverCornerTags",Vector3(.16,.54,.052),rail,tags)

# Restrict signs to the return wall and floor so the ladder mouth and
# cabinet remain reachable by the same approach, even during the fight.
func _build_relay_return_marks() -> void:
	var plate:=_material(Color("#1a252d"),.16,.40)
	var exit_tint:=Color("#b8f0e8")
	var link_tint:=Color("#f9ce85")
	_slab("RelayReturnBack",Vector3(5.7,.69,.10),Vector3(5.2,1.78,31.95),plate,false)
	_label("RelayReturnLabel","LADDER  >",Vector3(5.2,1.78,31.88),exit_tint,62,.011,Vector2(5.34,.50),PI)
	_slab("RelayLinkBack",Vector3(6.1,.69,.10),Vector3(-19.8,1.78,31.95),plate,false)
	_label("RelayLinkLabel","LINK TERMINAL",Vector3(-19.8,1.78,31.88),link_tint,62,.011,Vector2(5.7,.50),PI)
	var guide:=_material(exit_tint,.46,.16)
	for z:float in [24.5,27.2,29.9]:
		for side:float in [-1.0,1.0]:
			_slab("LadderReturnChevron",Vector3(.13,.022,1.24),Vector3(side*.45,.02,z),guide,false,self,Basis(Vector3.UP,-side*.71))
	var link:=_material(link_tint,.40,.16)
	for x:float in [-5.2,-8.9,-12.6,-16.3,-20.0]:
		for side:float in [-1.0,1.0]:
			_slab("LinkTerminalChevron",Vector3(.13,.022,1.24),Vector3(x,.02,23.0+side*.45),link,false,self,Basis(Vector3.UP,PI*.5-side*.71))

# The one reported relay has an open summit. Raise a visible lock field
# only during this fight, with a physical cap so extra jumps cannot bypass it.
# Turn the reported plain roof into an open Remnant forge. All armor
# plates stay on top of or inside their existing collider, so fighting
# sightlines and attack volumes remain the same.
func _skin_ghostlight_rooftop() -> void:
	var areas:=Node3D.new()
	areas.name="GhostlightFoundryDeckwork"
	add_child(areas)
	var dark:=_material(Color("#30272a"),0.0,.41)
	var plate:=_material(Color("#56413c"),0.0,.38)
	var oxide:=_material(Color("#924d31"),.13,.23)
	var seam:=_material(Color("#774734"),.08,.17)
	var deck:=get_node("Deck/DeckMesh") as MeshInstance3D
	deck.material_override=dark
	for i in COVER.size():
		var base:Vector3=COVER[i]
		var width:=4.90 if i<4 else 3.7
		_slab("FoundryCoverCrown",Vector3(width-.07,.044,2.26),base+Vector3.UP*3.579,plate,false,areas)
		for direction:float in [-1.0,1.0]:
			_slab("FoundryCoverHeel",Vector3(width-.24,.48,.03),base+Vector3(0,.28,direction*1.20),plate,false,areas)
			_slab("FoundryCoverBrow",Vector3(width-.19,.28,.03),base+Vector3(0,3.35,direction*1.20),oxide,false,areas)
	for side:float in [-1.,1.]:
		for z:float in [-28.,-15.,-2.,11.,24.]:
			_slab("BoltInParapetSkin",Vector3(.065,1.52,10.75),Vector3(side*29.01,1.02,z),plate,false,areas)
			_slab("OxideParapetInlay",Vector3(.070,.17,7.15),Vector3(side*28.979,1.39,z),oxide,false,areas)
		for z:float in [-30.5,-17.5,-4.5,8.5,21.5]:
			_slab("ArmoredFloorJoin",Vector3(14.0,.010,.082),Vector3(side*19.0,.006,z),seam,false,areas)
	var marker:=_material(Color("#755445"),.12,.12)
	for z:float in [-24.,-7.,10.,22.]:
		for side:float in [-1.0,1.0]:
			_slab("InlaidFoundryLanes",Vector3(.055,.009,3.15),Vector3(side*2.5,.008,z),marker,false,areas)
			(areas.get_child(areas.get_child_count()-1) as Node3D).rotation.y=side*.76

# The Ghostlight foundry's armored shutters rise after the commander
# takes substantial damage. They give the old open middle extra cover
# without closing the central travel lane or invalidating summit exits.
func _build_phase_cover() -> void:
	var assembly := Node3D.new()
	assembly.name = "FoundryPhaseShutters"
	add_child(assembly)
	var metal := _material(Color("#423433"),.03,.48)
	var warning := _material(Color("#e6a35e"),.85,.10)
	for at: Vector3 in SHIFT_LOCATIONS:
		_slab("RetractableShield",Vector3(3.8,SHIFT_HEIGHT,1.30),at+Vector3.UP*SHIFT_STORED_Y,metal,true,assembly)
		var slab := assembly.get_child(assembly.get_child_count()-1) as StaticBody3D
		slab.collision_layer=0
		slab.hide()
		_phase_cover.append(slab)
		_slab("ShiftWarning",Vector3(4.0,.024,1.52),at+Vector3.UP*.019,warning,false,assembly)
		var guide := assembly.get_child(assembly.get_child_count()-1) as MeshInstance3D
		guide.hide()
		_phase_guides.append(guide)

func bind_phase_commander(commander: CharacterBody3D) -> void:
	if ghostlight_foundry:
		_phase_commander=commander

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_phase_commander) or not is_instance_valid(_rooftop_lock) \
		or _phase_cover.is_empty() or _phase_commander.health<=0.0:
		return
	if not _phase_started:
		if _phase_commander.health>_phase_commander.max_health*SHIFT_HEALTH_FRACTION:
			return
		_phase_started=true
		_phase_warning=SHIFT_WARNING_SECONDS
	if _phase_warning>0.0:
		_phase_warning=maxf(_phase_warning-delta,0.)
		for guide in _phase_guides:
			guide.visible=fmod(_phase_warning,.26)>.10
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	for i in _phase_cover.size():
		if _phase_amount[i]>=1.0:
			continue
		# Do not deploy into either actor (including jumps through the
		# swept volume). Finish the staged move only after they clear it.
		var at: Vector3=SHIFT_LOCATIONS[i]
		var occupied:=_phase_occupied(at,_phase_commander) or _phase_occupied(at,player)
		_phase_guides[i].visible=occupied
		if occupied:
			continue
		var body:=_phase_cover[i]
		body.show()
		_phase_amount[i]=minf(1.,_phase_amount[i]+delta/SHIFT_RISE_SECONDS)
		body.position.y=lerpf(SHIFT_STORED_Y,SHIFT_FULL_Y,smoothstep(0.,1.,_phase_amount[i]))
		if _phase_amount[i]>=1.0:
			body.collision_layer=1

func _phase_occupied(at: Vector3,actor: Node3D) -> bool:
	if not is_instance_valid(actor):
		return false
	var foot:=to_local(actor.global_position)-at
	return absf(foot.x)<2.55 and absf(foot.z)<1.30 and foot.y>=-.5 and foot.y<SHIFT_HEIGHT+.55

func _reset_phase_cover() -> void:
	_phase_commander=null
	_phase_started=false
	_phase_warning=0.
	for i in _phase_cover.size():
		_phase_amount[i]=0.
		var body:=_phase_cover[i]
		body.collision_layer=0
		body.position.y=SHIFT_STORED_Y
		body.hide()
		_phase_guides[i].hide()

func set_rooftop_sealed(sealed: bool) -> void:
	if not sealed:
		_reset_phase_cover()
		if is_instance_valid(_rooftop_lock):
			var barrier := _rooftop_lock
			_rooftop_lock = null
			barrier.hide()
			for wall: StaticBody3D in barrier.get_children():
				wall.set_deferred(&"collision_layer",0)
			barrier.queue_free()
		return
	if not seals_during_fight or is_instance_valid(_rooftop_lock):
		return
	_rooftop_lock = Node3D.new()
	_rooftop_lock.name = "SummitLockField"
	add_child(_rooftop_lock)
	var field := _material(Color(.16,.64,.83,.16),.27,.06)
	field.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var wall_h := RELAY_LOCK_HEIGHT+.5
	for side in [-1.0,1.0]:
		_slab("LockFlank",Vector3(.16,wall_h,_deck_span+2.),Vector3(side*(_deck_half_width+.08),wall_h*.5,_deck_center_z),field,true,_rooftop_lock)
	_slab("LockEnd",Vector3(2.*_deck_half_width+2.,wall_h,.16),Vector3(0,wall_h*.5,_deck_rear-.08),field,true,_rooftop_lock)
	if _outpost_rooftop:
		# The lift's own upper safety gate closes this opening when the
		# carrier is away. A sealed arena still has a solid header above it.
		_outpost_front_jambs("LockEnd",wall_h,.16,HALF_LENGTH+.08,field,_rooftop_lock)
	else:
		_slab("LockEnd",Vector3(60,wall_h,.16),Vector3(0,wall_h*.5,HALF_LENGTH+.08),field,true,_rooftop_lock)
	_slab("LockCap",Vector3(2.*_deck_half_width+2.,.14,_deck_span+2.),Vector3(0,RELAY_LOCK_HEIGHT+.36,_deck_center_z),field,true,_rooftop_lock)

func _material(color: Color,emission: float,metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .58
	mat.metallic = metal
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = emission
	return mat

func _slab(label: String,size: Vector3,at: Vector3,mat: Material,solid := true,parent: Node3D=null,facing:=Basis.IDENTITY) -> void:
	if not is_instance_valid(parent):
		parent = self
	var visual := MeshInstance3D.new()
	visual.name = label+"Mesh"
	var box := BoxMesh.new()
	box.size = size
	visual.mesh = box
	visual.material_override = mat
	if parent!=self:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if solid:
		var body := StaticBody3D.new()
		body.name = label
		body.position = at
		body.basis = facing
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var volume := BoxShape3D.new()
		volume.size = size
		shape.shape = volume
		body.add_child(shape)
		body.add_child(visual)
		parent.add_child(body,true)
	else:
		visual.position = at
		visual.basis = facing
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(visual,true)

func _label(node_name: String,value: String,at: Vector3,tint: Color,font: int,pixel: float,area: Vector2,yaw := 0.0) -> void:
	var sign := Label3D.new()
	sign.name = node_name
	sign.text = value
	sign.position = at
	sign.rotation.y = yaw
	sign.modulate = tint
	sign.font_size = font
	sign.pixel_size = pixel
	sign.outline_size = 10
	SignFit.fit(sign,area)
	add_child(sign)
