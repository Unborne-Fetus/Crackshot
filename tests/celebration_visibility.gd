extends SceneTree

const Beacons := preload("res://scripts/party_settlement_beacons.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		printerr("CELEBRATION VISIBILITY FAIL: ",reason)

func _run() -> void:
	var remote := Beacons.new()
	root.add_child(remote)
	var points: Array[Vector3] = [Vector3(20,8,30),Vector3(-40,8,-30)]
	var ship_points: Array[Vector3] = [Vector3(0,15,0),Vector3(8,15,0)]
	remote.build(points,ship_points)
	check(remote.celebrations.size()==2 and remote.meridian_celebrations.size()==2,"all four fixtures are built")
	for cycle in 4:
		# Exercise every phase of four pattern rotations. The production
		# shader discards the tail; every other phase must stay submitted.
		for step in 100:
			remote.sweep=(float(cycle)+float(step)*.01)*Beacons.CYCLE_SECONDS
			remote.tick(.2,1.0,.0001,1700.0)
			for group: int in 2:
				var displays: Array[MeshInstance3D] = remote.celebrations if group==0 else remote.meridian_celebrations
				var offset := 0.0 if group==0 else .04
				var stride := .19 if group==0 else 1.0/3.0
				for i in displays.size():
					var display := displays[i]
					var slot := remote.sweep/Beacons.CYCLE_SECONDS+offset+float(i)*stride
					var flight := fposmod(slot,1.0)
					var mat := display.material_override as ShaderMaterial
					var launch := points[i] if group==0 else ship_points[i]
					var height := Beacons.SETTLEMENT_BURST_HEIGHT if group==0 else Beacons.MERIDIAN_BURST_HEIGHT
					var climb := clampf(flight/Beacons.FLIGHT_END,0.0,1.0)
					var rise := 1.0-(1.0-climb)*(1.0-climb)
					var expected := launch+Vector3.UP*(8.0+height*lerpf(.87,1.13,float(posmod(i+floori(slot)*2,5))*.25)*rise)
					check(display.position.is_equal_approx(expected),"cached transform matches uncached reference at every phase")
					check(display.visible==(flight<Beacons.BURST_VISIBLE_END),"visibility follows exact shader tail")
					check(is_equal_approx(float(mat.get_shader_parameter("progress")),flight),"animation advances through invisible phases")
					check(int(mat.get_shader_parameter("burst_style"))==posmod(i+floori(slot),4),"pattern rotates correctly")
			for i in remote.beams.size():
				var direction := remote.beams[i].basis.y
				check(remote.beams[i].position.is_equal_approx(remote.origins[i]+direction*Beacons.HEIGHT*.5),"combined beam transform keeps its original anchor")
				check(remote.heads[i].basis.is_equal_approx(remote.beams[i].basis),"head matches beam orientation")
	remote.sweep=.7*Beacons.CYCLE_SECONDS
	remote.tick(.2,1.0,.001,1700.0)
	var settled := remote.celebrations[0].position
	remote.tick(.2,1.0,.1,1700.0)
	check(remote.celebrations[0].position==settled,"settled transform remains stable")
	remote.sweep=.1*Beacons.CYCLE_SECONDS
	remote.tick(.2,1.0,.001,1700.0)
	check(remote.celebrations[0].position.y<settled.y,"same-volley backward seek restores rising position")
	remote.sweep=.7*Beacons.CYCLE_SECONDS
	remote.tick(.2,1.0,.001,1700.0)
	check(remote.celebrations[0].position==settled,"settled cache invalidates after rising phase")
	remote.tick(.2,0.0,.1,1700.0)
	for display: MeshInstance3D in remote.celebrations+remote.meridian_celebrations:
		check(not display.visible,"all decorative bursts stop")
	remote.tick(.2,1.0,.1,1700.0)
	check(remote.celebrations[0].visible and remote.celebrations[0].position.y<settled.y,"fresh activation restores visible ascent")
	remote.free()
	if failures==0:
		print("CRACKSHOT CELEBRATION VISIBILITY PASS: all four patterns and both fixture groups, exact hidden tail, stable settled transform and restart")
	quit(int(failures>0))
