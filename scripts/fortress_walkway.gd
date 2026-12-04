extends RefCounted
## Visual and physical perimeter decking. The terrain-backed wall panels
## remain independent: breaches never delete floors or create phantom hits.
const WIDTH := 5.2
const INSET := 1.65
const FREEBOARD := 0.77
const CLIMB_BAY_SPACING := 44.0
const CLIMB_BAY_OFFSET := 22.0
const CLIMB_BAY_HALF := 2.15
# The outer face of a destructible perimeter slab is 0.095 m out.
const CLIMB_FACE := 0.095
const CLIMB_FASCIA_THICKNESS := 0.224
const CLIMB_FASCIA_DEPTH := 2.90
const CLIMB_MARK := Color("#f2bd6f")
const ACCESS_BOTTOM := 134.0
const ACCESS_TOP := 36.0
const ACCESS_INSET := 5.75
const DECK := Color("#45505c")
const RIM := Color("#aa8360")
const LIGHT := Color("#67b6bd")
static var _material: StandardMaterial3D
static var _mesh: BoxMesh
var _body: StaticBody3D
var _transforms: Array[Transform3D] = []
var _inks: PackedColorArray = []
var _tile: Vector2
var _extent: Vector2
var _center: Vector2
var _height: float
var _half: float
var _ground: Callable
var _parts := 0

static func top(ground: Callable,p: Vector2,height: float) -> float:
	return float(ground.call(p))+height+FREEBOARD

func build(holder:Node3D,tile:Vector2,extent:Vector2,center:Vector2,half:float,height:float,ground:Callable) -> void:
	_tile=tile
	_extent=extent
	_center=center
	_ground=ground
	_height=height
	_half=half
	_body=StaticBody3D.new()
	_body.name="FortressCatwalk"
	_body.collision_layer=1
	_body.collision_mask=0
	for axis: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var tangent := Vector2.RIGHT if axis.x==0.0 else Vector2.DOWN
		var wall := center+axis*half
		var edge := wall-axis*INSET
		# Horizontal runs cover the diagonal corner junction. Trim vertical
		# runs so their floors never overlap, buzz or generate a raised lip.
		var how_far := half+WIDTH*.5-INSET if axis.x==0.0 else half-WIDTH*.5-INSET
		var span := _clip_line(edge,tangent,-how_far,how_far)
		if span.y>span.x:
			_deck_run(wall,edge,tangent,axis,span)
		_access(wall,edge,tangent,axis)
	if _transforms.is_empty():
		_body.queue_free()
		return
	holder.add_child(_body)
	if _mesh==null:
		_material=StandardMaterial3D.new()
		_material.albedo_color=Color.WHITE
		_material.vertex_color_use_as_albedo=true
		_material.roughness=0.71
		_mesh=BoxMesh.new()
		_mesh.material=_material
	var multi := MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.use_colors=true
	multi.mesh=_mesh
	multi.instance_count=_transforms.size()
	for i in _transforms.size():
		multi.set_instance_transform(i,_transforms[i])
		multi.set_instance_color(i,_inks[i])
	var view := MultiMeshInstance3D.new()
	view.name="BattlementDeckRailBatch"
	view.multimesh=multi
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(view)
	_body.set_meta(&"walkway_spans",_parts)

func _clip_line(origin:Vector2,tangent:Vector2,a:float,b:float) -> Vector2:
	var clip := Rect2(_tile,_extent)
	if tangent.x>0:
		if origin.y<clip.position.y or origin.y>=clip.end.y:
			return Vector2.ZERO
		return Vector2(maxf(a,clip.position.x-origin.x),minf(b,clip.end.x-origin.x))
	if origin.x<clip.position.x or origin.x>=clip.end.x:
		return Vector2.ZERO
	return Vector2(maxf(a,clip.position.y-origin.y),minf(b,clip.end.y-origin.y))

func _at(p:Vector2,y:float) -> Vector3:
	var q := p-_tile
	return Vector3(q.x,y,-q.y)

