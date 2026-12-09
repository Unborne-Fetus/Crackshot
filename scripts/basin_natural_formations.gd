extends RefCounted
## Low-poly, authored silhouette profiles shared by the world and the
## Model Workshop. Independent of terrain and vegetation random streams.
const Scale := preload("res://scripts/workshop_display_scale.gd")
const Geology := preload("res://scripts/basin_geology.gd")
# title, form, member count, height, radius, leaning, palette.
const ROWS := [
	["Silt Hoodoos",0,3,4.4,.57,.13,"#ad876e"],
	["Prismatic Needles",1,5,3.1,.33,.24,"#9c98be"],
	["Copper Pillows",2,4,1.8,.85,.14,"#9c634a"],
	["Salt Cathedral",3,6,4.6,.39,.05,"#c5cbce"],
	["Basalt Organ Pipes",0,7,3.4,.40,.02,"#52545c"],
	["Cinder Blades",1,4,3.9,.52,.56,"#72564f"],
	["Windcut Table",4,1,2.2,1.25,.17,"#be977c"],
	["Hollow Salt Ring",3,8,1.35,.33,.06,"#b8ced0"],
	["Moonstone Erratics",2,3,2.7,1.0,.08,"#878da9"],
	["Amber Travertine Steps",4,3,2.0,.86,.05,"#bda06e"],
	["Ribbonstone Fan",1,6,2.9,.24,.71,"#9b7072"],
	["Brine Chimney Stack",0,4,3.8,.46,.10,"#69959a"],
	["Petrified Root Crown",3,7,2.2,.40,.31,"#806d58"],
	["Obsidian Shard Cluster",1,3,4.8,.58,.32,"#414852"],
	["Fossil Coral Mound",2,7,1.55,.49,.19,"#b29b91"],
	["Broken Mesa",4,2,3.4,1.20,.08,"#9f7864"],
	["Twin Drift Arches",5,2,2.8,.55,.09,"#af8e75"],
	["Needle Gate",5,1,4.2,.47,.17,"#797b94"],
	["Glacial Spines",1,5,2.45,.42,.41,"#9dbbc9"],
]
# Local deposits contrast with the approved base minerals; untouched
# formations retain the original seam color and every existing mesh face.
const MINERAL_SEAMS := {
	2: Color("#2f715b"), # Copper pillows: oxidized green.
	3: Color("#527e89"), # Salt cathedral: cool brine at the seams.
	5: Color("#a34924"), # Cinder blades: iron-rich rust.
}
static var _cache: Dictionary = {}
static var _collision_cache: Dictionary[int,ConcavePolygonShape3D] = {}
static var _paint: StandardMaterial3D
static var _world_finish: ShaderMaterial

## Keep the workshop specimens on their original neutral lighting material.
static func world_finish() -> ShaderMaterial:
	if _world_finish==null:
		_world_finish=ShaderMaterial.new()
		_world_finish.shader=preload("res://shaders/basin_formation.gdshader")
		_world_finish.set_shader_parameter(&"fractured_scan",Geology.BASALT_SCAN)
	return _world_finish

static func _material() -> StandardMaterial3D:
	if _paint==null:
		_paint=StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo=true
		_paint.cull_mode=BaseMaterial3D.CULL_DISABLED
		_paint.roughness=.87
	return _paint

