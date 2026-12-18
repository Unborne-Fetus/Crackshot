extends RefCounted
## Small split-stone groupings are visual only: no physics nodes, extra
## placements on roads, or work on the authored fortress footprint.
const STONE := preload("res://shaders/wilderness_scree.gdshader")
const PALETTE := [Color("#61574c"),Color("#626179"),Color("#52646b"),
	Color("#675b58"),Color("#6a5146"),Color("#515a6d")]
# Basin shale, violet slate, brine cobbles, rust-red shelves,
# obsidian blades and moonstone erratics use distinct silhouette profiles.
const SHAPES := [
	Vector4(.55,.89,.54,.18),Vector4(.83,.61,.42,.31),
	Vector4(.52,1.05,.78,.09),Vector4(.62,.95,.78,.30),
	Vector4(.78,.67,.33,.39),Vector4(.59,1.09,.62,.07),
]
const SIDES := 9
const MAX_SITES := 12
const MAX_TRIANGLES := MAX_SITES * 3 * (SIDES * 5)
static var _material: ShaderMaterial

static func material(source: Texture2D) -> ShaderMaterial:
	if _material==null:
		_material=ShaderMaterial.new()
		_material.shader=STONE
		_material.set_shader_parameter(&"split_stone",source)
	return _material

static func make(entries: Array[Dictionary], rng: RandomNumberGenerator) -> ArrayMesh:
	if entries.is_empty():
		return null
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in entries:
		var ground: Vector3=e.at
		var axis: Vector3=e.up
		var kind: int=e.kind
		var scale: float=e.scale
		var plant_grit := (PALETTE[kind] as Color).srgb_to_linear()
		var yaw := rng.randf_range(-PI,PI)
		_shard(surface,ground,axis,scale,yaw,plant_grit,kind,rng)
		for i in 2:
			var angle := yaw+float(i)*2.41+.85
			var v := Vector3(cos(angle),0.0,sin(angle))
			var reach := scale*(.60+.28*i)
			var at := ground+v*reach
			at.y -= axis.dot(v)*reach/maxf(.50,axis.y)
			_shard(surface,at,axis,scale*(.47-.14*i),angle,
				plant_grit.lerp(Color("#a18672").srgb_to_linear(),.14+.11*i),kind,rng)
	surface.generate_normals()
	return surface.commit()

static func _shard(s:SurfaceTool,origin:Vector3,up:Vector3,r:float,heading:float,c:Color,kind:int,rng: RandomNumberGenerator) -> void:
	var rows: Array[PackedVector3Array] = []
	var bedding := Basis(Quaternion(Vector3.UP,up))
	var profile: Vector4=SHAPES[kind]
	var height := r*profile.x*rng.randf_range(.77,1.17)
	var slant := Vector3(cos(heading+.61),0.,sin(heading+.61))*profile.w*r
	var turnout := profile.y*rng.randf_range(.72,1.06)
	var edge := PackedFloat32Array()
	for j in SIDES:
		edge.append(rng.randf_range(.78,1.23))
	for i in 3:
		var strip := PackedVector3Array()
		var step := float(i)*.5
		var rad := r*float([.94,1.0,profile.z][i])
		for j in SIDES:
			var angle := heading + j*TAU/SIDES
			var ring := Vector3(cos(angle)*rad,0.,sin(angle)*rad*turnout)*edge[j]
			ring.y = -r*.15 if i==0 else height*step+cos(angle-heading*.65)*height*.23+sin(j*2.98+i*.67)*height*.063
			strip.append(origin+bedding*(ring+slant*step))
		rows.append(strip)
	for i in 2:
		for j in SIDES:
			var k := (j+1)%SIDES
			var f := float(i)*.5
			var g := f+.5
			var base := c.darkened(.16 if i==0 else .02)
			var shade := c.lightened(.06+.075*float(j%3))
			_tri(s,rows[i][j],rows[i][k],rows[i+1][j],base,base,shade,f,f,g)
			_tri(s,rows[i][k],rows[i+1][k],rows[i+1][j],base,shade,shade,f,g,g)
	var crest := origin+bedding*(slant+Vector3.UP*height*1.04)
	for j in SIDES:
		_tri(s,rows[2][j],rows[2][(j+1)%SIDES],crest,c,c,c.lightened(.14),1.0,1.0,1.0)

static func _tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color,u:float,v:float,w:float) -> void:
	s.set_smooth_group(4294967295)
	s.set_uv(Vector2(0,u))
	s.set_color(ca)
	s.add_vertex(a)
	s.set_uv(Vector2(0,v))
	s.set_color(cb)
	s.add_vertex(b)
	s.set_uv(Vector2(0,w))
	s.set_color(cc)
	s.add_vertex(c)
