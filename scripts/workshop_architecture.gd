extends RefCounted

const ShipIdentity := preload("res://scripts/ship_identity.gd")
## Original architectural scale models for the Museum's infrastructure wing.
## Shared mesh for distant and inspection views: no simulation or collision.
const Scale := preload("res://scripts/workshop_display_scale.gd")
const NAMES := [
	"Survey Obelisk","Waystation Shelter","Switchback Stair","Aqueduct Span","Water Cistern",
	"Observatory Dome","Windcatcher Tower","Terraced Garden","Floodgate Frame","Relay Beacon",
	"Covered Footbridge","Mountain Lift Cabin","Railway Canopy","Signal Gantry","Market Arcade",
	"Weather Station","Ore Sorting Hall","Foundry Vent Stack","Solar Canopy","Circular Plaza",
	"Seismic Pylon","Navigation Lighthouse","Drainage Culvert","Reservoir Intake","Service Hangar",
	"Transit Concourse","Suspended Walkway","Cliffside Lookout","Archive Rotunda",ShipIdentity.NAME + " Monument"
]
const STONE := Color("#a69b85")
const METAL := Color("#627a85")
const BRASS := Color("#bb9259")
const DARK := Color("#344b55")
const GLASS := Color("#7fb6c0")
const TRIM := Color("#d4c8af")
static var _meshes: Dictionary = {}
static var _material: StandardMaterial3D

static func _paint() -> StandardMaterial3D:
	if _material==null:
		_material=StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo=true
		_material.roughness=.72
		_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	return _material

