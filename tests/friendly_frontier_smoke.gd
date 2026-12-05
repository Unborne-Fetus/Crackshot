extends SceneTree

const Frontier := preload("res://scripts/friendly_frontier.gd")
const LEGACY_SIDE := 1609.344 * sqrt(40.0)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var failure := false
	var legacy := Rect2(Vector2(-LEGACY_SIDE*0.5,0),Vector2.ONE*LEGACY_SIDE)
	var windows := Rect2(Vector2(-LEGACY_SIDE,-LEGACY_SIDE*0.5),Vector2.ONE*LEGACY_SIDE*2.0)
	var registry := Frontier.sites()
	failure = _expect(registry.size()==3,"exactly three friendly settlements") or failure
	var holder := Node3D.new()
	root.add_child(holder)
	Frontier.build_chunk(holder, Vector2.ZERO, Vector2.ONE*128.0, Callable(self,&"_height"))
	failure = _expect(holder.get_child_count()==0,"unrelated chunks remain empty") or failure
	for row: Dictionary in registry:
		var p: Vector2 = row["position"]
		failure = _expect(windows.has_point(p) and not legacy.has_point(p),"site inside Windows-only frontier") or failure
		failure = _expect(Frontier.nearest_site(p).get("id") == row["id"],"nearest site registered") or failure
		# Half-open bounds: the shared right edge belongs to the next chunk only.
		Frontier.build_chunk(holder,p-Vector2(128,0),Vector2(128,128),Callable(self,&"_height"))
		Frontier.build_chunk(holder,p,Vector2(128,128),Callable(self,&"_height"))
	failure = _expect(holder.get_child_count()==3,"three sites attach once, including seam ownership") or failure
	failure = _expect(get_nodes_in_group(&"friendly_frontier_citizen").size()==6,"two citizens at each settlement") or failure
	for npc: Node in get_nodes_in_group(&"friendly_frontier_citizen"):
		failure = _expect(not npc.is_in_group(&"arena_enemy"),"citizens are not hostile NPCs") or failure
		failure = _expect(not String(npc.get_meta(&"frontier_dialogue","")).is_empty(),"citizens have dialogue") or failure
	holder.free()
	failure = _expect(get_nodes_in_group(&"friendly_frontier_citizen").is_empty(),"stream-out releases all citizens") or failure
	if not failure:
		print("Friendly frontier smoke passed.")
	quit(1 if failure else 0)

func _height(p: Vector2) -> float:
	return 5.0+0.008*p.x-0.02*p.y

func _expect(condition: bool, note: String) -> bool:
	if not condition:
		push_error("Friendly frontier smoke: " + note)
	return not condition
