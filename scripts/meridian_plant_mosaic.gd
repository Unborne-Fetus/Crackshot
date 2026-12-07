extends RefCounted
## Dense dry-soil meadows on the Meridian hillsides, instead of
## multiplying the world-wide scatter budget. Plant art is original low-poly
## closed leaf geometry, sharing the Basin's ground-cover material and wind.
const LABELS := [&"CopperNeedles",&"VesperFans",&"ChalksporeWands",&"SilverwakeLeaves",&"MulberryCrowns"]
const PROVINCE_CENTER := Vector2(302.,5049.)
const PATCH := Rect2(Vector2(232.,4979.),Vector2(140.,140.))
# The archived barren-ground report was recorded at (310.56,5212.20),
# outside the original meadow. A separate lobe leaves the original intact.
const SOUTH_CENTER := Vector2(311.,5212.)
const SOUTH_PATCH := Rect2(Vector2(251.,5152.),Vector2(120.,120.))
# Fill the previously unplanted west shoulder beyond the station foundations.
# Keep the original east and south fields and their exact draw order intact.
const WEST_PATCH := Rect2(Vector2(-373.,4902.),Vector2(203.,450.))
const WEST_STEP := 3.1
const WEST_TILE_CAP := 440
const STEP := 2.35
const SOUTH_STEP := 1.50
const TILE_CAP := 920
const WIDTH := [1.36,1.22,1.08,1.30,1.41]
const RISE := [.76,.57,.73,.47,.39]
const STEM := [Color("#855642"),Color("#654257"),Color("#78644e"),Color("#456269"),Color("#6c444c")]
const TIP := [Color("#c79371"),Color("#b06a9c"),Color("#d1ba8d"),Color("#87a9a8"),Color("#a86278")]
const BLOOM := [Color("#d5a25d"),Color("#f6a7b2"),Color("#e9d4aa"),Color("#a9ccc6"),Color("#dc8c8d")]

static func contains(p: Vector2) -> bool:
	return PATCH.has_point(p) or SOUTH_PATCH.has_point(p) or WEST_PATCH.has_point(p)

static func intersects(tile: Rect2) -> bool:
	return PATCH.intersects(tile) or SOUTH_PATCH.intersects(tile) or WEST_PATCH.intersects(tile)

static func coverage(p: Vector2) -> float:
	if WEST_PATCH.has_point(p):
		# Three staggered colonies cross the long shoulder without a uniform ring.
		var north := p-Vector2(-256.,5011.)
		var center := p-Vector2(-283.,5118.)
		var south := p-Vector2(-241.,5249.)
		var upper := (Vector2(north.x-.24*north.y,north.y)/Vector2(73.,91.)).length()
		var middle := (Vector2(center.x+.11*center.y,center.y)/Vector2(53.,88.)).length()
		var lower := (Vector2(south.x+.19*south.y,south.y)/Vector2(72.,89.)).length()
		var fringe := .075*sin(p.x*.17+p.y*.19)+.047*cos(p.y*.31-p.x*.12)
		return 1.-smoothstep(.70,1.04,minf(upper,minf(middle,lower))+fringe)
	if SOUTH_PATCH.has_point(p):
		var v := p-SOUTH_CENTER
		var lobe := (Vector2(v.x+.18*v.y,v.y)/Vector2(51.,53.)).length()
		var wing := ((v-Vector2(23.,-19.))/Vector2(31.,27.)).length()
		var ripple := .075*sin(v.x*.24+v.y*.19)+.04*cos(v.y*.29)
		return 1.-smoothstep(.74,1.02,minf(lobe,wing)+ripple)
	if not PATCH.has_point(p):
		return 0.0
	var q := p-PROVINCE_CENTER
	# Tilting two lobes gives the margin a sprawling field edge rather than
	# one perfect ellipse. The low-amplitude wobble carves small openings.
	var first := (Vector2(q.x-.25*q.y,q.y)/Vector2(58.,67.)).length()
	var second := ((q-Vector2(-30.,22.))/Vector2(37.,29.)).length()
	var weave := .09*sin(q.x*.26+q.y*.13)+.05*cos(q.y*.33-q.x*.19)
	return 1.-smoothstep(.77,1.02,minf(first,second)+weave)

static func sample(tile: Rect2, clear: Callable, height_at: Callable, waterline: float) -> Array:
	var out: Array = [[],[],[],[],[]]
	# Fill the original meadow first, then use only the remaining budget
	# for the denser southern field. Both use globally aligned grids.
	var kept := _sample_region(out,tile,PATCH,STEP,TILE_CAP,clear,height_at,waterline,false)
	kept+=_sample_region(out,tile,SOUTH_PATCH,SOUTH_STEP,TILE_CAP-kept,clear,height_at,waterline,true)
	_sample_region(out,tile,WEST_PATCH,WEST_STEP,mini(TILE_CAP-kept,WEST_TILE_CAP),clear,height_at,waterline,false)
	for batch: Array in out:
		batch.sort_custom(func(a: Array,b: Array) -> bool: return a[0]<b[0])
	return out

