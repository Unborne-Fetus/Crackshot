extends SceneTree

const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const MARK := Vector3(-16.87,89.87,-5506.66)
var failures := 0

class BrushWorld extends "res://scripts/open_world.gd":
	var canopies: Array[Dictionary] = []
	func _batch(holder: Node3D, label: String, mesh: Mesh, instances: Array, colors: Array = []) -> void:
		super._batch(holder,label,mesh,instances,colors)
		var mat := mesh.surface_get_material(0) as ShaderMaterial
		if mat and mat.shader and mat.shader.resource_path.ends_with("canopy_bark.gdshader"):
			canopies.append({"holder":holder,"mesh":mesh,"poses":instances})

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, subject: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT LEAF BRUSH FAIL: ", subject)

func _body_push(at: Vector3, feet: Vector3, height: float) -> float:
	var radius := Vector2(at.x-feet.x,at.z-feet.z).length()
	var outside_h := absf(at.y-clampf(at.y,feet.y+.18,feet.y+height))
	return (1.0-smoothstep(.06,.65,outside_h))*(1.0-smoothstep(1.78*.24,1.78,radius))*.96

func _flex(p: Vector3, mask: float) -> float:
	return smoothstep(.075,.735,p.y)*smoothstep(.17,.45,Vector2(p.x,p.z).length())*mask

func _run() -> void:
	var arena := Arena.new()
	arena._update_leaf_brush(MARK - Vector3(0.78,0,0),1.82,.016)
	arena._update_leaf_brush(MARK,1.82,.016)
	_check(arena._leaf_brush == Vector4(MARK.x,MARK.y,MARK.z,1.82), "live body follows the recorded contact")
	_check(arena._leaf_brush_tail.w > .6 and arena._leaf_brush_tail.x < MARK.x-.55,
		"a short spring-back wake lags the direction of travel")
	for i in 40:
		arena._update_leaf_brush(MARK,1.82,.016)
	_check(arena._leaf_brush_tail.w == 0.0, "wake relaxes promptly when movement stops")
	arena._update_leaf_brush(MARK+Vector3(30,0,0),1.08,.016)
	_check(arena._leaf_brush_tail.w == 0.0 and is_equal_approx(arena._leaf_brush.w,1.08),
		"teleport leaves no stretched trail and crouch uses the shorter body")
	arena._update_leaf_brush(Vector3.ZERO,0.0,.016)
	_check(arena._leaf_brush == Vector4.ZERO, "no body contact in the menu")
	arena.set_environment_motion_active(true)
	arena.pulse_leaf_shot(MARK,MARK+Vector3(300,0,0))
	_check(arena._leaf_shot_origin==MARK and is_equal_approx(arena._leaf_shot_origin.distance_to(arena._leaf_shot_end),48.0),
		"world contact uses a bounded visual ray")
	arena._tick_leaf_shot(.1)
	_check(arena._leaf_shot_remaining>0.0 and arena._leaf_shot_remaining<.34,"visible recoil decays")
	arena.set_environment_motion_active(false)
	arena._tick_leaf_shot(.05)
	_check(is_zero_approx(arena._leaf_shot_remaining),"switching to a static scene cancels foliage recoil")
	arena.free()

	Catalog.apply_render_atlases()
	var world := BrushWorld.new()
	world.expansion_mode = 1
	root.add_child(world)
	var tile := world._cell(world._map(MARK))
	for x in range(-1,2):
		for y in range(-1,2):
			world._ensure_chunk(tile+Vector2i(x,y))
	var touched := 0
	var strongest := 0.0
	var roots := 0
	for entry: Dictionary in world.canopies:
		var mesh: Mesh = entry.mesh
		var a := mesh.surface_get_arrays(0)
		var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var mask: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for local: Transform3D in entry.poses:
			var tr: Transform3D = entry.holder.global_transform * local
			if tr.origin.distance_to(MARK)>18.0:
				continue
			for i in pts.size():
				var flex := _flex(pts[i],mask[i].x)
				var at: Vector3 = tr * pts[i]
				if uv[i].x < -2.9:
					var bend := _body_push(at,MARK,1.82) * flex
					touched += int(bend > .025)
					strongest = maxf(bend,strongest)
				elif mask[i].x <= 0.0:
					roots += 1
					_check(is_zero_approx(flex), "rigid bark and roots cannot react")
	_check(touched >= 4 and strongest > .085 and roots > 0,
		"authored leaves at the real report location intersect the brush: %d at up to %.3f m" % [touched,strongest])
	_check(is_zero_approx(_body_push(MARK + Vector3(.4,4,0),MARK,1.82))
		and is_zero_approx(_body_push(MARK + Vector3(2,1,0),MARK,1.82)),
		"higher fronds and neighboring trees outside the body radius stay in ambient motion")
	world.free()
	if failures == 0:
		print("CRACKSHOT LEAF BRUSH PASS: recorded canopy overlap, %d responsive leaf vertices up to %.3f m, fixed bark and roots, bounded wake" % [touched,strongest])
	quit(1 if failures > 0 else 0)
