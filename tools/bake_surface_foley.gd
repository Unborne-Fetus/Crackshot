extends SceneTree
## Invoke: godot --headless --path . --script res://tools/bake_surface_foley.gd
const Recipe := preload("res://tools/surface_foley_recipe.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const Pack := preload("res://scripts/surface_clip_pack.gd")
const SAVED := "res://art/surface_library/surface_foley.res"

func _initialize() -> void:
	var pack := Pack.new()
	pack.ids = Catalog.IDS.duplicate()
	for id in Catalog.IDS.size():
		for climb in [false,true]:
			for take in 4:
				var pcm := Recipe.build(id,Catalog.IDS[id],climb,take)
				var clip := _convert(pcm)
				if clip==null or clip.format!=AudioStreamWAV.FORMAT_IMA_ADPCM:
					printerr("Surface foley bake: failed compression for ",Catalog.IDS[id])
					quit(1)
					return
				pack.cues.append(clip.data)
	# Keep the walk/grip cue indices intact; append landing takes.
	for id in Catalog.IDS.size():
		for take in 4:
			var clip := _convert(Recipe.build(id,Catalog.IDS[id],false,take,true))
			if clip==null or clip.format!=AudioStreamWAV.FORMAT_IMA_ADPCM:
				printerr("Surface foley bake: failed landing compression for ",Catalog.IDS[id])
				quit(1)
				return
			pack.cues.append(clip.data)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVED.get_base_dir()))
	if ResourceSaver.save(pack,SAVED)!=OK:
		quit(1)
		return
	print("Surface foley bake: %d original mono clips" % pack.cues.size())
	quit(0)

func _convert(pcm: AudioStreamWAV) -> AudioStreamWAV:
	# Encode the minimal mono PCM wave header. Godot's normal audio importer
	# performs the same IMA-ADPCM conversion as it does for editor WAV files.
	var bytes := PackedByteArray()
	bytes.resize(44)
	for marker in [[0,"RIFF"],[8,"WAVEfmt "],[36,"data"]]:
		var id: int = marker[0]
		for byte: int in String(marker[1]).to_utf8_buffer():
			bytes[id] = byte
			id += 1
	var wave := pcm.data
	bytes.encode_u32(4,36+wave.size())
	bytes.encode_u32(16,16)
	bytes.encode_u16(20,1)
	bytes.encode_u16(22,1)
	bytes.encode_u32(24,pcm.mix_rate)
	bytes.encode_u32(28,pcm.mix_rate*2)
	bytes.encode_u16(32,2)
	bytes.encode_u16(34,16)
	bytes.encode_u32(40,wave.size())
	bytes.append_array(wave)
	return AudioStreamWAV.load_from_buffer(bytes,{"compress/mode":1})
