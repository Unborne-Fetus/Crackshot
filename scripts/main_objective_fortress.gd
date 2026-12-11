extends Node3D
## A single ascending campaign route. Persistent switches, not reachability
## alone, define progress: a glider landing cannot skip an earlier station.
const TITLE := "Cinder Crown Fortress"
const MAP_FRACTION := .05
const ABBEY := preload("res://scripts/crown_abbey_architecture.gd")
const FieldAudio := preload("res://scripts/field_audio.gd")
const NAMES := ["Gatehouse", "Powerworks", "Foundry", "Hoist Hall", "Signal Tower", "Archive", "Crown"]
const ACTIONS := ["Unlock the causeway", "Restore the circuit", "Vent the furnace", "Release the upper span", "Align the signal", "Authorize the Crown", "Take control of the fortress"]
const WIDTHS := [21.0,31.0,39.0,29.0,23.0,36.0,48.0]
const DEPTHS := [57.0,73.0,85.0,64.0,66.0,88.0,100.0]
const HEIGHTS := [14.0,23.0,31.0,40.0,57.0,27.0,53.0]
const SIDESTEPS := [0.0,0.0,62.0,-56.0,88.0,-72.0,0.0]
const COLORS := ["#344751","#64737a","#1e3039","#df8c43","#75ddcf","#A78367","#9ddcf0"]
const HULL := 0
const DECK := 1
const STEEL := 2
const AMBER := 3
const JADE := 4
const COPPER := 5
const GLASS := 6
var footprint := Rect2()
var entry := Vector3.ZERO
var rooms: Array[Vector3] = []
var stations: Array[Vector3] = []
var gates: Array[StaticBody3D] = []
var route_segments: Array[PackedVector3Array] = []
var lamps: Array[MeshInstance3D] = []
var progress := 0
# These three buildings require a local service circuit before their exit.
# The checkpoint is the building itself; a partial circuit resets on reload.
const CIRCUIT := {
	1: ["Connect west breaker","Connect east breaker"],
	2: ["Open intake baffle","Release pressure valve"],
	4: ["Tune the lower array","Tune the upper array"],
	5: ["Read the gate log","Read the command record"],
}
var _switches: Dictionary = {}
var _switch_lamps: Dictionary = {}
var _switch_count := 0
var _batches: Dictionary = {}
var _materials: Array[StandardMaterial3D] = []
var _solid: StaticBody3D
var _world: Node3D

static func layout(bounds: Rect2) -> Rect2:
	var edge := sqrt(bounds.get_area()*MAP_FRACTION)
	return Rect2(bounds.position+bounds.size*Vector2(.64,.47),Vector2.ONE*edge)

func setup(world: Node3D) -> void:
	if is_instance_valid(_world):
		return
	_world = world
	name = "CinderCrownFortress"
	footprint = layout(world.map_bounds())
	var side := footprint.size.x
	var entry_map := Vector2(footprint.get_center().x,footprint.end.y-8.0)
	var ground: float = world._rendered_height(entry_map)
	entry = world._world(entry_map,ground-.26)
	global_position = entry
	for i in COLORS.size():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(COLORS[i])
		m.roughness = .81 if i in [HULL,DECK,COPPER] else .43
		m.metallic = .55 if i in [HULL,STEEL] else .15
		if i in [AMBER,JADE,GLASS]:
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = .35 if i==GLASS else .75
		_materials.append(m)
	_materials.append_array(ABBEY.materials())
	_solid = StaticBody3D.new()
	_solid.name = "FortressTraversal"
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	add_child(_solid)
	var previous := Vector3.ZERO
	for i in NAMES.size():
		var z := side*(.115+float(i)*.132)
		var x: float = SIDESTEPS[i]
		var d: float = DEPTHS[i]
		# Sample across the span as well as the room. Keep the whole
		# route above natural terrain without moving the surrounding ridges.
		var y := previous.y+34.0+float(i)*4.0
		for j in range(1,25):
			var factor := float(j)/24.0
			var sample_z := lerpf(previous.z,z+d*.5,factor)
			var sample_x := lerpf(previous.x,x,factor)
			for offset in [-WIDTHS[i]*.5,0.0,WIDTHS[i]*.5]:
				var p := entry_map+Vector2(sample_x+offset,-sample_z)
				y = maxf(y,float(world.height_at(p))-entry.y+12.0)
		var at := Vector3(x,y,z)
		var front := at-Vector3.BACK*d*.5
		if i==0:
			var throat_y := 7.0
			for z_sample in range(2,37,2):
				for x_sample in [-4.,0.,4.]:
					throat_y = maxf(throat_y,(float(world.height_at(entry_map+Vector2(x_sample,-z_sample)))-entry.y+.16)*36.0/float(z_sample))
			var throat := Vector3(0,throat_y,36.0)
			_span(previous,throat,10.0,i)
			_span(throat,front,10.0,i)
		elif not is_equal_approx(previous.x,front.x):
			var lift := (front.y-previous.y)*.10
			var launch := previous+Vector3(0,lift,22)
			var catch := front-Vector3(0,lift,22)
			_span(previous,launch,8.,i)
			_span(launch,catch,8.,i)
			_span(catch,front,8.,i)
			for joint in [launch,catch]:
				_box(joint+Vector3.DOWN*1.55,Vector3(9.,1.12,7.),DECK,true)
		else:
			_span(previous,front,8.0,i)
		_room(at,i)
		rooms.append(to_global(at))
		previous = at+Vector3.BACK*d*.5
	_summit(previous)
	for x in [-1.0,1.0]:
		for j in 7:
			var p := Vector2(footprint.get_center().x+x*(side*.5-20),lerpf(footprint.position.y+15.0,footprint.end.y-15.0,float(j)/6.0))
			var base_y: float = world.height_at(p)-entry.y
			var at: Vector3 = to_local(world._world(p,entry.y+base_y))
			_box(at+Vector3.UP*27.0,Vector3(11,56,11),STEEL)
			_box(at+Vector3.UP*55.5,Vector3(14,3,14),AMBER)
	_flush()
	set_progress(progress)

