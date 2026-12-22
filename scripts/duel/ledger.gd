extends RefCounted
## Local career. One save slot per device, entirely independent of legacy saves.
const FILE := "user://quickdraw.ini"
const RIVALS := [
	{"name":"COPPER", "town":"Rust Junction", "tag":"The deputy", "tip":"Takes one long step. Catch him as he plants.", "shot":1.05,"step":1.27,"break_x":1.02,"advance":0,"duration":0.34,"lead":.0,"gap":.79,"range":8.2,"goal":650,"cloth":"ba3824","armor":"63778b","eye":"ffc442"},
	{"name":"SWITCH", "town":"Red Rock Yard", "tag":"The rail thief", "tip":"Breaks wide, then cuts back. Track the coat.", "shot":.91,"step":2.48,"break_x":1.46,"advance":0,"duration":0.32,"lead":.03,"gap":.69,"range":9.4,"goal":600,"cloth":"197e8f","armor":"b87a44","eye":"68f9ff"},
	{"name":"VESPER", "town":"Moonrise", "tag":"The night watch", "tip":"Brakes to aim and fires a fast second shot.", "shot":.84,"step":1.7,"break_x":1.25,"advance":0.16,"duration":0.28,"lead":.0,"gap":.38,"range":11.2,"goal":520,"cloth":"755bbd","armor":"8395b0","eye":"ff577d"},
	{"name":"STORM", "town":"Thunder Pass", "tag":"The tracker", "tip":"Closes the gap. Reverse at the glint to dodge.", "shot":.78,"step":2.22,"break_x":1.18,"advance":1.15,"duration":0.38,"lead":.13,"gap":.6,"range":9.9,"goal":480,"cloth":"b4913e","armor":"4b8581","eye":"92ffb6"},
	{"name":"SUNDOWN", "town":"Last Light", "tag":"The last marshal", "tip":"Mixes short feints with a long second step.", "shot":.69,"step":2.66,"break_x":1.54,"advance":0.28,"duration":0.34,"lead":.09,"gap":.48,"range":10.3,"goal":420,"cloth":"ac2437","armor":"b68b50","eye":"ff6937"},
]
const OPTIONS := {
	"difficulty":["ROOKIE","REGULAR","ACE"],
	"quality":["LITE","HIGH","ULTRA"],
	"motion":["FULL","REDUCED"],
	"sensitivity":["50%","75%","100%","125%","150%","200%"],
	"reticle":["IVORY","MINT","AMBER"],
	"music":["OFF","25%","50%","75%","100%"],
	"effects":["OFF","25%","50%","75%","100%"]
}
var settings := {"difficulty":1,"quality":1,"motion":0,"sensitivity":2,"reticle":0,"music":3,"effects":4}
var stats := {"wins":0,"played":0,"fastest":0,"drill":0,"streak":0,"shots":0,"hits":0,"fouls":0,"crossfire":0,"gallery":0,"precision":0,"counters":0,"score":0}
# Each rival has a bit for each non-classic Quick Duel victory.
var challenges := [0,0,0,0,0]
var finish := 0
var stars := [0,0,0,0,0]
var splits := [0,0,0,0,0]
var file := FILE
var can_save := true
var saved := true

func load_profile() -> void:
	var data := ConfigFile.new()
	if not can_save or data.load(file)!=OK:
		return
	finish = clampi(int(data.get_value("options","finish",0)),0,5)
	for key in settings:
		settings[key] = clampi(int(data.get_value("options",key,settings[key])),0,OPTIONS[key].size()-1)
	for key in stats:
		stats[key] = maxi(0,int(data.get_value("record",key,0)))
	for i in RIVALS.size():
		challenges[i] = clampi(int(data.get_value("challenges",str(i),0)),0,7)
		stars[i] = clampi(int(data.get_value("medals",str(i),0)),0,3)
		splits[i] = maxi(0,int(data.get_value("times",str(i),0)))

# Stage the reset beside the save; only replace the active file after a complete write.
func wipe_progress() -> bool:
	if not can_save:
		return false
	var blank = get_script().new()
	blank.settings = settings.duplicate()
	blank.file = file+".wipe-tmp"
	blank.save()
	var staged := ProjectSettings.globalize_path(blank.file as String)
	var target := ProjectSettings.globalize_path(file)
	if not blank.saved or DirAccess.rename_absolute(staged,target)!=OK:
		if FileAccess.file_exists(staged):
			DirAccess.remove_absolute(staged)
		saved = false
		return false
	stats = blank.stats
	stars = blank.stars
	splits = blank.splits
	challenges = blank.challenges
	finish = blank.finish
	saved = true
	return true

func save() -> void:
	if not can_save:
		return
	var data := ConfigFile.new()
	data.set_value("options","finish",finish)
	for key in settings:
		data.set_value("options",key,settings[key])
	for key in stats:
		data.set_value("record",key,stats[key])
	for i in RIVALS.size():
		data.set_value("challenges",str(i),challenges[i])
		data.set_value("medals",str(i),stars[i])
		data.set_value("times",str(i),splits[i])
	saved = data.save(file)==OK

func unlocked() -> int:
	var next := stars.find(0)
	return next if next>=0 else RIVALS.size()-1

func medal_count() -> int:
	return stars.reduce(func(a,b): return a+b,0)

func rank_name() -> String:
	return ["GREENHORN","DEPUTY","GUNSLINGER","MARSHAL","LEGEND"][int(medal_count()>=1)+int(medal_count()>=5)+int(medal_count()>=10)+int(medal_count()==15)]

func improve(key: String, value: int) -> bool:
	if value>0 and (stats[key]==0 or value<stats[key]):
		stats[key] = value
		return true
	return false

func challenge_count() -> int:
	var total := 0
	for mask in challenges:
		for i in 3:
			total += (mask >> i) & 1
	return total