func _deck_run(wall:Vector2,edge:Vector2,dir:Vector2,out:Vector2,span:Vector2) -> void:
	var cuts: Array[float] = [span.x,span.y]
	for mark: float in [-_half+5.4,-8.6,8.6,ACCESS_TOP-2.6,ACCESS_TOP+2.6,_half-5.4]:
		if mark>span.x and mark<span.y:
			cuts.append(mark)
	# A few marked openings let players crest the wall without making
	# the overhanging deck or the continuous safety rails non-solid.
	var bay := floorf((span.x-CLIMB_BAY_OFFSET)/CLIMB_BAY_SPACING)*CLIMB_BAY_SPACING+CLIMB_BAY_OFFSET
	while bay-CLIMB_BAY_HALF<span.y:
		if _has_climb_bay(bay):
			for boundary: float in [bay-CLIMB_BAY_HALF,bay+CLIMB_BAY_HALF]:
				if boundary>span.x+.01 and boundary<span.y-.01:
					cuts.append(boundary)
		bay+=CLIMB_BAY_SPACING
	var mark := ceilf(span.x/22.0)*22.0
	while mark<span.y:
		if mark>span.x+0.06:
			cuts.append(mark)
		mark+=22.0
	cuts.sort()
	var shifted := Vector3(out.x,0,-out.y)
	for i in cuts.size()-1:
		var a := cuts[i]
		var b := cuts[i+1]
		if b-a<0.01:
			continue
		var ae := clampf(a,-_half,_half)
		var be := clampf(b,-_half,_half)
		var p := _at(edge+dir*a,top(_ground,wall+dir*ae,_height))
		var q := _at(edge+dir*b,top(_ground,wall+dir*be,_height))
		var mid := (a+b)*0.5
		var nearest_bay := roundf((mid-CLIMB_BAY_OFFSET)/CLIMB_BAY_SPACING)*CLIMB_BAY_SPACING+CLIMB_BAY_OFFSET
		var climb_bay := _has_climb_bay(nearest_bay) and absf(mid-nearest_bay)<CLIMB_BAY_HALF
		var gate := absf(mid)<8.6
		if climb_bay:
			# Recess the deck to the wall face here, then close the gap
			# between the wall cap and deck with a flush structural apron.
			# There is no collision exception: the usual mantle sweeps
			# reach an unobstructed standing surface behind this face.
			var trim := WIDTH*.5-INSET-CLIMB_FACE
			var surface_adjust := shifted*trim*.5
			var front := shifted*(INSET+CLIMB_FACE)
			_beam(p-surface_adjust,q-surface_adjust,WIDTH-trim,0.25,DECK,true)
			var fascia_center := front-shifted*CLIMB_FASCIA_THICKNESS*.5
			_beam(p+fascia_center,q+fascia_center,CLIMB_FASCIA_THICKNESS,CLIMB_FASCIA_DEPTH,RIM,true)
			_beam(p+front+Vector3.UP*.022,q+front+Vector3.UP*.022,.14,.034,CLIMB_MARK,false)
			_markers(p-surface_adjust,q-surface_adjust,shifted,WIDTH-trim,CLIMB_MARK)
		else:
			_beam(p,q,WIDTH,0.25,DECK,true)
			_beam(p+shifted*INSET-Vector3.UP*.20,q+shifted*INSET-Vector3.UP*.20,.51,1.55,RIM,false)
			_markers(p,q,shifted,WIDTH,Color("#e1a568") if gate else LIGHT)
			_railing(p+shifted*(WIDTH*.5-0.08),q+shifted*(WIDTH*.5-0.08),RIM)
		# Allow turns along the inner edge at vertical/horizontal joins.
		if absf(mid)<_half-5.4 and absf(mid-ACCESS_TOP)>2.6:
			_railing(p-shifted*(WIDTH*.5-0.08),q-shifted*(WIDTH*.5-0.08),RIM)
		_parts+=1
	if out.x==0.0:
		# End caps close the exposed outside edge of the two square turns.
		var edge_limit := _half+WIDTH*.5-INSET
		for sign_dir: float in [-1.0,1.0]:
			var lane := sign_dir*edge_limit
			if lane<span.x-.001 or lane>span.y+.001:
				continue
			var p := _at(edge+dir*lane,top(_ground,wall+dir*(sign_dir*_half),_height))
			_railing(p-shifted*(WIDTH*.5-.08),p+shifted*(WIDTH*.5-.08),RIM)

func _has_climb_bay(at: float) -> bool:
	return absf(at)<_half-CLIMB_BAY_HALF-5.4 and absf(at)>8.6+CLIMB_BAY_HALF \
		and absf(at-ACCESS_TOP)>CLIMB_BAY_HALF+3.2

