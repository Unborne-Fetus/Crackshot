extends SceneTree

const BASE := preload("res://scripts/meridian_base.gd")
const SKYWAY := preload("res://scripts/meridian_racetrack.gd")
const PLAYER := preload("res://scripts/player.gd")
const GUARD := preload("res://scripts/enemy.gd")
var failures := 0

class RemnantProbe extends Node3D:
	var exterior_creature := true
	var enabled := true
	var damage := 0.0
	func aim_point() -> Vector3:
		return global_position+Vector3.UP*1.25
	func take_damage(value: float) -> void:
		damage += value

func _initialize() -> void:
	call_deferred(&"_run")

func expect(ok: bool, info: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT MERIDIAN FAIL: ",info)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _box(at: Vector3,size: Vector3) -> StaticBody3D:
	var floor := StaticBody3D.new()
	floor.position = at
	var shape := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	shape.shape = block
	floor.add_child(shape)
	root.add_child(floor)
	return floor

func _ray(base: Node3D,start: Vector3,end: Vector3) -> Dictionary:
	return base.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,1))

func _run() -> void:
	var base:=BASE.new()
	root.add_child(base)
	base.build(func():return [])
	var hub:Node3D=base._new_hub
	await _ticks(3)
	var both:Array[StringName]=[&"PortLanding",&"StarboardLanding"]
	for tag:StringName in both:
		var foot:Vector3=hub.service_anchor(tag)
		expect(not _ray(base,foot+Vector3.UP*.5,foot-Vector3.UP*.5).is_empty(),"exact supporting floor at "+str(tag))
	var below:Vector3=hub.to_global(Vector3(0,7.25,0))
	expect(_ray(base,below+Vector3.UP*.45,below-Vector3.UP*1.4).is_empty(),"no station collision illegally fills the underside air gap")
	for z:float in [91.,75.,58.]:
		var a:Vector3=hub.to_global(Vector3(91.0,12.65,z))
		var b:Vector3=hub.to_global(Vector3(91.0,16.2,z))
		expect(_ray(base,a,b).is_empty(),"arrival bay has unobstructed standing headroom at "+str(z))
	for side:float in [-1.,1.]:
		var a:Vector3=hub.to_global(Vector3(0,12.1,side*3.5))
		var b:Vector3=hub.to_global(Vector3(0,12.1,side*7.0))
		expect(not _ray(base,a,b).is_empty(),"physical glass guards both sides of suspended bridge")
	for z:float in [12.0,22.0,36.0,50.0,61.0]:
		for x:float in [-4.25,0.0,4.25]:
			var at:Vector3=base.north_ramp_at(z)+Vector3(x,0,0)
			var hit:=_ray(base,at+Vector3.UP*.25,at-Vector3.UP*.25)
			expect(not hit.is_empty() and absf((hit.position as Vector3).y-at.y)<.05,"ramp continuous through all three lane tracks "+str([x,z]))
	var anchor:Vector3=base.to_global(BASE.SPAWN_OFFSET)
	var old:Vector3=Vector3(0,lerpf(9.,-3.2,inverse_lerp(20.,65.,45.0)),45.)
	expect(base.recover_north_ramp_checkpoint(old).distance_to(anchor)<.03,"old ramp saves recover on a safe floor")
	expect(base.recover_north_ramp_checkpoint(anchor)==anchor,"new hub spawn recovery is idempotent")
	var basin:Vector3=Vector3(41.,2.,46.)
	expect(base.recover_north_ramp_checkpoint(basin)==basin,"an unrelated Basin checkpoint is not adjusted")
	for id:String in ["RampSentinelLeft","RampSentinelRight"]:
		var prop:=base.get_node_or_null(id) as Node3D
		expect(is_instance_valid(prop) and absf(prop.position.x)>BASE.RAMP_WIDTH*.5,"existing defense fixture mounts beyond travel corridor")
		expect(not prop.has_node("PitchTrunnion/LuminousEmitter"),"the cosmetic steady blue tip dot is removed")
		var spine:=prop.get_node("PitchTrunnion/MountedGridline/PersistentChassis")
		var stocked:=spine.get_node("GridlineConceptBase") as MeshInstance3D
		var converted:=spine.get_node("GridlineConceptSuper") as MeshInstance3D
		expect(converted.visible and not stocked.visible,"both ramp sentries carry the current Gridline Super visual")
		var reservoir:=false
		var gunmetal_trim:=false
		for i in converted.mesh.get_surface_count():
			var m:=converted.get_surface_override_material(i) as ShaderMaterial
			if m!=null and m.resource_name=="OpalSuper":
				reservoir=bool(m.get_shader_parameter(&"super_shell")) and float(m.get_shader_parameter(&"reservoir"))>.75
			if m!=null and m.resource_name=="Crimson":
				var tint:Color=m.get_shader_parameter(&"finish_color")
				gunmetal_trim=tint.is_equal_approx(Color("#535b61"))
		expect(gunmetal_trim,"the mounted shell uses the requested neutral gunmetal finish")
		expect(reservoir,"the new sentry visual has the actual Super opalite reservoir")
		var housing:=prop.get_node("PitchTrunnion/SentinelEmitterHousing") as AnimatableBody3D
		expect(housing.collision_layer==1 and housing.get_child_count()==4,"mount collision stays intact")

	var sweep:Dictionary=base._turrets[0]
	var pivot:Node3D=sweep["pivot"]
	var pitch:Node3D=sweep["pitch"]
	var start_yaw:=pivot.rotation.y
	var start_pitch:=pitch.rotation.x
	var count:int=sweep["pulses"]
	base.set_defense_active(true)
	for i in 38:
		base._physics_process(1.0/30.0)
	expect(absf(angle_difference(pivot.rotation.y,start_yaw))>.08 and absf(pitch.rotation.x-start_pitch)>.02,
		"nearby idle sentry uses its real swivel and head joints to look around")
	expect(sweep["pulses"]==count and not sweep["beam"].visible,"idle traversal does not discharge")
	base.set_defense_active(false)

	var canopy_start:=hub.to_global(Vector3(0,70,56))
	var canopy_end:=hub.to_global(Vector3(0,25.2,56))
	var dome:=hub.get_node("OpenSkyCircularTrack/RetractableTrackDomeBody")
	expect(_ray(base,canopy_start,canopy_end).get("collider")==dome,"the only closed roof is the current retractable dome")
	hub._update_track_dome(1.0)
	await _ticks(2)
	expect(_ray(base,canopy_start,canopy_end).is_empty(),"opening the current dome leaves no legacy hangar above the raceway")
	hub._update_track_dome(0.0)
	base.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT MERIDIAN PASS: suspended replacement, solid windows, connected ramp and saved approach")
	quit(int(failures>0))
