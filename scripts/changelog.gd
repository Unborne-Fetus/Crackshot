extends RefCounted
## README is the single source for packaged release notes. Never fetch a
## newer README at runtime or show entries newer than the running build.
const NOTES_PATH := "res://README.md"

static func read_for(build: String) -> Array[Dictionary]:
	if not FileAccess.file_exists(NOTES_PATH):
		return []
	return parse(FileAccess.get_file_as_string(NOTES_PATH),build)

static func _version_parts(value: String) -> PackedInt32Array:
	var parts := value.split(".")
	var result := PackedInt32Array()
	if parts.size()!=3:
		return result
	for part in parts:
		if part.is_empty() or part.length()>7:
			return []
		for digit in part:
			if not digit in "0123456789":
				return []
		result.append(int(part))
	return result

static func _compare(a: PackedInt32Array,b: PackedInt32Array) -> int:
	for i in 3:
		if a[i]!=b[i]:
			return 1 if a[i]>b[i] else -1
	return 0

static func parse(source: String,build: String) -> Array[Dictionary]:
	var notes: Array[Dictionary] = []
	var ceiling := _version_parts(build)
	if ceiling.is_empty():
		return notes
	var entry: Dictionary = {}
	for raw: String in source.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("## "):
			_finish(notes,entry)
			entry = {}
			if not line.begins_with("## Field Test ") or not line.ends_with(")"):
				continue
			var start := line.rfind(" (v")
			if start<0:
				continue
			var tag := line.substr(start+3,line.length()-start-4)
			var parts := _version_parts(tag)
			if parts.is_empty() or _compare(parts,ceiling)>0:
				continue
			entry = {"version":tag,"parts":parts,"title":line.substr(3,start-3),"lines":[]}
		elif not entry.is_empty() and not line.is_empty():
			# The file is owned by the game; present it as plain text, not as
			# executable markup or links. Keep literal punctuation intact.
			entry.lines.append("•  "+line.substr(2) if line.begins_with("- ") else line)
	_finish(notes,entry)
	notes.sort_custom(func(a: Dictionary,b: Dictionary): return _compare(a.parts,b.parts)>0)
	return notes

static func _finish(notes: Array[Dictionary],entry: Dictionary) -> void:
	if entry.is_empty() or entry.lines.is_empty():
		return
	for known: Dictionary in notes:
		if known.version==entry.version:
			for line: String in entry.lines:
				if line not in known.lines:
					known.lines.append(line)
			_format(known)
			return
	_format(entry)
	notes.append(entry)

static func _format(entry: Dictionary) -> void:
	entry["body"] = "\n".join(entry.lines)
	# One short opening sentence per change, with a separate full-text
	# view. Do not split decimal values or abbreviations at arbitrary dots.
	var summary := PackedStringArray()
	for line: String in entry.lines:
		var sentence := line.find(". ")
		var brief := line.left(sentence+1) if sentence>=0 else line
		if brief.length()>155:
			var cut := brief.rfind(" ",145)
			brief = brief.left(cut if cut>60 else 145).strip_edges()+"…"
		if brief not in summary:
			summary.append(brief)
	entry["summary"] = "\n".join(summary)
