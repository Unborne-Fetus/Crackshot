extends Node3D
## One bounded visual batch and one original ambient rain voice.
## No collision, traction, damage, or save changes.
const RAIN_SHADER := preload("res://shaders/basin_rain.gdshader")
const HEIGHT := 18.0
const DESKTOP_DROPS := 420
const WEB_DROPS := 220
var _batch: MeshInstance3D
var _material: ShaderMaterial
var intensity := 0.0
var ground_wetness := 0.0
const WETTING_RATE := .16
const DRYING_RATE := .025
var phase := 0.0
var _rain_voice: AudioStreamPlayer
var _rain_clip: AudioStreamWAV
var _rain_bake: RainBake
var _rain_cover_gain := 1.0
const RAIN_COVER_FADE_SECONDS := .12
const RAIN_VOLUME_DB := -21.0
const RAIN_MUSIC_ATTENUATION_DB := 9.0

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

func tick(delta: float, eye: Vector3, clock: float, outside: bool, song: bool, frozen: bool=false, clear: bool=false, sheltered: bool=false) -> void:
	# Clear-sky song selection takes precedence even if opening an editor
	# would otherwise freeze the last shower on screen.
	if clear:
		intensity=0.0
		_rain_cover_gain=1.0
		_stop_rain_audio()
		hide()
		if outside and not frozen:
			ground_wetness=move_toward(ground_wetness,0.0,maxf(delta,0.0)*DRYING_RATE)
		return
	if frozen:
		if is_instance_valid(_rain_voice):
			_rain_voice.stream_paused=true
		return
	# Prepare the short loop even on a dry tick, not after rain is visible.
	# There is no playback voice or mixer work until there is rain.
	_warm_rain_audio()
	if not outside:
		intensity=0.0
		_rain_cover_gain=1.0
		_stop_rain_audio()
		hide()
		return
	var target := 1.0 if song else natural_intensity(clock)
	intensity=move_toward(intensity,target,maxf(delta,0.0)*.65)
	# Ground remains damp after a shower. Indoors and paused states retain
	# the last exterior condition instead of instantly resetting it.
	var rate := WETTING_RATE if intensity>ground_wetness else DRYING_RATE
	ground_wetness=move_toward(ground_wetness,intensity,maxf(delta,0.0)*rate)
	# The shower and outdoor wetness still evolve behind a roof. Hide
	# drops immediately, but release the audio at the physical threshold
	# rather than cutting the loop at its current sample.
	_rain_cover_gain = move_toward(_rain_cover_gain,0.0 if sheltered else 1.0,maxf(delta,0.0)/RAIN_COVER_FADE_SECONDS)
	if intensity<=.001 or (sheltered and _rain_cover_gain<=0.0):
		_stop_rain_audio()
		hide()
		return
	if sheltered:
		if is_instance_valid(_rain_voice) and _rain_voice.playing:
			_apply_rain_gain(song)
		hide()
		return
	if not is_instance_valid(_batch):
		_build()
	global_position=Vector3(floor(eye.x/8.)*8.,floor(eye.y/4.)*4.-4.,floor(eye.z/8.)*8.)
	phase=fposmod(phase+maxf(delta,0.0),1200.0)
	_material.set_shader_parameter(&"rain_phase",phase)
	_material.set_shader_parameter(&"rain_origin",Vector3(fposmod(global_position.x,48.),fposmod(global_position.y,HEIGHT),fposmod(global_position.z,48.)))
	_material.set_shader_parameter(&"rain_intensity",intensity)
	_update_rain_audio(song)
	show()

func _stop_rain_audio() -> void:
	if is_instance_valid(_rain_voice):
		_rain_voice.stop()
		_rain_voice.stream_paused=false
		_rain_voice.volume_db=-60.0

func _warm_rain_audio() -> void:
	if _rain_clip!=null:
		return
	if _rain_bake==null:
		_rain_bake=RainBake.new()
	if _rain_bake.advance(4096):
		_rain_clip=_rain_bake.clip()
		_rain_bake=null

func _update_rain_audio(song: bool) -> void:
	if _rain_clip==null:
		return
	if not is_instance_valid(_rain_voice):
		_rain_voice=AudioStreamPlayer.new()
		_rain_voice.name="BasinRainAudio"
		_rain_voice.bus=&"SFX"
		_rain_voice.volume_db=-60.0
		_rain_voice.stream=_rain_clip
		add_child(_rain_voice)
	if not _rain_voice.playing:
		_rain_voice.play()
	_apply_rain_gain(song)

func _apply_rain_gain(song: bool) -> void:
	_rain_voice.stream_paused=false
	_rain_voice.volume_db=RAIN_VOLUME_DB+linear_to_db(maxf(.001,intensity))+linear_to_db(maxf(.0008,_rain_cover_gain)) \
		-(RAIN_MUSIC_ATTENUATION_DB if song else 0.0)

## Original, deterministic filtered noise and short irregular droplet taps.
## Generate in bounded slices; never load or reproduce a music recording.
class RainBake extends RefCounted:
	const RATE := 12000
	const COUNT := RATE*7
	const OVERLAP := 1200
	var rng := RandomNumberGenerator.new()
	var samples := PackedFloat32Array()
	var pcm := PackedByteArray()
	var generated := 0
	var encoded := 0
	var low := 0.0
	var mid := 0.0
	var tap := 0.0
	var tap_tone := 0.0
	var shower := 0.0
	var fine_tap := 0.0

	func _init() -> void:
		rng.seed=920347
		samples.resize(COUNT+OVERLAP)
		pcm.resize(COUNT*2)

	func advance(budget: int) -> bool:
		var take := mini(budget,samples.size()-generated)
		for i in range(generated,generated+take):
			var raw := rng.randf_range(-1.0,1.0)
			low=lerpf(low,raw,.035)
			mid=lerpf(mid,raw,.31)
			shower=lerpf(shower,absf(raw),.0009)
			if rng.randf()<.009:
				tap=rng.randf_range(.09,.32)
				tap_tone=rng.randf_range(.14,.68)
			if rng.randf()<.023:
				fine_tap=rng.randf_range(.035,.13)
			var patter := tap*(raw*.72+sin(float(i)*tap_tone)*.28)
			tap*=.967
			fine_tap*=.86
			samples[i]=clampf(((mid-low)*.54+(raw-mid)*.23+low*.22)*(0.82+shower*.35)+patter+fine_tap*(raw-mid),-.76,.76)
		generated+=take
		var encode := mini(budget-take,COUNT-encoded)
		for i in range(encoded,encoded+encode):
			var value := samples[i]
			if i<OVERLAP:
				value=lerpf(samples[COUNT+i],value,smoothstep(0.,float(OVERLAP),float(i)))
			pcm.encode_s16(i*2,roundi(value*32767.))
		encoded+=encode
		return encoded==COUNT

	func clip() -> AudioStreamWAV:
		var stream := AudioStreamWAV.new()
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate=RATE
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin=0
		stream.loop_end=COUNT
		stream.data=pcm
		return stream
