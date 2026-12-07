extends SceneTree

const Arsenal := preload("res://scripts/arsenal.gd")
const Player := preload("res://scripts/player.gd")
const Finish := preload("res://scripts/gridline_finish.gd")
const Opalite := preload("res://scripts/gridline_opalite.gd")
const DT := 1.0/60.0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		printerr("GRIDLINE FINISH FAIL: ",label)

func _run() -> void:
	var player := Player.new()
	root.add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(player,player.camera)
	arsenal.set_process(false)
	arsenal.set_physics_process(false)
	var rig: Dictionary=arsenal._viewmodel_rigs[1]
	var tank: Node3D=rig.coolant
	var bay: Node3D=rig.chassis
	var stained := [0,0,0,0]
	for child: MeshInstance3D in bay.find_children("*","MeshInstance3D",true,false):
		var mat:=child.material_override as ShaderMaterial
		if mat==null or mat.shader!=Finish.Finish:
			continue
		var recipe:=int(mat.get_shader_parameter(&"finish_kind"))
		if recipe==1 and mat.get_shader_parameter(&"pigment")==Color("#b2372a"):
			stained[0]+=1
		if recipe==5 and mat.get_shader_parameter(&"pigment")==Color("#87482d"):
			stained[1]+=1
		if recipe==0 and float(mat.get_shader_parameter(&"roughness"))<.24:
			stained[2]+=1
		if recipe==2 and mat.get_shader_parameter(&"pigment")==Color("#c2a47d"):
			stained[3]+=1
	_expect(stained[0]==1 and stained[1]==3 and stained[2]>=12 and stained[3]>=1,"approved reddish sandalwood, three mahogany pieces, polished hardware and sand ceramic all actually bound "+str(stained))
	for slot: int in [0,2,3]:
		var sibling: Node3D=arsenal._viewmodel_rigs[slot].chassis
		for child: MeshInstance3D in sibling.find_children("*","MeshInstance3D",true,false):
			var mat:=child.material_override as ShaderMaterial
			_expect(mat==null or mat.shader!=Finish.Finish,"Gridline finish cannot leak into another weapon")
	var shell: MeshInstance3D = tank.get_node("WholeOpaliteTank")
	var liquid: RefCounted=arsenal._gridline_opalite
	_expect(shell.material_override.shader==Opalite.OpalFire and liquid._water.size()==4,"two complete vessels, each with distinct liquid surfaces")
	arsenal.select_weapon(1)
	arsenal._process(DT)
	var standard_shell: MeshInstance3D=rig.standard_coolant.get_node("WholeOpaliteTank")
	_expect(not tank.visible and standard_shell.is_visible_in_tree(),"small opal tank present before Super")
	for vessel: MeshInstance3D in [standard_shell,shell]:
		var finish := vessel.material_override as ShaderMaterial
		var body: Color = finish.get_shader_parameter(&"opal_body")
		_expect(finish.shader==Opalite.OpalFire and body==Opalite.WHITE_OPAL
			and minf(body.r,minf(body.g,body.b))>.90 and absf(body.r-body.b)<.025,
			"both shells use a near-neutral white body without losing optical fire")
		_expect(float(finish.get_shader_parameter(&"pearl_strength"))>.40,"both shells retain angle-dependent iridescence")
	_expect((standard_shell.mesh as CapsuleMesh).height<(shell.mesh as CapsuleMesh).height,"standard and Super retain distinct physical tank sizes")
	_expect(rig.coolant_home.y<-.09 and rig.coolant_home.z<-.50,"super bottle is mounted under the front rather than on the receiver")
	arsenal.super_charge = 100  # Isolated weapon transformation fixture.
	_expect(arsenal.activate_super(),"real super activation starts the coolant timer")
	for n in 60:
		arsenal._process(DT)
	_expect(tank.is_visible_in_tree() and arsenal.get_status().coolant,"normal game update deploys opal and keeps gameplay coolant")
	var active_level:float=liquid._super_water[0].get_shader_parameter(&"level")
	var standard_water:ShaderMaterial=rig.standard_coolant.get_node("ClearCoolant/InnerLiquidVolume").material_override
	var standard_level:float=standard_water.get_shader_parameter(&"level")
	var first_tick:float=arsenal.super_remaining
	arsenal.tick_timers(Arsenal.SUPER_DURATION*.43)
	arsenal._process(DT)
	var level_after:float=liquid._super_water[0].get_shader_parameter(&"level")
	_expect(arsenal.super_remaining<first_tick and level_after<active_level-.045,"real timer drains the bottle continuously without firing")
	_expect(is_equal_approx(standard_level,float(standard_water.get_shader_parameter(&"level"))),"standard bottle remains full at the original level")
	_expect(is_equal_approx(level_after,float(liquid._super_water[1].get_shader_parameter(&"level"))),"waterline and liquid body agree")
	var still: Vector2=liquid.tilt
	var position:=player.camera.global_position
	for n in 12:
		player.camera.global_position=position+Vector3(sin(float(n)*.19)*.36,0,0)
		arsenal._process(DT)
	_expect(liquid.tilt.distance_to(still)>.023,"liquid responds to motion on the true weapon mount")
	player.camera.global_position+=Vector3(20,0,0)
	arsenal._process(DT)
	_expect(liquid.tilt==Vector2.ZERO and liquid._wave==0.0,"teleport suppresses one-frame splash")
	arsenal.select_weapon(2)
	arsenal._process(DT)
	_expect(arsenal.slot==1 and liquid._seeded,"attempting to switch during the Super leaves the liquid simulation active")
	arsenal.tick_timers(arsenal.super_remaining+.01)
	arsenal.select_weapon(2)
	arsenal._process(DT)
	_expect(arsenal.slot==2 and not liquid._seeded,"switching after expiry resets fluid without standalone process")
	arsenal.select_weapon(1)
	for n in 45:
		arsenal._process(DT)
	_expect(is_zero_approx(float(liquid._super_water[0].get_shader_parameter(&"fill_visibility"))) and is_zero_approx(liquid._super_fill),"expiry leaves the super bottle empty")
	arsenal.super_charge = 100  # Isolated weapon transformation fixture.
	_expect(arsenal.activate_super(),"next normal super activation starts a new fill")
	arsenal._process(DT)
	_expect(liquid._super_fill>.98,"next real activation refills the bottle")
	arsenal.super_remaining=0.0
	for n in 45:
		arsenal._process(DT)
	_expect(not tank.visible and tank.find_children("WholeOpaliteTank*","MeshInstance3D",true,false).size()==1,"conversion expiry hides vessel without duplicating it")
	arsenal._auto_heat=1.0
	arsenal._process(DT)
	_expect(rig["gridline_heat_links"].size()==2,"both factory heated meshes retain a visible heat link")
	for link: Dictionary in rig["gridline_heat_links"]:
		_expect(float(link.skin.get_shader_parameter(&"heat_emission"))>0.0,"new finish carries actual stock thermal glow")
	var lines: Array[Dictionary]=[{"end":Vector3(0,0,-20),"life":.2,"radius":.009}]
	arsenal._queue_shot_visual(Vector3.ZERO,Vector3.FORWARD,Color.CYAN,.05,lines,0.0)
	arsenal.select_weapon(2)
	arsenal._flush_shot_visuals()
	var tracer: MeshInstance3D=arsenal.get_node("ShotTracer")
	_expect(tracer.material_override.emission==Opalite.WINE_CRIMSON and is_equal_approx(tracer.material_override.emission_energy_multiplier,Opalite.TRACER_EMISSION),"queued Gridline tracer remains wine-red even after swap")
	arsenal.select_weapon(1)
	arsenal.set_commander_reward(&"minigun")
	arsenal._queue_shot_visual(Vector3.ZERO,Vector3.FORWARD,Color.CYAN,.05,lines,0.0)
	_expect(not bool(arsenal._shot_visuals[0].gridline_optic),"earned minigun is not an energy-beam role")
	if failures==0:
		print("CRACKSHOT GRIDLINE FINISH PASS: approved materials, true deployment, slosh/reset, heat on new finish and queued tracer/reward isolation")
	quit(int(failures>0))
