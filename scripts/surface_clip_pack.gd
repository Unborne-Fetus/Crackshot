extends Resource
## Serialized original IMA-ADPCM foley. The packed waveforms are decoded by
## the standard Godot mixer; only the most recently used streams are cached.
@export var ids: Array[StringName] = []
@export var cues: Array[PackedByteArray] = []
