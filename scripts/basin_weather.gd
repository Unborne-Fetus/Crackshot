extends Node3D
## One bounded visual batch. No collision, traction, damage, audio or save changes.
const RAIN_SHADER := preload("res://shaders/basin_rain.gdshader")
const HEIGHT := 18.0
const DESKTOP_DROPS := 420
const WEB_DROPS := 220
var _batch: MeshInstance3D
var _material: ShaderMaterial
var intensity := 0.0
var phase := 0.0

static func natural_intensity(clock: float) -> float:
	var cycle := fposmod(clock,1200.0)/1200.0
	var shower := smoothstep(.23,.28,cycle)*(1.0-smoothstep(.36,.41,cycle))
	var late := smoothstep(.68,.72,cycle)*(1.0-smoothstep(.76,.82,cycle))
	return maxf(shower*.68,late*.42)

func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=314159
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := WEB_DROPS if OS.has_feature("web") else DESKTOP_DROPS
	for i in count:
		var at := Vector3(rng.randf_range(-24.,24.),0.,rng.randf_range(-24.,24.))
		var start := rng.randf_range(0.,HEIGHT)
		var speed := HEIGHT*float(rng.randi_range(600,1000))/1200.0 # continuous at phase wrap
		var size := rng.randf_range(.21,.52)
		var width := rng.randf_range(.012,.025)
		var ink := Color(.70,.81,.95,rng.randf_range(.30,.72))
		# Two crossed thin strips keep drops visible from arbitrary yaw.
		for direction: Vector3 in [Vector3.RIGHT,Vector3.BACK]:
			var side := direction*width
			var down := Vector3(.038,-size,.018)
			var points := [at-side,at+side,at+down+side,at+down-side]
			for corner in [0,1,2,0,2,3]:
				mesh.set_uv(Vector2(at.x,at.z))
				mesh.set_uv2(Vector2(start,speed))
				mesh.set_color(ink)
				mesh.add_vertex(points[corner])
	_batch=MeshInstance3D.new()
	_batch.name="RainStreakBatch"
	_batch.mesh=mesh.commit()
	_batch.custom_aabb=AABB(Vector3(-25,-1,-25),Vector3(50,HEIGHT+2,50))
	_batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material=ShaderMaterial.new()
	_material.shader=RAIN_SHADER
	_batch.material_override=_material
	add_child(_batch)

func tick(delta: float, eye: Vector3, clock: float, outside: bool, song: bool, frozen: bool=false) -> void:
	if frozen:
		return
	if not outside:
		intensity=0.0
		hide()
		return
	var target := 1.0 if song else natural_intensity(clock)
	intensity=move_toward(intensity,target,maxf(delta,0.0)*.65)
	if intensity<=.001:
		hide()
		return
	if not is_instance_valid(_batch):
		_build()
	global_position=Vector3(floor(eye.x/8.)*8.,floor(eye.y/4.)*4.-4.,floor(eye.z/8.)*8.)
	phase=fposmod(phase+maxf(delta,0.0),1200.0)
	_material.set_shader_parameter(&"rain_phase",phase)
	_material.set_shader_parameter(&"rain_origin",Vector3(fposmod(global_position.x,48.),fposmod(global_position.y,HEIGHT),fposmod(global_position.z,48.)))
	_material.set_shader_parameter(&"rain_intensity",intensity)
	show()
