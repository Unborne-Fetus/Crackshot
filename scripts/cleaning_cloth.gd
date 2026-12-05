extends MeshInstance3D
## Shared folded microfiber geometry: exhibit and live wiper use the
## same stitched shape. In contact the cloth bends, compresses and lags
## tangential movement using a damped visual spring, not rigid-body physics.
const CLOTH_SHADER := preload("res://shaders/hub_cleaning_cloth.gdshader")
const COLS := 36
const ROWS := 28
const WIDTH := .621
const DEPTH := .504
var live_contact := false
var _paint: ShaderMaterial
var _shear := Vector2.ZERO
var _shear_velocity := Vector2.ZERO
const DRAPE_MAX := .16
var _gravity_sag := Vector3.ZERO
var _gravity_direction := Vector3.DOWN
var _grip_uv := Vector2(.5,.55)

func _ready() -> void:
	name="YellowMicrofiberCloth"
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS+1:
		for col in COLS+1:
			var uv := Vector2(float(col)/COLS,float(row)/ROWS)
			var x := uv.x-.5
			var z := uv.y-.5
			var edge := maxf(absf(x),absf(z))*2.
			var hem := smoothstep(.80,.96,edge)
			var fold := sin(x*PI*7.+z*.8)*.0038+sin(z*PI*3.+x*3.)*.0026
			var corner := pow(absf(x)*absf(z)*4.,3.)*.006
			var height := .012+fold+corner+hem*.002
			var yellow := Color("#f1c442").lerp(Color("#bd8323"),hem*.77)
			yellow=yellow.lightened(.055*(.5+.5*sin(float(col)*2.2+float(row)*1.6)))
			surface.set_color(yellow)
			surface.set_uv(uv)
			surface.add_vertex(Vector3(x*WIDTH,height,z*DEPTH))
	for row in ROWS:
		for col in COLS:
			var a := row*(COLS+1)+col
			for index in [a,a+1,a+COLS+1,a+1,a+COLS+2,a+COLS+1]:
				surface.add_index(index)
	surface.generate_normals()
	mesh=surface.commit()
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if live_contact:
		_paint=ShaderMaterial.new()
		_paint.shader=CLOTH_SHADER
		material_override=_paint
		# The vertex shader extends the hanging skirt beyond the authored flat sheet.
		custom_aabb = AABB(Vector3(-.65,-.30,-.65),Vector3(1.30,.65,1.30))
		_paint.set_shader_parameter(&"cloth_span",Vector2(WIDTH,DEPTH))
	else:
		var finish:=StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo=true
		finish.roughness=.96
		finish.cull_mode=BaseMaterial3D.CULL_DISABLED
		material_override=finish

func set_contact(seconds: float,dt: float,motion: Vector2,pressure: float,gravity_local: Vector3 = Vector3.DOWN) -> void:
	if _paint==null:
		return
	var contact := clampf(pressure,0.,1.)
	# Transform gravity into the cloth's own axes; contact resists penetration.
	var direction := gravity_local.normalized() if gravity_local.length_squared()>.00001 else Vector3.DOWN
	var sag_target := direction*DRAPE_MAX
	sag_target.y *= 1.0-contact
	if dt<=0.0 or dt>.16:
		_shear=Vector2.ZERO
		_shear_velocity=Vector2.ZERO
		_gravity_sag=sag_target
		_gravity_direction=direction
	else:
		var target := (-motion*.060).limit_length(.012)
		var left := dt
		while left>0.00001:
			var step := minf(left,1.0/120.0)
			_shear_velocity+=(target-_shear)*155.0*step
			_shear_velocity*=exp(-19.0*step)
			_shear=(_shear+_shear_velocity*step).limit_length(.015)
			_gravity_sag=_gravity_sag.lerp(sag_target,1.0-exp(-12.0*step))
			_gravity_direction=_gravity_direction.lerp(direction,1.0-exp(-12.0*step))
			left-=step
	_paint.set_shader_parameter(&"shear",_shear)
	_paint.set_shader_parameter(&"pressure",contact)
	_paint.set_shader_parameter(&"gravity_sag",_gravity_sag)
	_paint.set_shader_parameter(&"gravity_direction",_gravity_direction)
	_paint.set_shader_parameter(&"grip_uv",_grip_uv)
	# Keep the held fabric at its hand footprint; only loose corners lag.
	_paint.set_shader_parameter(&"contact_radius",lerpf(.15,.29,contact))
	_paint.set_shader_parameter(&"seconds",seconds)
