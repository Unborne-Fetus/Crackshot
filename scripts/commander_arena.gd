extends Node3D
## Shared arena deck and cover, also used as the walk-on roof of relay towers.
const DECK_Y := 900.0
const HALF_WIDTH := 29.0
const HALF_LENGTH := 32.0
const CEILING := 11.0
const RELAY_LOCK_HEIGHT := 15.0

var _rooftop_lock: Node3D
var seals_during_fight := false
var ghostlight_foundry := false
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
		if ghostlight_foundry:
			_skin_ghostlight_rooftop()
		return
	_slab("LiftThreshold",Vector3(7,.024,.32),ENTRY+Vector3(0,-.08,-2),glow_strip,false)
	_label(title,Vector3(0,6.4,-31.87),tint,110,.014)
	_label("COMMAND LIFT",Vector3(0,2.8,31.87),tint,72,.014,PI)
	_label("RETURN  /  X",Vector3(0,1.95,31.88),Color.WHITE,52,.013,PI)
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

func set_rooftop_sealed(sealed: bool) -> void:
	if not sealed:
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

func _label(value: String,at: Vector3,tint: Color,font: int,pixel: float,yaw := 0.0) -> void:
	var sign := Label3D.new()
	sign.text = value
	sign.position = at
	sign.rotation.y = yaw
	sign.modulate = tint
	sign.font_size = font
	sign.pixel_size = pixel
	sign.outline_size = 10
	add_child(sign)