static func _tri(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	for point: Vector3 in [a,b,c]:
		s.set_color(color)
		s.add_vertex(point)

static func _box(s: SurfaceTool,at: Vector3,dimensions: Vector3,color: Color,orientation:=Basis.IDENTITY) -> void:
	var h:=dimensions*.5
	var vertices:=PackedVector3Array()
	for p: Vector3 in [Vector3(-1,-1,-1),Vector3(1,-1,-1),Vector3(1,1,-1),Vector3(-1,1,-1),Vector3(-1,-1,1),Vector3(1,-1,1),Vector3(1,1,1),Vector3(-1,1,1)]:
		vertices.append(at+orientation*(p*h))
	var faces: Array = [[0,1,2,3],[5,4,7,6],[4,0,3,7],[1,5,6,2],[3,2,6,7],[4,5,1,0]]
	for i in faces.size():
		var f: Array=faces[i]
		var tint:=color.lightened(.08) if i==4 else color.darkened(.09) if i==5 else color
		_tri(s,vertices[f[0]],vertices[f[1]],vertices[f[2]],tint)
		_tri(s,vertices[f[0]],vertices[f[2]],vertices[f[3]],tint)

static func _beam(s: SurfaceTool,a: Vector3,b: Vector3,width: float,color: Color) -> void:
	var axis:=b-a
	if axis.length_squared()<.00001:
		return
	_box(s,(a+b)*.5,Vector3(width,axis.length(),width),color,Basis(Quaternion(Vector3.UP,axis.normalized())))

static func _round(s: SurfaceTool,at: Vector3,bottom: float,top: float,height: float,color: Color,sides:=12) -> void:
	for i in sides:
		var a:=TAU*float(i)/sides
		var b:=TAU*float(i+1)/sides
		var u:=Vector3(cos(a),0,sin(a))
		var v:=Vector3(cos(b),0,sin(b))
		var p:=at+u*bottom
		var q:=at+v*bottom
		var r:=at+Vector3.UP*height+u*top
		var t:=at+Vector3.UP*height+v*top
		var tint:=color.lerp(TRIM,.07*float(i%3))
		_tri(s,p,r,q,tint)
		_tri(s,q,r,t,tint)
		_tri(s,at,p,q,color.darkened(.13))
		_tri(s,at+Vector3.UP*height,t,r,color.lightened(.08))

static func _foundation(s: SurfaceTool,w: float,d: float) -> void:
	_box(s,Vector3(0,.09,0),Vector3(w,.18,d),STONE)
	_box(s,Vector3(0,.20,0),Vector3(w*.94,.08,d*.94),DARK)

static func _post(s: SurfaceTool,x: float,z: float,h: float,width:=.15) -> void:
	_box(s,Vector3(x,.24+h*.5,z),Vector3(width,h,width),METAL)
	_box(s,Vector3(x,.29,z),Vector3(width*1.5,.10,width*1.5),STONE)

static func _rail(s: SurfaceTool,a: Vector3,b: Vector3) -> void:
	_beam(s,a,b,.055,BRASS)
	for i in 3:
		var p:=a.lerp(b,float(i)*.5)
		_beam(s,p,p-Vector3.UP*.34,.045,METAL)

static func mesh(kind: int) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_material(_paint())
	match kind:
		0: # Faceted stone survey marker, brass instrument band.
			_foundation(s,1.5,1.5)
			_round(s,Vector3.UP*.24,.40,.27,1.8,STONE,6)
			_round(s,Vector3.UP*2.04,.28,.09,.46,BRASS,6)
			_round(s,Vector3.UP*1.69,.29,.29,.09,METAL,6)
		1: # Open-sided travelers' shelter, pitched roof and benches.
			_foundation(s,2.8,1.8)
			for x: float in [-1.12,1.12]:
				for z: float in [-.64,.64]:
					_post(s,x,z,1.65)
				_box(s,Vector3(x,.62,0),Vector3(.30,.10,1.10),BRASS)
			for side: float in [-1.,1.]:
				_box(s,Vector3(0,2.12,side*.45),Vector3(2.9,.12,1.08),METAL,Basis(Vector3.RIGHT,side*.38))
		2: # Two opposing flights of terraced stairs.
			_foundation(s,2.9,2.1)
			for i in 6:
				var h:=.15+.19*i
				_box(s,Vector3(-.66,.24+h*.5,-.83+.30*i),Vector3(1.05,h,.32),STONE)
				_box(s,Vector3(.66,.24+(h+1.14)*.5,.83-.30*i),Vector3(1.05,h+1.14,.32),STONE)
			_box(s,Vector3(0,1.48,1.02),Vector3(2.35,.16,.40),TRIM)
			_rail(s,Vector3(-1.25,.71,-.83),Vector3(-1.25,1.86,.67))
		3: # Three stone arches supporting a water channel.
			_foundation(s,3.7,1.0)
			for i in 4:
				_box(s,Vector3(-1.5+float(i),.80,0),Vector3(.25,1.12,.73),STONE)
			for i in 3:
				for j in 7:
					var a:=PI*float(j)/7.
					var b:=PI*float(j+1)/7.
					_beam(s,Vector3(-1.+i+cos(a)*.50,1.36+sin(a)*.50,0),Vector3(-1.+i+cos(b)*.50,1.36+sin(b)*.50,0),.19,TRIM)
			_box(s,Vector3(0,2.01,0),Vector3(3.6,.20,.80),METAL)
			for z: float in [-.35,.35]:
				_box(s,Vector3(0,2.20,z),Vector3(3.6,.19,.10),STONE)
		4: # Raised cylindrical water tank with support frame.
			_foundation(s,2.2,2.2)
			for i in 4:
				var a:=TAU*i/4.+PI*.25
				var p:=Vector3(cos(a)*.76,0,sin(a)*.76)
				_post(s,p.x,p.z,1.18,.19)
				_beam(s,p+Vector3.UP*.35,-p+Vector3.UP*1.4,.07,METAL)
			_round(s,Vector3.UP*1.42,.94,.94,.88,METAL)
			_round(s,Vector3.UP*2.30,.94,.45,.24,TRIM)
			_round(s,Vector3.UP*1.53,.97,.97,.09,BRASS)
		5: # Low observatory drum and segmented dome.
			_foundation(s,2.7,2.7)
			_round(s,Vector3.UP*.24,1.13,1.13,.87,STONE)
			for i in 5:
				var t:=PI*.5*float(i)/5.
				var u:=PI*.5*float(i+1)/5.
				_round(s,Vector3.UP*(1.11+sin(t)*1.05),cos(t)*1.13,maxf(.015,cos(u)*1.13),(sin(u)-sin(t))*1.05,METAL)
			_box(s,Vector3(0,.73,-1.13),Vector3(.43,.78,.08),DARK)
		6: # Windcatcher tower with slotted openings and flared cap.
			_foundation(s,1.7,1.7)
			_box(s,Vector3(0,1.10,0),Vector3(.93,1.72,.93),STONE)
			for x: float in [-.43,.43]:
				for z: float in [-.43,.43]:
					_post(s,x,z,2.78,.17)
			for i in 3:
				_box(s,Vector3(0,2.04+.29*i,0),Vector3(1.03,.09,.13),METAL)
			_round(s,Vector3.UP*3.02,.82,.37,.33,TRIM,4)
		7: # Layered garden terraces with recessed planted beds.
			_foundation(s,3.2,2.6)
			for i in 3:
				var w:=2.9-.66*i
				var d:=2.30-.60*i
				_box(s,Vector3(0,.38+.34*i,0),Vector3(w,.32,d),STONE)
				_box(s,Vector3(0,.57+.34*i,0),Vector3(w*.83,.07,d*.83),Color("#687e66"))
				for side: float in [-1.,1.]:
					_box(s,Vector3(side*w*.46,.58+.34*i,0),Vector3(.09,.11,d),TRIM)
		8: # Gate frame with suspended ribbed panel.
			_foundation(s,2.8,1.1)
			for x: float in [-1.,1.]:
				_post(s,x,0,2.65,.28)
			_box(s,Vector3(0,2.76,0),Vector3(2.5,.30,.45),STONE)
			_box(s,Vector3(0,1.57,0),Vector3(1.72,1.67,.18),METAL)
			for i in 6:
				_box(s,Vector3(0,.79+.31*i,-.11),Vector3(1.72,.07,.06),BRASS)
		9: # Tapered triangular lattice survey beacon.
			_foundation(s,1.8,1.8)
			for i in 3:
				var a:=TAU*i/3.
				var b:=TAU*(i+1)/3.
				var root:=Vector3(cos(a)*.70,.24,sin(a)*.70)
				var other:=Vector3(cos(b)*.70,.24,sin(b)*.70)
				_beam(s,root,Vector3.UP*3.0,.11,METAL)
				_beam(s,root.lerp(Vector3.UP*3.0,.35),other.lerp(Vector3.UP*3.0,.65),.07,BRASS)
				_beam(s,root,other,.09,METAL)
			_round(s,Vector3.UP*3.,.24,.24,.14,GLASS,8)
		10: # Covered pedestrian bridge with trussed sidewalls.
			_foundation(s,3.7,1.6)
			_box(s,Vector3(0,.65,0),Vector3(3.5,.21,1.25),STONE)
			for x: float in [-1.5,0.,1.5]:
				for z: float in [-.60,.60]:
					_post(s,x,z,1.76,.12)
			for z: float in [-.60,.60]:
				_beam(s,Vector3(-1.5,.84,z),Vector3(0,1.85,z),.09,METAL)
				_beam(s,Vector3(0,1.85,z),Vector3(1.5,.84,z),.09,METAL)
			_box(s,Vector3(0,2.03,0),Vector3(3.6,.13,1.45),TRIM)
		11: # Cable-lift gondola with inset glazed cabin.
			_foundation(s,1.8,1.5)
			_box(s,Vector3(0,.45,0),Vector3(1.45,.25,1.16),METAL)
			_box(s,Vector3(0,1.08,0),Vector3(1.33,1.0,1.03),GLASS)
			for x: float in [-.68,.68]:
				for z: float in [-.53,.53]:
					_box(s,Vector3(x,1.08,z),Vector3(.10,1.08,.10),BRASS)
			_box(s,Vector3(0,1.64,0),Vector3(1.49,.16,1.20),DARK)
			_beam(s,Vector3.UP*1.7,Vector3(.33,2.32,0),.13,METAL)
		12: # Station roof with staggered folded canopy panels.
			_foundation(s,3.5,2.0)
			for x: float in [-1.35,0.,1.35]:
				_post(s,x,0,1.8,.18)
				_beam(s,Vector3(x,1.7,0),Vector3(x,2.02,-.8),.10,METAL)
				_beam(s,Vector3(x,1.7,0),Vector3(x,2.02,.8),.10,METAL)
			for side: float in [-1.,1.]:
				_box(s,Vector3(0,2.11,side*.48),Vector3(3.5,.11,1.08),TRIM,Basis(Vector3.RIGHT,side*.18))
		13: # Elevated indicator bridge with three signal boxes.
			_foundation(s,3.4,1.2)
			for x: float in [-1.4,1.4]:
				_post(s,x,0,2.4,.22)
				_beam(s,Vector3(x,.35,-.45),Vector3(x,1.5,0),.10,METAL)
			_box(s,Vector3(0,2.48,0),Vector3(3.15,.23,.38),METAL)
			for x: float in [-.91,0.,.91]:
				_box(s,Vector3(x,2.13,-.16),Vector3(.36,.44,.22),DARK)
				_box(s,Vector3(x,2.16,-.29),Vector3(.19,.19,.05),GLASS)
		14: # Repeated civic market bays with colorful sloped awnings.
			_foundation(s,3.5,2.3)
			for i in 4:
				_post(s,-1.44+.96*i,-.70,1.67,.16)
				_post(s,-1.44+.96*i,.66,1.40,.12)
			for i in 3:
				_box(s,Vector3(-.96+.96*i,.65,0),Vector3(.83,.16,1.10),STONE)
				_box(s,Vector3(-.96+.96*i,1.92,0),Vector3(.88,.09,1.68),BRASS if i%2==0 else GLASS,Basis(Vector3.RIGHT,-.18))
		15: # Open weather mast with vane and measuring cup array.
			_foundation(s,1.8,1.8)
			_post(s,0,0,2.85,.18)
			for x: float in [-.56,.56]:
				_beam(s,Vector3(x,2.58,0),Vector3(0,2.58,0),.08,METAL)
				_round(s,Vector3(x,2.58,0),.13,.18,.15,BRASS,6)
			_box(s,Vector3(.31,3.03,0),Vector3(.60,.24,.07),TRIM)
			_box(s,Vector3(-.42,.70,.40),Vector3(.48,.75,.48),DARK)
		16: # Stepped ore sorting hall with external chute.
			_foundation(s,3.5,2.3)
			_box(s,Vector3(-.58,1.05,0),Vector3(1.8,1.62,1.8),STONE)
			_box(s,Vector3(-.58,1.98,0),Vector3(1.95,.22,1.95),METAL)
			_box(s,Vector3(1.0,.68,0),Vector3(1.1,.88,1.4),DARK)
			_beam(s,Vector3(.13,1.6,0),Vector3(1.36,.88,0),.39,BRASS)
		17: # Paired ribbed industrial exhaust stacks.
			_foundation(s,2.7,1.8)
			_box(s,Vector3(0,.68,0),Vector3(2.2,.86,1.35),STONE)
			for i in 2:
				var x:=-.55+1.10*i
				var h:=1.60+.50*i
				_round(s,Vector3(x,1.11,0),.34,.23,h,METAL,10)
				for j in 4:
					_round(s,Vector3(x,1.16+h*j/4.,0),.35-.025*j,.35-.025*j,.09,BRASS,10)
		18: # Tilting array of photovoltaic-like glass panels.
			_foundation(s,3.4,2.2)
			for x: float in [-1.12,1.12]:
				_post(s,x,0,1.36,.15)
			var pitch:=Basis(Vector3.RIGHT,-.32)
			_box(s,Vector3(0,1.67,0),Vector3(3.25,.14,1.85),METAL,pitch)
			for i in 5:
				for j in 2:
					var p:=pitch*Vector3(-1.24+.62*i,.085,-.44+.88*j)
					_box(s,Vector3(0,1.67,0)+p,Vector3(.57,.025,.83),GLASS,pitch)
		19: # Circular plaza with seating islands and a central column.
			_round(s,Vector3.ZERO,1.7,1.7,.18,STONE)
			_round(s,Vector3.UP*.18,1.47,1.47,.06,TRIM)
			_round(s,Vector3.UP*.24,.32,.24,1.3,METAL,8)
			for i in 6:
				var a:=TAU*i/6.
				_box(s,Vector3(cos(a)*1.1,.43,sin(a)*1.1),Vector3(.44,.31,.25),STONE,Basis(Vector3.UP,-a))
		20: # Triangular structural pylon with crossed braces.
			_foundation(s,2.3,2.0)
			for i in 3:
				var a:=TAU*i/3.
				var b:=TAU*(i+1)/3.
				var p:=Vector3(cos(a)*.85,.24,sin(a)*.85)
				var q:=Vector3(cos(b)*.85,.24,sin(b)*.85)
				var crown:=Vector3(cos(a)*.37,2.35,sin(a)*.37)
				_beam(s,p,crown,.20,METAL)
				_beam(s,p,q+Vector3.UP*1.14,.11,BRASS)
			_round(s,Vector3.UP*2.35,.62,.49,.25,STONE,6)
		21: # Tall tapered navigation tower with glazed lantern.
			_foundation(s,2.,2.)
			_round(s,Vector3.UP*.24,.67,.37,2.65,STONE)
			_round(s,Vector3.UP*2.89,.58,.58,.20,BRASS)
			_round(s,Vector3.UP*3.09,.41,.41,.48,GLASS,10)
			_round(s,Vector3.UP*3.57,.59,.08,.35,METAL,10)
		22: # Open-bottom vaulted drainage channel.
			_foundation(s,2.4,2.8)
			for side: float in [-1.,1.]:
				_box(s,Vector3(side*.88,.65,0),Vector3(.29,.82,2.55),STONE)
			for i in 10:
				var a:=PI*i/10.
				var b:=PI*(i+1)/10.
				var p:=Vector3(cos(a)*.89,1.06+sin(a)*.89,0)
				var q:=Vector3(cos(b)*.89,1.06+sin(b)*.89,0)
				_box(s,(p+q)*.5,Vector3((p-q).length()+.02,.19,2.55),STONE,Basis(Vector3.FORWARD,atan2((q-p).y,(q-p).x)))
		23: # Reservoir intake with tiered platforms and intake louvers.
			_foundation(s,2.8,2.3)
			_box(s,Vector3(0,.70,0),Vector3(2.35,.92,1.95),STONE)
			_box(s,Vector3(0,1.43,.40),Vector3(1.5,.54,1.08),METAL)
			for i in 5:
				_box(s,Vector3(-.88+.44*i,.73,-1.02),Vector3(.20,.68,.12),DARK)
			for x: float in [-1.0,1.0]:
				_rail(s,Vector3(x,1.47,-.88),Vector3(x,1.47,.88))
		24: # Broad service hangar with open portal and folded roof.
			_foundation(s,3.6,3.)
			for x: float in [-1.48,1.48]:
				_box(s,Vector3(x,1.12,0),Vector3(.24,1.76,2.67),STONE)
			_box(s,Vector3(0,1.12,1.24),Vector3(2.85,1.76,.20),METAL)
			for side: float in [-1.,1.]:
				_box(s,Vector3(side*.79,2.29,0),Vector3(1.75,.16,2.89),TRIM,Basis(Vector3.FORWARD,-side*.28))
		25: # Multi-level transit concourse with stepped terraces.
			_foundation(s,3.6,3.0)
			_box(s,Vector3(0,.62,.45),Vector3(3.18,.76,1.72),STONE)
			_box(s,Vector3(0,1.42,.45),Vector3(2.08,.84,1.40),METAL)
			_box(s,Vector3(0,1.95,.45),Vector3(2.5,.18,1.76),TRIM)
			for i in 4:
				_box(s,Vector3(0,.31+.095*i,-1.22+.23*i),Vector3(2.65,.16+.19*i,.24),STONE)
		26: # Hanging pedestrian walkway with inclined support stays.
			_foundation(s,3.7,1.45)
			_box(s,Vector3(0,.70,0),Vector3(3.4,.18,.94),METAL)
			for x: float in [-1.40,1.40]:
				for z: float in [-.48,.48]:
					_post(s,x,z,2.4,.14)
					_beam(s,Vector3(x,2.45,z),Vector3(x*.18,.88,z),.05,BRASS)
			for z: float in [-.48,.48]:
				_rail(s,Vector3(-1.65,1.13,z),Vector3(1.65,1.13,z))
		27: # Overhanging lookout on a stepped cliff-like foundation.
			_foundation(s,2.8,2.5)
			_box(s,Vector3(-.63,.69,0),Vector3(1.22,.91,2.15),STONE)
			_box(s,Vector3(-.21,1.38,0),Vector3(2.05,.46,1.81),METAL)
			_beam(s,Vector3(-.8,.43,.63),Vector3(.69,1.15,.63),.15,BRASS)
			for z: float in [-.85,.85]:
				_rail(s,Vector3(-1.23,1.99,z),Vector3(.81,1.99,z))
		28: # Civic archive with ring colonnade and conical skylight.
			_round(s,Vector3.ZERO,1.64,1.64,.24,STONE)
			for i in 8:
				var a:=TAU*i/8.
				_post(s,cos(a)*1.26,sin(a)*1.26,1.48,.16)
			_round(s,Vector3.UP*1.72,1.52,1.52,.17,TRIM)
			_round(s,Vector3.UP*1.89,1.42,.48,.65,METAL)
			_round(s,Vector3.UP*2.54,.48,.34,.24,GLASS)
		29: # Asymmetric monumental fins and suspended centerpiece.
			_foundation(s,3.4,2.4)
			for i in 3:
				var x:=-1.0+float(i)
				var h:=2.20+.34*i
				_beam(s,Vector3(x,.24,0),Vector3(x*.42,h,.12),.29,STONE)
				_round(s,Vector3(x,.24,0),.38,.30,.17,BRASS,6)
			_round(s,Vector3.UP*1.2,.35,.05,.75,GLASS,6)
	s.generate_normals()
	var result:=s.commit()
	_meshes[kind]=result
	return result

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
	result.surface_set_material(0,_paint())
	result.set_meta(&"authored_size",bounds.size)
	result.set_meta(&"source_visual_size",bounds.size*ratio)
	return result
