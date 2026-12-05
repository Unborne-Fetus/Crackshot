extends Resource
## Editor-baked visual geometry and compressed material swatches.
@export var vertex_count: int
@export var index_count: int
@export var payload: PackedStringArray

func bytes() -> PackedByteArray:
	return Marshalls.base64_to_raw("".join(payload))