func _room(at: Vector3,i: int) -> void:
	var w: float = WIDTHS[i]
	var d: float = DEPTHS[i]
	var h: float = HEIGHTS[i]
	var rim := COPPER if i in [1,2,5] else STEEL
	_box(at+Vector3.DOWN*.8,Vector3(w,1.6,d+.08),DECK,true)
	_box(at+Vector3.DOWN*8.,Vector3(w*.78,14.5,d*.91),rim)
	var subgrade: float = _world.height_at(_world._map(to_global(at)))-entry.y
	ABBEY.shell(self,at,i,w,d,h,subgrade)
	var down := maxf(0.,at.y-subgrade+1.)
	for offset in [-.28,.28]:
		var keel := at+Vector3(0,0,d*offset)
		for tier in 4:
			var tier_height := down*.25
			var section := .42-float(tier)*.077
			if tier_height>1.:
				_box(keel+Vector3.DOWN*tier_height*(float(tier)+.5),Vector3(w*section,tier_height+.12,d*section*.78),rim)
	_box(at+Vector3.UP*(h+.9),Vector3(w+1.3,1.8,d+1.3),HULL,true)
	for side in [-1.,1.]:
		_box(at+Vector3(side*w*.5,2.0,0),Vector3(.9,4.0,d),HULL,true)
		_box(at+Vector3(side*w*.5,h-4.0,0),Vector3(1.25,8.0,d),HULL,true)
		# Glazed window bays are solid; stripes and trim remain visual-only.
		_box(at+Vector3(side*w*.5,h*.5,0),Vector3(.15,h-12.,d),GLASS,true,Basis.IDENTITY,true)
		for j in 6:
			var z := d*(float(j)/5.0-.5)
			_box(at+Vector3(side*w*.5,h*.5,z),Vector3(1.9,h,2.7),rim)
			_box(at+Vector3(side*(w*.5+1.),3.4,z),Vector3(.3,.4,2.8),AMBER)
	for edge: float in [-1.,1.]:
		var face := at+Vector3.BACK*edge*d*.5
		var panel_w := (w-8.0)*.5
		for side in [-1.,1.]:
			_box(face+Vector3(side*(4.0+panel_w*.5),h*.5,0),Vector3(panel_w,h,1.6),HULL,true)
		_box(face+Vector3.UP*((h+5.)*.5),Vector3(8.,h-5.,1.6),rim,true)
		_box(face+Vector3.UP*5.4,Vector3(8.5,.24,1.9),AMBER)
		_box(face+Vector3.UP*(h+2.9),Vector3(w*.72,3,2.1),rim)
	var signpost := at+Vector3(0,6.2,-d*.5-1.2)
	_sign(signpost,"%02d  %s" % [i+1,NAMES[i].to_upper()],.025)
	# Different footprints form readable traversals instead of filler.
	match i:
		0:
			_box(at+Vector3(-5,1.6,-8),Vector3(4,3.2,12),rim,true)
			_box(at+Vector3(5,1.6,8),Vector3(4,3.2,12),rim,true)
		1,4:
			for j in 3:
				var side := -1.0 if j%2==0 else 1.0
				_box(at+Vector3(side*5,4,float(j-1)*15),Vector3(6,8,8),rim,true)
				_box(at+Vector3(side*5,8.2,float(j-1)*15),Vector3(5,.4,7),JADE)
		2,5:
			for j in 4:
				var side := -1.0 if j%2==0 else 1.0
				var z := d*(.19*float(j)-.28)
				_box(at+Vector3(side*w*.21,2.8,z),Vector3(w*.45,5.6,4.6),rim,true)
		3:
			for side in [-1.,1.]:
				_box(at+Vector3(side*9,h*.44,0),Vector3(3.6,h*.88,12.),STEEL,true)
				_box(at+Vector3(side*9,h*.87,0),Vector3(4,.4,13.),AMBER)
		6:
			for side in [-1.,1.]:
				_box(at+Vector3(side*14,h*.38,7),Vector3(5,h*.76,12),rim,true)
	if CIRCUIT.has(i):
		_switches[i] = []
		_switch_lamps[i] = []
		for j in 2:
			var side := 1.0 if j==0 else -1.0
			var site := at+Vector3(side*(w*.5-3.),1.2,-d*.5+11.+float(j)*d*.49)
			_switches[i].append(to_global(site))
			_box(site+Vector3.DOWN*.5,Vector3(1.6,1.4,1.3),COPPER,true)
			_sign(site+Vector3.UP*1.3, CIRCUIT[i][j], .0085)
			_switch_lamps[i].append(_single(site+Vector3.UP*.23,Vector3(1.35,.16,1.05),AMBER))
	var console := at+Vector3(3.1,1.15,d*.5-10.)
	stations.append(to_global(console))
	_box(console+Vector3.DOWN*.49,Vector3(2.1,1.32,1.1),STEEL,true)
	_sign(console+Vector3.UP*1.35,ACTIONS[i],.011)
	var lamp := _single(console+Vector3.UP*.19,Vector3(1.75,.28,.84),AMBER)
	lamps.append(lamp)
	var exit_at := at+Vector3(0,2.58,d*.5-.85)
	var gate := StaticBody3D.new()
	gate.name = "StageGate%d" % (i+1)
	gate.position = exit_at
	gate.collision_layer = 1
	gate.collision_mask = 0
	add_child(gate)
	_single(Vector3.ZERO,Vector3(7.96,5.16,1.0),STEEL,gate)
	_single(Vector3(0,1.63,-.52),Vector3(7.8,.24,.04),AMBER,gate)
	_shape(gate,Transform3D.IDENTITY,Vector3(7.96,5.16,1.0))
	gates.append(gate)