func _access(wall:Vector2,edge:Vector2,dir:Vector2,out:Vector2) -> void:
	# Four broad, supported ramps start inside the gate wings and climb
	# parallel to the wall rather than placing their footprint in traffic.
	var access := wall-out*ACCESS_INSET
	var span := _clip_line(access,dir,ACCESS_TOP,ACCESS_BOTTOM)
	if span.y>span.x:
		var high := top(_ground,wall+dir*ACCESS_TOP,_height)
		var low := float(_ground.call(access+dir*ACCESS_BOTTOM))-.21
		var a := _at(access+dir*span.x,lerpf(high,low,inverse_lerp(ACCESS_TOP,ACCESS_BOTTOM,span.x)))
		var b := _at(access+dir*span.y,lerpf(high,low,inverse_lerp(ACCESS_TOP,ACCESS_BOTTOM,span.y)))
		var side := Vector3(out.x,0,-out.y)
		_beam(a,b,3.85,0.33,DECK,true)
		_railing(a+side*1.84,b+side*1.84,RIM)
		_railing(a-side*1.84,b-side*1.84,RIM)
		_markers(a,b,side,3.85,Color("#fbb777"))
		for j in range(1,ceili(a.distance_to(b)/10.0)):
			var percent := float(j)/float(ceili(a.distance_to(b)/10.0))
			var p := a.lerp(b,percent)
			var mp := _tile+Vector2(p.x,-p.z)
			var base := _at(mp,float(_ground.call(mp))-.1)
			if p.y>base.y+0.8:
				_post(base,p-Vector3.UP*.14,.32,RIM)
	var end := access+dir*ACCESS_TOP
	var joint := edge+dir*ACCESS_TOP
	var facing := out
	# Landing belongs to the tile owning its center. It reaches both
	# flight and deck even when the facing axis crosses a chunk seam.
	if Rect2(_tile,_extent).has_point((joint+end)*0.5):
		var y := top(_ground,wall+dir*ACCESS_TOP,_height)
		# The landing begins after the incline. Its transversal leg joins
		# beside the ramp, never above the last inclined meters.
		_beam(_at(end-dir*2.6,y),_at(end+dir*.035,y),3.85,0.28,DECK,true)
		_beam(_at(end+facing*1.58-dir*0.70,y),_at(joint-facing*1.12-dir*0.70,y),3.72,0.27,DECK,true)
		var along := Vector3(dir.x,0,-dir.y)*2.50
		_railing(_at(end+facing*1.58,y)-along,_at(joint-facing*1.48,y)-along,RIM)
		_parts+=1

func _markers(a:Vector3,b:Vector3,side:Vector3,width:float,tint:Color) -> void:
	var n := maxi(1,ceili(a.distance_to(b)/6.0))
	for j in n:
		var p := a.lerp(b,(float(j)+.5)/n)+Vector3.UP*.033
		_beam(p-side*width*.43,p+side*width*.43,.10,.035,tint,false)

func _railing(a:Vector3,b:Vector3,tint:Color) -> void:
	for y: float in [.56,1.08]:
		_beam(a+Vector3.UP*(y+.075),b+Vector3.UP*(y+.075),.115,.15,tint,true)
	var n := maxi(1,ceili(a.distance_to(b)/7.0))
	for j in n:
		var p := a.lerp(b,(float(j)+.5)/n)
		_post(p,p+Vector3.UP*1.15,.11,tint)

func _beam(a:Vector3,b:Vector3,width:float,thick:float,tint:Color,solid:bool) -> void:
	var along := (b-a).normalized()
	if along.length_squared()<.99:
		return
	var across := Vector3.UP.cross(along).normalized()
	var up := along.cross(across).normalized()
	var axes := Basis(across,up,along)
	_box((a+b)*.5-up*thick*.5,axes,Vector3(width,thick,a.distance_to(b)+.036),tint,solid)

func _post(a:Vector3,b:Vector3,width:float,tint:Color) -> void:
	var d := b-a
	if d.length_squared()<.01:
		return
	_box((a+b)*.5,Basis(Quaternion(Vector3.UP,d.normalized())),Vector3(width,d.length(),width),tint,false)

func _box(at:Vector3,basis:Basis,size:Vector3,tint:Color,solid:bool) -> void:
	_transforms.append(Transform3D(basis.scaled_local(size),at))
	_inks.append(tint)
	if solid:
		var shape := CollisionShape3D.new()
		var hull := BoxShape3D.new()
		hull.size=size
		shape.shape=hull
		shape.transform=Transform3D(basis,at)
		_body.add_child(shape)
