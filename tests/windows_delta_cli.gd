extends SceneTree
const Updates = preload("res://scripts/windows_updates.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=3:
		quit(2)
		return
	var stage := args[2]
	var patch := stage.path_join(Updates.PATCH_FILE)
	var full := stage.path_join(Updates.ASSET)
	var patch_sha := FileAccess.get_sha256(patch)
	var patch_size := FileAccess.get_file_as_bytes(patch).size()
	var target_sha := FileAccess.get_sha256(args[1])
	var target_size := FileAccess.get_file_as_bytes(args[1]).size()
	var base_sha := FileAccess.get_sha256(args[0])
	var passed := Updates._verify_delta(args[0],stage,patch_size,patch_sha,target_size,target_sha)
	passed = passed and FileAccess.get_sha256(full)==target_sha and FileAccess.get_sha256(args[0])==base_sha
	passed = passed and not Updates._verify_delta(args[1],stage,patch_size,patch_sha,target_size,target_sha)
	passed = passed and not Updates._verify_delta(args[0],stage,patch_size,patch_sha,target_size,"0".repeat(64))
	passed = passed and not Updates._verify_delta(args[0],stage,patch_size,"0".repeat(64),target_size,target_sha)
	passed = passed and not Updates._verify_delta(args[0],stage,patch_size-1,patch_sha,target_size,target_sha)
	if passed:
		print("CRACKSHOT WINDOWS DELTA PASS: ",patch_size," bytes reconstruct ",target_size," verified bytes")
	quit(0 if passed else 1)