static func _sample_region(out: Array,tile: Rect2,region: Rect2,step: float,budget: int,clear: Callable,height_at: Callable,waterline: float,south: bool) -> int:
	var bounds := region.intersection(tile)
	if bounds.get_area()<=0.0 or budget<=0:
		return 0
	var begin := Vector2i(floor(bounds.position/step))
	var end := Vector2i(ceil(bounds.end/step))
	var kept := 0
	for j: int in range(begin.y,end.y):
		for i: int in range(begin.x,end.x):
			var cell := Vector2i(i,j)
			var seed := hash(cell)
			var nudge := Vector2(_fraction(seed,19),_fraction(seed,41))*.78+Vector2.ONE*.11
			var p := (Vector2(cell)+nudge)*step
			if not bounds.has_point(p):
				continue
			var strength := coverage(p)
			if strength<.12 or _fraction(seed,58)>.86*strength+.12 or not clear.call(p,9.5):
				continue
			var h: float = height_at.call(p)
			if h<waterline+1.08:
				continue
			var dx: float = height_at.call(p+Vector2(.7,0))-h
			var dy: float = height_at.call(p+Vector2(0,.7))-h
			if maxf(absf(dx),absf(dy))>.57:
				continue
			var slope := Vector3(-dx,.7,dy).normalized()
			# Sheltered fans and crowns form colonies distinct from the taller
			# wands in open wind; all five still occur in the first 35 metres.
			var band := .30*sin(p.x*.069+p.y*.093)+.20*sin(p.x*.163-p.y*.11)
			var kind := posmod(floori((_fraction(seed,84)+.38*band+.10)*5.),5)
			var width: float = WIDTH[kind]*lerpf(.71,1.31,_fraction(seed,112))
			var rise: float = RISE[kind]*lerpf(.60,1.43,_fraction(seed,154))
			# Slightly narrower southern plants retain distinct silhouettes
			# in the closer grid, rather than overlapping large leaf fans.
			if south:
				width *= .84
			var wind := Basis(Vector3.UP,_fraction(seed,191)*TAU)
			var grounded := Basis(Quaternion(Vector3.UP,slope))*wind
			var local := p-tile.position
			var pose := Transform3D(grounded.scaled_local(Vector3(width,rise,width)),Vector3(local.x,h-.025,-local.y))
			var pigment := Color.WHITE.lerp(Color("#cec2b9"),_fraction(seed,224)*.48)
			# Shuffle before quality prefix-culling so lower density reaches
			# all parts of the same patch instead of stripping its far side.
			out[kind].append([_fraction(seed,312),pose,pigment])
			kept+=1
			if kept>=budget:
				break
		if kept>=budget:
			break
	return kept

static func _fraction(seed: int,salt: int) -> float:
	return float((hash(Vector2i(seed,salt))>>5)&0xffff)/65535.0

static func make(kind: int,material: Material) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		0: # Copper needles: tussocks with split amber tips.
			for i in 7:
				var ray := _ray(i,7,.15)
				_fold(tool,kind,ray*.08,ray*(.32+.063*i)+Vector3.UP*(.63+.056*i),.056+.011*(i%2),.062,false)
		1: # Vesper fans: asymmetrical violet, forked, wide sails.
			for i in 4:
				var ray := _ray(i,4,.40)
				_fold(tool,kind,ray*.06,ray*.64+Vector3.UP*(.56+.10*(i%3)),.21,.11,true)
		2: # Chalkspore wands: seed stalks with exposed angular cream pods.
			for i in 3:
				var ray := _ray(i,3,.54)
				var stalk := Vector3.UP*(.63+.13*i)+ray*.34
				_fold(tool,kind,ray*.05,stalk,.035,.045,false)
				_seed(tool,kind,stalk,.12,.17)
			var side := _ray(3,5,.4)
			_fold(tool,kind,Vector3.ZERO,side*.59+Vector3.UP*.36,.11,.063,false)
		3: # Silverwake leaves: narrow silver central veins and waxy teal shelves.
			for i in 5:
				var ray := _ray(i,5,.02)
				_fold(tool,kind,ray*.044,ray*(.60+.04*i)+Vector3.UP*(.42+.085*(i%3)),.12,.15,false)
		_: # Mulberry crowns: ground-hugging star with a rust-pink bloom.
			for i in 5:
				var ray := _ray(i,5,.58)
				_fold(tool,kind,ray*.08,ray*.69+Vector3.UP*(.32+.08*(i%3)),.12,.15,false)
			_seed(tool,kind,Vector3.UP*.41,.18,.20)
	tool.generate_normals()
	tool.set_material(material)
	return tool.commit()

static func _ray(i: int,sides: int,yaw: float) -> Vector3:
	var angle := TAU*i/sides+yaw
	return Vector3(cos(angle),0,sin(angle))

