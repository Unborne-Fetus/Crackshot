extends RefCounted
## Same-offset 64 KiB blocks. Zero length copies the verified installed block;
## a literal block replaces it. Keep the running EXE read-only throughout.
const MAGIC := "CRKDIFF1"
const BLOCK := 65536

static func reconstruct(base_path: String, patch_path: String, output_path: String, target_size: int, max_size: int) -> bool:
	if target_size<=0 or target_size>max_size or output_path in [base_path,patch_path]:
		return false
	var patch := FileAccess.open(patch_path,FileAccess.READ)
	if patch==null or patch.get_length()<80 or patch.get_length()>=target_size:
		return false
	if patch.get_buffer(8).get_string_from_ascii()!=MAGIC:
		return false
	var base_sha := patch.get_buffer(64).get_string_from_ascii()
	if patch.get_32()!=target_size or FileAccess.get_sha256(base_path)!=base_sha:
		return false
	var base := FileAccess.open(base_path,FileAccess.READ)
	if base==null:
		return false
	var output := FileAccess.open(output_path,FileAccess.WRITE)
	if output==null:
		return false
	for offset in range(0,target_size,BLOCK):
		var count := mini(BLOCK,target_size-offset)
		if patch.get_position()+4>patch.get_length():
			return false
		var record := patch.get_32()
		var data: PackedByteArray
		if record==0:
			if offset+count>base.get_length():
				return false
			base.seek(offset)
			data = base.get_buffer(count)
		elif record==count and patch.get_position()+count<=patch.get_length():
			data = patch.get_buffer(count)
		else:
			return false
		if data.size()!=count or not output.store_buffer(data):
			return false
	var complete := patch.get_position()==patch.get_length()
	output.flush()
	return complete and output.get_error()==OK and output.get_length()==target_size
