extends SceneTree

const Updates = preload("res://scripts/windows_updates.gd")

func _initialize() -> void:
	var asset := {
		"name": "Crackshot-Windows-x64.exe",
		"state": "uploaded",
		"browser_download_url": "https://github.com/Unborne-Fetus/Crackshot/releases/download/v0.19.1/Crackshot-Windows-x64.exe",
	}
	var response := {"tag_name": "v0.19.1", "draft": false, "prerelease": false, "assets": [asset]}
	var passed := Updates.release_version(response) == "0.19.1"
	passed = passed and Updates.is_newer("0.19.0", "0.9.0")
	passed = passed and Updates.is_newer("1.0.0", "0.500.70")
	passed = passed and not Updates.is_newer("0.19.1", "0.19.1")
	passed = passed and not Updates.is_newer("0.9.0", "0.19.0")
	passed = passed and not Updates.is_newer("v0.19.1", "0.19.0")
	passed = passed and not Updates.is_newer("0.19.00", "0.1.0")
	passed = passed and Updates.release_version([]).is_empty()
	passed = passed and Updates.release_version({}).is_empty()
	response["draft"] = true
	passed = passed and Updates.release_version(response).is_empty()
	response["draft"] = false
	response["prerelease"] = true
	passed = passed and Updates.release_version(response).is_empty()
	response["prerelease"] = false
	asset["browser_download_url"] = "https://github.com.evil.invalid/Unborne-Fetus/Crackshot/releases/download/v0.19.1/Crackshot-Windows-x64.exe"
	passed = passed and Updates.release_version(response).is_empty()
	response["tag_name"] = "v0.19.1/other"
	passed = passed and Updates.release_version(response).is_empty()
	print("CRACKSHOT WINDOWS UPDATES PASS" if passed else "CRACKSHOT WINDOWS UPDATES FAIL")
	quit(0 if passed else 1)