static func _fold(tool: SurfaceTool,kind: int,root: Vector3,tip: Vector3,width: float,ridge: float,fork: bool) -> void:
	var along := (tip-root).normalized()
	var cross := along.cross(Vector3.UP).normalized()*width
	var mid := root.lerp(tip,.58)
	var seam := mid+Vector3.UP*ridge
	# Close the same perimeter with a shallow underside. The upper
	# silhouettes, branching positions and wind-compatible material stay intact.
	var underside := mid-Vector3.UP*maxf(.012,ridge*.24)
	var shade: Color = STEM[kind].darkened(.12)
	# Match the Basin leaf shader's reserved UV range on both closed faces.
	# Seed pods keep the untextured sentinel rather than acquiring leaf veins.
	var root_uv := _leaf_uv(.5,0.0)
	var left_uv := _leaf_uv(0.0,.58)
	var right_uv := _leaf_uv(1.0,.58)
	var seam_uv := _leaf_uv(.5,.58)
	var tip_uv := _leaf_uv(.5,1.0)
	_triangle(tool,root,underside,mid-cross,STEM[kind],shade,TIP[kind],root_uv,seam_uv,left_uv)
	_triangle(tool,root,mid+cross,underside,STEM[kind],TIP[kind],shade,root_uv,right_uv,seam_uv)
	_triangle(tool,root,mid-cross,seam,STEM[kind],TIP[kind],TIP[kind].lightened(.15),root_uv,left_uv,seam_uv)
	_triangle(tool,root,seam,mid+cross,STEM[kind],TIP[kind],STEM[kind].lerp(TIP[kind],.53),root_uv,seam_uv,right_uv)
	if fork:
		var notch := mid.lerp(tip,.63)+Vector3.UP*.025
		var notch_uv := _leaf_uv(.5,lerpf(.58,1.0,.63))
		var tip_left_uv := _leaf_uv(.16,1.0)
		var tip_right_uv := _leaf_uv(.84,1.0)
		_triangle(tool,seam,mid-cross,tip-cross*.55,TIP[kind],TIP[kind],BLOOM[kind],seam_uv,left_uv,tip_left_uv)
		_triangle(tool,seam,tip-cross*.55,notch,TIP[kind],BLOOM[kind],TIP[kind],seam_uv,tip_left_uv,notch_uv)
		_triangle(tool,seam,notch,tip+cross*.52,TIP[kind],TIP[kind],BLOOM[kind],seam_uv,notch_uv,tip_right_uv)
		_triangle(tool,seam,tip+cross*.52,mid+cross,TIP[kind],BLOOM[kind],TIP[kind],seam_uv,tip_right_uv,right_uv)
		_triangle(tool,underside,tip-cross*.55,mid-cross,shade,BLOOM[kind],TIP[kind],seam_uv,tip_left_uv,left_uv)
		_triangle(tool,underside,notch,tip-cross*.55,shade,TIP[kind],BLOOM[kind],seam_uv,notch_uv,tip_left_uv)
		_triangle(tool,underside,tip+cross*.52,notch,shade,BLOOM[kind],TIP[kind],seam_uv,tip_right_uv,notch_uv)
		_triangle(tool,underside,mid+cross,tip+cross*.52,shade,TIP[kind],BLOOM[kind],seam_uv,right_uv,tip_right_uv)
	else:
		_triangle(tool,seam,mid-cross,tip,TIP[kind],TIP[kind],BLOOM[kind],seam_uv,left_uv,tip_uv)
		_triangle(tool,seam,tip,mid+cross,TIP[kind],BLOOM[kind],TIP[kind],seam_uv,tip_uv,right_uv)
		_triangle(tool,underside,tip,mid-cross,shade,BLOOM[kind],TIP[kind],seam_uv,tip_uv,left_uv)
		_triangle(tool,underside,mid+cross,tip,shade,TIP[kind],BLOOM[kind],seam_uv,right_uv,tip_uv)

static func _seed(tool: SurfaceTool,kind: int,base: Vector3,radius: float,height: float) -> void:
	var top := base+Vector3.UP*height
	for i in 4:
		var a := base+_ray(i,4,.35)*radius
		var b := base+_ray(i+1,4,.35)*radius
		_triangle(tool,base-Vector3.UP*height*.48,a,b,STEM[kind],TIP[kind],TIP[kind])
		_triangle(tool,a,top,b,TIP[kind],BLOOM[kind],TIP[kind])

static func _leaf_uv(across: float,along: float) -> Vector2:
	return Vector2(-3.0-across,along)

static func _triangle(tool: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,x: Color,y: Color,z: Color,
		uva: Vector2=Vector2(-2,-2),uvb: Vector2=Vector2(-2,-2),uvc: Vector2=Vector2(-2,-2)) -> void:
	for i in 3:
		var pigment: Color = [x,y,z][i]
		tool.set_color(pigment.srgb_to_linear())
		tool.set_uv([uva,uvb,uvc][i])
		tool.add_vertex([a,b,c][i])