static func mesh(kind: int) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var row: Array=ROWS[kind]
	var form: int=row[1]
	var count: int=row[2]
	var height: float=row[3]
	var radius: float=row[4]
	var lean: float=row[5]
	var color:=Color(row[6])
	var seam_color: Color = MINERAL_SEAMS.get(kind,Color("#443e51"))
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_material(_material())
	var rng:=RandomNumberGenerator.new()
	rng.seed=16207+kind*9187
	if form==5:
		for i in count:
			var arch:=Geology.arch(height*1.1,height,radius*2.0,0.,0.,int(rng.randi()),color)
			var arrays:=arch.surface_get_arrays(0)
			var v: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var c: PackedColorArray=arrays[Mesh.ARRAY_COLOR]
			for j in v.size():
				s.set_color(c[j])
				s.add_vertex(v[j]+Vector3(0,0,float(i)*radius*2.6))
	else:
		for i in count:
			var angle:=TAU*float(i)/maxi(1,count)
			var outward:=Vector3(cos(angle),0,sin(angle))
			var root:=outward*radius*(1.8 if form==3 else 1.15) if count>1 else Vector3.ZERO
			var h:=height*(1.0 if i==0 else rng.randf_range(.48,.92))
			if form==4:
				root=Vector3(float(i)*radius*1.25,0,0)
				h=height*(1.0-.20*float(i))
			var r:=radius*rng.randf_range(.78,1.11)
			var widths: Array[float]
			var levels: Array[float]
			match form:
				0:
					widths=[1.14,.85,.76,1.06,.72,.18]
					levels=[0.,.16,.58,.73,.94,1.]
				1:
					widths=[1.0,.92,.82,.63,.025]
					levels=[0.,.23,.65,.84,1.]
				2:
					widths=[.84,1.16,1.08,.71,.12]
					levels=[0.,.16,.46,.81,1.]
				3:
					widths=[1.18,.88,.66,.76,.37,.08]
					levels=[0.,.18,.51,.65,.92,1.]
				_:
					widths=[1.07,.95,1.13,1.22,.96,.73]
					levels=[0.,.19,.37,.70,.90,1.]
			var sides:=5 if form==1 else 7
			var rings: Array[PackedVector3Array]=[]
			var pigments: Array[PackedColorArray]=[]
			for k in levels.size():
				var t: float=levels[k]
				var center:=root+Vector3.UP*h*t+outward*h*lean*t*t
				var points:=PackedVector3Array()
				var tones := PackedColorArray()
				for n in sides:
					var a:=TAU*float(n)/sides+angle+.08*sin(float(k)*1.7)
					var width:=r*widths[k]*rng.randf_range(.86,1.13)
					var point := center+Vector3(cos(a)*width,0,sin(a)*width)
					points.append(point)
					tones.append(_strata_color(color,seam_color,point-root,t,r,angle))
				rings.append(points)
				pigments.append(tones)
			for k in rings.size()-1:
				var lo:=rings[k]
				var hi:=rings[k+1]
				var low_color := pigments[k]
				var high_color := pigments[k+1]
				for n in sides:
					var nxt:=(n+1)%sides
					_tri(s,[lo[n],hi[n],lo[nxt]],[low_color[n],high_color[n],low_color[nxt]])
					_tri(s,[lo[nxt],hi[n],hi[nxt]],[low_color[nxt],high_color[n],high_color[nxt]])
			var top:=rings[-1]
			var center_top:=Vector3.ZERO
			for v in top:
				center_top+=v
			center_top/=float(sides)
			var cap_color := _strata_color(color,seam_color,center_top-root,1.,r,angle)
			for n in sides:
				var nxt := (n+1)%sides
				_tri(s,[top[n],center_top,top[nxt]],[pigments[-1][n],cap_color,pigments[-1][nxt]])
	s.generate_normals()
	var result:=s.commit()
	_cache[kind]=result
	return result

# Sample the same pigment on both sides of every shared mesh edge.
# An oblique mineral seam and a softer weathering gradient avoid the
# former triangle-shaped highlights without changing the rock geometry.
static func _strata_color(base: Color,seam_color: Color,q: Vector3,t: float,radius: float,angle: float) -> Color:
	var az := Vector2(q.x,q.z)/maxf(radius,.01)
	var band := t+az.x*.18-az.y*.11+.052*sin(az.y*2.6+angle)
	var seam := 1.-smoothstep(.035,.155,absf(band-(.47+.058*sin(angle))))
	var leach := smoothstep(.2,.88,t)*(.33+.43*smoothstep(-.8,.8,az.x+az.y*.44))
	var grain := .5+.5*sin(az.x*5.1+az.y*4.7+t*4.0+angle)
	return base.lerp(seam_color,seam*.47).lerp(base.lightened(.22),leach).lerp(base.darkened(.15),grain*.20)

static func _tri(s: SurfaceTool,points: Array,tones: Array) -> void:
	for i in 3:
		s.set_color(tones[i])
		s.add_vertex(points[i])

## Streamed instances for a formation type all use the same immutable
## local-space faces. Keep at most one baked shape for each authored row;
## individual tiles still own and release their body and transform.
static func collision_shape(kind: int) -> ConcavePolygonShape3D:
	var fitted: ConcavePolygonShape3D = _collision_cache.get(kind)
	if fitted==null:
		fitted = ConcavePolygonShape3D.new()
		fitted.backface_collision=true
		fitted.set_faces(mesh(kind).get_faces())
		_collision_cache[kind]=fitted
	return fitted

static func display_mesh(kind: int) -> ArrayMesh:
	var original:=mesh(kind)
	var bounds:=original.get_aabb()
	var center:=bounds.get_center()
	var origin:=Vector3(center.x,bounds.position.y,center.z)
	var ratio:=Scale.ratio(bounds)
	var arrays:=original.surface_get_arrays(0)
	var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i]=(points[i]-origin)*ratio
	arrays[Mesh.ARRAY_VERTEX]=points
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,_material())
	result.set_meta(&"authored_size",bounds.size)
	result.set_meta(&"source_visual_size",bounds.size*ratio)
	return result
