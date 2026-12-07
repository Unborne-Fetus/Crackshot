extends SceneTree
## Headless witness: locate the actual Windows skyline at the marked camera heading.
const World := preload("res://scripts/open_world.gd")
func _initialize() -> void:
	call_deferred("_run")
func _inside_finish(q: Vector3) -> bool:
	var shoulder := (Vector2(q.x,q.z)-Vector2(745.0,-7090.0))/Vector2(290.0,258.0)
	return q.y>160.0 and shoulder.length_squared()<1.0

func _run() -> void:
	var world := World.new()
	world.expansion_mode=1
	root.add_child(world)
	var from := Vector3(22.44,23.28,-6040.87)+Vector3.UP*1.65
	var heading := deg_to_rad(-33.9)
	var center := Vector3.ZERO
	for u: float in [-15.0,-5.0,0.0,5.0,15.0]:
		var f := Vector3(sin(-heading + deg_to_rad(u)),0.,-cos(-heading + deg_to_rad(u)))
		var best_pitch := -90.0
		var best_point := Vector3.ZERO
		for d in range(25,2501,8):
			var q := from+f*d
			q.y=world._rendered_height(world._map(q))
			var angle := rad_to_deg(atan2(q.y-from.y,d))
			if angle>best_pitch and d>40:
				best_pitch=angle
				best_point=q
		assert(_inside_finish(best_point)==(absf(u)<=5.0),
			"Reported summit should be inside the finish; flanking high country should not be")
		if u==0.0:
			center=best_point
			assert(best_pitch>17.0 and best_pitch<20.0)
	assert(center.y>455.0 and center.y<485.0)
	assert(not _inside_finish(Vector3(center.x,145.0,center.z)))
	assert(world._terrain_mat.shader.code.contains("uniform float north_peak_crust"))
	print("CRACKSHOT NORTH PEAK SIGHTLINE PASS: reported Windows camera sees ",center,
		"; neighboring skylines and lowlands outside authored finish")
	world.queue_free()
	await process_frame
	quit()
