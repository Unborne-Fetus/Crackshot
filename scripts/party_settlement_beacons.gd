extends Node3D
## Permanent low-cost settlement landmarks do not depend on streamed chunks.
const BEAM := preload("res://assets/party_searchlight.gdshader")
const PALETTE := preload("res://scripts/party_palette.gd")
const HEIGHT := 3480.0
const CELEBRATION := preload("res://assets/party_celebration.gdshader")
var celebrations:Array[MeshInstance3D]=[]
var beams:Array[MeshInstance3D]=[]
var origins:Array[Vector3]=[]
var heads:Array[MeshInstance3D]=[]
var spots:Array[SpotLight3D]=[]
var sweep:=0.0

func build(points:Array[Vector3]) -> void:
	var shape:=CylinderMesh.new()
	shape.height=HEIGHT
	shape.bottom_radius=.85
	shape.top_radius=75.0
	shape.radial_segments=24
	shape.cap_top=false
	shape.cap_bottom=false
	var housing:=CylinderMesh.new()
	housing.height=1.25
	housing.top_radius=1.12
	housing.bottom_radius=1.42
	var steel:=StandardMaterial3D.new()
	steel.albedo_color=Color("#41474a")
	steel.metallic=.65
	housing.material=steel
	for point in points:
		var display:=MeshInstance3D.new()
		display.name="SettlementCelebration"
		var quad:=QuadMesh.new()
		quad.size=Vector2(90,90)
		display.mesh=quad
		var sparkle:=ShaderMaterial.new()
		sparkle.shader=CELEBRATION
		display.material_override=sparkle
		display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(display)
		display.position=point+Vector3.UP*95.0
		display.hide()
		celebrations.append(display)
		for side:float in [-1.0,1.0]:
			var origin:=point+Vector3(side*8.0,0.0,0.0)
			var head:=MeshInstance3D.new()
			head.mesh=housing
			add_child(head)
			head.position=origin
			heads.append(head)
			var beam:=MeshInstance3D.new()
			beam.mesh=shape
			var mat:=ShaderMaterial.new()
			mat.shader=BEAM
			mat.set_shader_parameter(&"beam_length",HEIGHT)
			beam.material_override=mat
			beam.extra_cull_margin=35000.0
			beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(beam)
			beam.position=origin+Vector3.UP*HEIGHT*.5
			beam.hide()
			beams.append(beam)
			origins.append(origin)
			var spot:=SpotLight3D.new()
			spot.spot_range=48.0
			spot.spot_angle=55.0
			spot.shadow_enabled=false
			spot.light_energy=0.0
			add_child(spot)
			spot.position=origin
			spot.rotation.x=-PI*.5
			spot.hide()
			spots.append(spot)

func tick(phase:float,strength:float,delta:float,clip:float) -> void:
	var gain:=smoothstep(0.0,1.0,strength)
	if gain<=0.0:
		for display in celebrations:
			display.hide()
		for i in beams.size():
			beams[i].hide()
			spots[i].hide()
		return
	sweep+=clampf(delta,0.0,.1)
	for i in celebrations.size():
		var display:=celebrations[i]
		var mat:=display.material_override as ShaderMaterial
		mat.set_shader_parameter(&"progress",fposmod(sweep/4.5+float(i)*.19,1.0))
		mat.set_shader_parameter(&"tint",PALETTE.tint(phase+float(i)*.14,.75))
		mat.set_shader_parameter(&"gain",gain)
		display.show()
	for i in beams.size():
		var angle:=sweep*(1.08+float(i%5)*.13)+float(i)*2.399963
		var direction:=Vector3(.45*sin(angle),1.0,.43*cos(angle*.83)).normalized()
		var beam:=beams[i]
		beam.basis=Basis(Quaternion(Vector3.UP,direction))
		beam.position=origins[i]+direction*HEIGHT*.5
		heads[i].basis=beam.basis
		var tint:=PALETTE.tint(phase+float(i%6)/6.0,.86)
		var mat:=beam.material_override as ShaderMaterial
		mat.set_shader_parameter(&"beam_tint",tint)
		mat.set_shader_parameter(&"party_gain",gain)
		mat.set_shader_parameter(&"beam_view_far",clip)
		beam.show()
		spots[i].light_color=tint
		spots[i].light_energy=5.0*gain
		spots[i].show()
