extends RefCounted
## Original friction loops; used by the offline bake and equality regression.
const SLIDE_PROFILES := [
	Vector4(.03,.26,.62,.18), # untagged grit
	Vector4(.06,.58,.27,.48), # metal
	Vector4(.10,.67,.16,.50), # glass / ice
	Vector4(.025,.18,.78,.12), # timber
	Vector4(.035,.34,.43,.40), # stone / paving
	Vector4(.04,.42,.56,.32), # dry loose ground
	Vector4(.013,.12,.88,.07), # wet soft ground
	Vector4(.025,.16,.48,.08), # fabric
	Vector4(.04,.23,.65,.07), # rubber / resin
	Vector4(.06,.48,.34,.32), # snow / vegetation
	Vector4(.025,.47,.57,.43), # volcanic grit
]

static func build(profile: int) -> AudioStreamWAV:
	var tone: Vector4 = SLIDE_PROFILES[profile]
	const COUNT := 12000
	const EDGE := 600
	var rng := RandomNumberGenerator.new()
	rng.seed=18372+profile*104729
	var samples := PackedFloat32Array()
	samples.resize(COUNT+EDGE)
	var slow := 0.0
	var mid := 0.0
	for i in samples.size():
		var raw := rng.randf_range(-1.0,1.0)
		slow=lerpf(slow,raw,tone.x)
		mid=lerpf(mid,raw,tone.y)
		samples[i]=(mid-slow)*tone.z+(raw-mid)*tone.w
	var bytes := PackedByteArray()
	bytes.resize(COUNT*2)
	for i in COUNT:
		var value := samples[i]
		if i<EDGE:
			value=lerpf(samples[COUNT+i],value,smoothstep(0.0,float(EDGE),float(i)))
		bytes.encode_s16(i*2,roundi(clampf(value,-1.0,1.0)*32767.0))
	var clip := AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=12000
	clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
	clip.loop_end=COUNT
	clip.data=bytes
	return clip