func _summit(at: Vector3) -> void:
	var deck := at+Vector3.BACK*24.0
	_box(deck+Vector3.DOWN*.75,Vector3(35,1.5,48.1),DECK,true)
	for side in [-1.,1.]:
		_box(deck+Vector3(side*17.5,.58,0),Vector3(.45,1.16,48.),STEEL,true)
		_box(at+Vector3(side*10.7,.58,0),Vector3(13.4,1.16,.45),STEEL,true)
	_box(deck+Vector3(0,.58,24.),Vector3(35,1.16,.45),STEEL,true)
	_box(deck+Vector3(0,1.1,22.),Vector3(4.1,2.2,2),COPPER,true)
	_box(deck+Vector3(0,2.35,22.),Vector3(3.6,.27,1.6),JADE)
	_sign(deck+Vector3(0,4.0,21.5),"CROWN OVERLOOK",.02)

func _span(from: Vector3,to: Vector3,width: float,i: int) -> void:
	route_segments.append(PackedVector3Array([to_global(from),to_global(to)]))
	var length := from.distance_to(to)
	var forward := (to-from).normalized()
	var left := Vector3.UP.cross(forward).normalized()
	var up := forward.cross(left)
	var basis := Basis(left,up,forward)
	var middle := (from+to)*.5
	_box(middle-up*.6,Vector3(width,1.2,length+.10),DECK,true,basis)
	ABBEY.arcade(self,from,to,width)
	# Rails are continuous and supports repeat only along traveled spans.
	for side in [-1.,1.]:
		_box(middle+left*side*width*.5+up*.57,Vector3(.22,1.14,length),STEEL,true,basis)
		_box(middle+left*side*(width*.5-.26)+up*.09,Vector3(.11,.055,length),AMBER,false,basis)
	for j in maxi(1,ceili(length/42.0)):
		var p := from.lerp(to,(float(j)+.5)/float(maxi(1,ceili(length/42.0))))
		var m: Vector2 = _world._map(to_global(p))
		var floor_y := float(_world.height_at(m))-entry.y-2.0
		var support := p.y-floor_y
		if support>3.0:
			_box(Vector3(p.x,(floor_y+p.y)*.5,p.z),Vector3(2.6,support,3.7),COPPER if i%2 else HULL)
	if i in [2,3,4]:
		_box(middle+up*4.8,Vector3(width+.72,.52,length),HULL,false,basis)

