extends Node3D
## Five racks, six scoring plates each. A miss breaks the multiplier.
signal contact(points: int, bull: bool)
signal completed
const Impact := preload("res://scripts/duel/impact.gd")
const Audio := preload("res://scripts/field_audio.gd")
const RED := Color("e34423")
const SAFE := Color("2274ba")
const GOLD := Color("ffd272")
const WHITE := Color("fff1cb")
const RACKS := 5
const LIMIT := 42.
const LAYOUT := [Vector2(-3.27,1.02),Vector2(-2.38,2.43),Vector2(-1.37,1.22),Vector2(-.49,2.62),Vector2(.54,1.15),Vector2(1.43,2.45),Vector2(2.46,1.),Vector2(3.36,2.59)]
var frame := Node3D.new()
var plates: Array[StaticBody3D] = []
var rack := 0
var left := 0
var points := 0
var hits := 0
var centers := 0
var chain := 0
var longest := 0
var rest := 0.
var previous_chain := 0
var safety := 0
var finished := false
var swing := 0.

class Plate extends StaticBody3D:
	var gallery
	var live := false
	var safe := false
	var offset := Vector3.ZERO
	var health := 1.
	var cord := MeshInstance3D.new()
	var face: Node3D
	var bull := false
	var materials: Array[StandardMaterial3D] = []
	var fall: Tween

	func _ready() -> void:
		collision_layer = 0
		face = Node3D.new()
		add_child(face)
		for i in 2:
			var shape := CollisionShape3D.new()
			shape.shape = CylinderShape3D.new()
			shape.shape.radius = .139 if i==0 else .414
			shape.shape.height = .05
			shape.rotation.x = PI*.5
			shape.position.z = .065 if i==0 else 0.
			add_child(shape)
		for i in 5:
			var piece := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = [.427,.39,.319,.258,.141][i]
			disc.bottom_radius = disc.top_radius
			disc.height = .056 if i==0 else .014
			disc.radial_segments = 36
			var mat := StandardMaterial3D.new()
			mat.emission_enabled = true
			mat.roughness = .44
			materials.append(mat)
			piece.mesh = disc
			piece.material_override = mat
			piece.rotation.x = PI*.5
			piece.position.z = .026*i
			face.add_child(piece)
		cord.mesh = BoxMesh.new()
		cord.mesh.size = Vector3(.017,4.,.017)
		cord.position = Vector3(0,2.33,-.075)
		var iron := StandardMaterial3D.new()
		iron.albedo_color = Color("514041")
		cord.material_override = iron
		add_child(cord)

	func raise_plate(avoid: bool) -> void:
		if fall:
			fall.kill()
		face.rotation = Vector3.ZERO
		live = true
		health = 1.
		safe = avoid
		collision_layer = 2
		show()
		for i in materials.size():
			var tint: Color = [Color("36232a"),SAFE if safe else RED,WHITE,SAFE if safe else RED,WHITE if safe else GOLD][i]
			materials[i].albedo_color = tint
			materials[i].emission = tint
			materials[i].emission_energy_multiplier = .43

	func is_sidearm_head_hit(shape: int) -> bool:
		bull = shape==0
		return false

	func take_damage(_amount: float) -> void:
		if not live:
			return
		live = false
		collision_layer = 0
		fall = create_tween()
		fall.tween_property(face,"rotation:x",-PI*.5,.17)
		fall.tween_callback(hide)
		gallery.score(self)

func _ready() -> void:
	add_child(frame)
	for i in LAYOUT.size():
		var plate := Plate.new()
		plate.gallery = self
		add_child(plate)
		plates.append(plate)
	deactivate()

func reset() -> void:
	points = 0
	centers = 0
	hits = 0
	chain = 0
	longest = 0
	safety = 0
	rack = 0
	rest = 0.
	finished = false
	show()
	_load_rack()

func deactivate() -> void:
	hide()
	for plate in plates:
		plate.live = false
		plate.collision_layer = 0

func _load_rack() -> void:
	rack += 1
	left = 6
	swing = 0.
	frame.position.z = -3.35-.46*rack
	var order := range(8)
	order.shuffle()
	for i in plates.size():
		var plate := plates[i]
		var slot: Vector2 = LAYOUT[order[i]]
		plate.offset = Vector3(slot.x,slot.y,frame.position.z)
		_cable(plate,slot.y)
		plate.position = plate.offset
		plate.raise_plate(i>=6)
	Audio.spatial(self,&"seat",Vector3(0,1,-3),-8.,32.)

func trigger() -> void:
	# The ray resolves synchronously after the trigger signal. Only a hit
	# on a live scoring plate restores the chain.
	previous_chain = chain
	chain = 0

func score(plate: Plate) -> void:
	var value := -250
	if plate.safe:
		safety += 1
		chain = 0
	else:
		hits += 1
		left -= 1
		centers += int(plate.bull)
		chain = previous_chain+1
		longest = maxi(longest,chain)
		value = (150 if plate.bull else 100)*multiplier()
	points = maxi(0,points+value)
	Impact.burst(self,plate.global_position,SAFE if plate.safe else GOLD)
	Audio.spatial(self,&"hit_metal",plate.global_position,-3.,35.)
	contact.emit(value,plate.bull)
	if left==0:
		if rack==RACKS:
			finished = true
			completed.emit()
		else:
			rest = .79
			deactivate()

func multiplier() -> int:
	return 1+mini(3,floori(chain/4.))

func tick(delta: float) -> void:
	if rest>0.:
		rest = maxf(0.,rest-delta)
		if rest==0.:
			show()
			_load_rack()
		return
	swing += delta
	for i in plates.size():
		var plate := plates[i]
		if not plate.live:
			continue
		var amplitude := .13*(rack-1)
		# Separate upper and lower rails keep targets from covering one another.
		var lane := .0 if plate.offset.y<2. else PI
		var drift := sin(swing*(1.+.22*rack)+lane+plate.offset.x*.34)*amplitude
		plate.position = plate.offset+Vector3(drift,cos(swing*1.57+i)*amplitude*.23,0)
		_cable(plate,plate.position.y)

func _cable(plate: Plate, y: float) -> void:
	var height := 4.04-y-.33
	plate.cord.scale.y = height*.25
	plate.cord.position.y = .33+height*.5
