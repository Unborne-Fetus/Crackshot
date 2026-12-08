extends Node3D
## Shared arena deck and cover, also used as the walk-on roof of relay towers.
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const DECK_Y := 900.0
const HALF_WIDTH := 29.0
const HALF_LENGTH := 32.0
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


func build(title: String,tint: Color,rooftop := false) -> void:
	var steel := _material(Color("#273343"),.26,.53)
	var floor := _material(Color("#3b434c"),.32,.44)
	var cover := _material(Color("#505864"),.35,.47)
	var glow_strip := _material(tint,.80,.18)
	_slab("Deck",Vector3(60,1,66),Vector3(0,-.5,0),floor)
	if not rooftop:
		_slab("Roof",Vector3(60,1,66),Vector3(0,CEILING+.5,0),steel)
	var barrier_height := 2.4 if rooftop else CEILING
	for side: float in [-1.0,1.0]:
		_slab("LongBarrier",Vector3(1,barrier_height,66),Vector3(side*(HALF_WIDTH+.5),barrier_height*.5,0),steel)
		if rooftop:
			# The entrance spans the same central opening as the ladder.
			_slab("EntryBarrier",Vector3(29.0,barrier_height,1),Vector3(side*15.50,barrier_height*.5,HALF_LENGTH+.5),steel)
		else:
			_slab("EndBarrier",Vector3(60,CEILING,1),Vector3(0,CEILING*.5,side*(HALF_LENGTH+.5)),steel)
			_slab("CeilingStrip",Vector3(1.1,.08,57),Vector3(side*16,CEILING-.06,0),glow_strip,false)
		_slab("WallLight",Vector3(.08,.18,57),Vector3(side*(HALF_WIDTH-.06),barrier_height-.31 if rooftop else 4.2,0),glow_strip,false)
		_slab("FloorGuide",Vector3(.12,.018,52),Vector3(side*25,.012,0),glow_strip,false)
	if rooftop:
		_slab("RearBarrier",Vector3(60,barrier_height,1),Vector3(0,barrier_height*.5,-HALF_LENGTH-.5),steel)
	for i in COVER.size():
		var at: Vector3 = COVER[i]
		var width := 4.9 if i<4 else 3.7
		_slab("BlastCover",Vector3(width,3.6,2.4),at+Vector3.UP*1.8,cover)
		_slab("CoverBand",Vector3(width+.02,.10,2.42),at+Vector3.UP*2.75,glow_strip,false)
	if rooftop:
		_slab("WalkOnThreshold",Vector3(4.0,.024,.25),Vector3(0,.015,ENTRY.z-.8),glow_strip,false)
		_fit_crest_deck(tint)
		if ghostlight_foundry:
			_skin_ghostlight_rooftop()
			_build_phase_cover()
		return
	_slab("LiftThreshold",Vector3(7,.024,.32),ENTRY+Vector3(0,-.08,-2),glow_strip,false)
	var plaque := _material(Color("#17232c"),.14,.48)
	_slab("ArenaTitleBacking",Vector3(18.0,2.05,.10),Vector3(0,6.4,-31.95),plaque,false)
	_slab("LiftReturnBacking",Vector3(8.8,2.0,.10),Vector3(0,2.44,31.95),plaque,false)
	_label("ArenaTitle",title,Vector3(0,6.4,-31.87),tint,110,.014,Vector2(17.45,1.72))
	_label("LiftHeading","COMMAND LIFT",Vector3(0,2.82,31.87),tint,72,.014,Vector2(8.25,.86),PI)
	_label("LiftReturn","RETURN  /  X",Vector3(0,1.94,31.87),Color.WHITE,52,.013,Vector2(8.25,.63),PI)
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
	return absf(p.x)<=HALF_WIDTH and absf(p.z)<=HALF_LENGTH and p.y>=-.45 and p.y<=(RELAY_LOCK_HEIGHT if is_instance_valid(_rooftop_lock) else CEILING)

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

# Keep the former arena physics: skin the deck itself and its existing
# cover rather than introducing travel blockers near the ladder or entry.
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
		lanes.append(Transform3D(Basis.IDENTITY,Vector3(side*25.65,.011,.2)))
		boundaries.append(Transform3D(Basis.IDENTITY,Vector3(side*22.8,.024,.2)))
		for station:float in [-23.0,-11.5,0.0,11.5,23.0]:
			keys.append(Transform3D(Basis.IDENTITY,Vector3(side*28.968,.74,station)))
		for i in range(5):
			var point := Vector3(side*(2.82+float(i)*.45),.013,24.88)
			hatches.append(Transform3D(Basis(Vector3.UP,side*.55),point))
	for i in COVER.size():
		var at:Vector3 = COVER[i]
		var width := 4.9 if i<4 else 3.7
		# Inlaid frames define the barrier's real shape, not fake collision.
		for face:float in [-1.0,1.0]:
			if i<4:
				wide_frames.append(Transform3D(Basis.IDENTITY,at+Vector3(0,.17,face*1.205)))
			else:
				narrow_frames.append(Transform3D(Basis.IDENTITY,at+Vector3(0,.17,face*1.205)))
			for side:float in [-1.0,1.0]:
				tags.append(Transform3D(Basis.IDENTITY,at+Vector3(side*(width*.5-.18),.48,face*1.208)))
	_crest_batch(finish,"EdgeServiceLane",Vector3(5.68,.018,59.8),slate,lanes)
	_crest_batch(finish,"InlaidServiceBoundary",Vector3(.095,.012,59.8),inlay,boundaries)
	_crest_batch(finish,"RailKeys",Vector3(.048,.88,3.80),rail,keys)
	_crest_batch(finish,"EntryHazardHatch",Vector3(.16,.018,.84),oxide,hatches)
	_crest_batch(finish,"WideCoverBaseFrame",Vector3(4.80,.29,.042),slate,wide_frames)
	_crest_batch(finish,"NarrowCoverBaseFrame",Vector3(3.60,.29,.042),slate,narrow_frames)
	_crest_batch(finish,"CoverCornerTags",Vector3(.16,.54,.052),rail,tags)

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
		_slab("LockFlank",Vector3(.16,wall_h,66),Vector3(side*(HALF_WIDTH+.08),wall_h*.5,0),field,true,_rooftop_lock)
		_slab("LockEnd",Vector3(60,wall_h,.16),Vector3(0,wall_h*.5,side*(HALF_LENGTH+.08)),field,true,_rooftop_lock)
	_slab("LockCap",Vector3(60,.14,66),Vector3(0,RELAY_LOCK_HEIGHT+.36,0),field,true,_rooftop_lock)

func _material(color: Color,emission: float,metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .58
	mat.metallic = metal
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = emission
	return mat

func _slab(label: String,size: Vector3,at: Vector3,mat: Material,solid := true,parent: Node3D=null) -> void:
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