func _sign(at: Vector3,title: String,pixel: float) -> void:
	var label := Label3D.new()
	label.position = at
	label.rotation.y = PI
	label.text = title
	label.font_size = 50
	label.pixel_size = pixel
	label.modulate = Color("#e9c69a")
	label.no_depth_test = false
	label.visibility_range_end = 190.
	add_child(label)

func _shape(parent: CollisionObject3D,pose: Transform3D,dims: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dims
	collider.shape = shape
	collider.transform = pose
	parent.add_child(collider)

func _box(at: Vector3,dims: Vector3,mat: int,solid := false,basis := Basis.IDENTITY,window := false) -> void:
	var pose := Transform3D(basis,at)
	if window:
		var glass := _materials[mat].duplicate() as StandardMaterial3D
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(.25,.50,.57,.18)
		glass.emission_enabled = false
		var panel := _single(at,dims,mat)
		panel.material_override = glass
	else:
		if not _batches.has(mat):
			_batches[mat] = []
		_batches[mat].append(pose.scaled_local(dims))
	if solid:
		_shape(_solid,pose,dims)

func _single(at: Vector3,dims: Vector3,mat: int,parent: Node3D=null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dims
	node.mesh = mesh
	node.material_override = _materials[mat]
	node.position = at
	(parent if parent!=null else self).add_child(node)
	return node

func _flush() -> void:
	for mat: int in _batches:
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = _batches[mat].size()
		for i in multi.instance_count:
			multi.set_instance_transform(i,_batches[mat][i])
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = multi
		batch.material_override = _materials[mat]
		add_child(batch)
	_batches.clear()

func set_progress(value: int) -> void:
	progress = clampi(value,0,NAMES.size())
	_switch_count = 0
	for i: int in _switch_lamps:
		for lamp: MeshInstance3D in _switch_lamps[i]:
			lamp.material_override = _materials[JADE if i<progress else AMBER]
	for i in gates.size():
		var opened := i<progress
		gates[i].visible = not opened
		gates[i].set_deferred(&"collision_layer",0 if opened else 1)
		lamps[i].material_override = _materials[JADE if opened else AMBER]

func checkpoint() -> Vector3:
	var room := clampi(progress-1,0,rooms.size()-1)
	return rooms[room]+Vector3(0,.12,DEPTHS[room]*.5-7.0)

func target(actor: Vector3) -> Vector3:
	if progress>=stations.size():
		return entry
	if progress==0 and actor.distance_squared_to(entry)>285.0*285.0:
		return entry
	if _switches.has(progress) and _switch_count<_switches[progress].size():
		return _switches[progress][_switch_count]
	return stations[progress]

func title() -> String:
	return "%s  /  %s" % [TITLE,"SECURED" if progress>=NAMES.size() else NAMES[progress]]

func _near(at: Vector3, point: Vector3) -> bool:
	return at.distance_squared_to(point)<=4.0*4.0

func _next_switch() -> bool:
	return _switches.has(progress) and _switch_count<_switches[progress].size()

func prompt(at: Vector3) -> String:
	if _next_switch() and _near(at,_switches[progress][_switch_count]):
		return CIRCUIT[progress][_switch_count]
	for i in stations.size():
		if not _near(at,stations[i]):
			continue
		if i<progress:
			return "Station online"
		if i>progress:
			return "Restore %s first" % NAMES[progress]
		if _next_switch():
			return "Finish the local circuit first"
		return ACTIONS[i]
	return ""

# 0: no use, 1: local switch, 2: saved advancement.
func activate(at: Vector3) -> int:
	if progress>=stations.size():
		return 0
	if _next_switch():
		if not _near(at,_switches[progress][_switch_count]):
			return 0
		var lamp: MeshInstance3D = _switch_lamps[progress][_switch_count]
		lamp.material_override = _materials[JADE]
		_switch_count += 1
		var click := FieldAudio.spatial(self,&"lift_latch",lamp.global_position,-17.0,13.0)
		if click!=null:
			click.pitch_scale = 1.12
		return 1
	if not _near(at,stations[progress]):
		return 0
	var source := lamps[progress].global_position
	set_progress(progress+1)
	# Reuse the cached relay sounds rather than growing the stock PCM bank.
	var confirm := FieldAudio.spatial(self,&"lift_arrived",source,-15.0,18.0)
	if confirm!=null:
		confirm.pitch_scale = .88
	return 2
