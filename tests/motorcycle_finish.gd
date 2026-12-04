extends SceneTree
## Compare factory and coated actual bike rigs; profile geometry must remain identical across finishes.
const Bike := preload("res://scripts/motorcycle_presentation.gd")
var faults:=0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,reason:String) -> void:
	if not ok:
		faults+=1
		printerr("CRACKSHOT MOTORCYCLE FINISH FAIL: ",reason)

func _parts(node:Node,to:Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		to.append(node)
	for child: Node in node.get_children():
		_parts(child,to)

func _run() -> void:
	var stock:=Bike.new()
	stock.use_sugilite_finish=false
	var dressed:=Bike.new()
	root.add_child(stock)
	root.add_child(dressed)
	var a:Array[MeshInstance3D]=[]
	var b:Array[MeshInstance3D]=[]
	_parts(stock._assembly,a)
	_parts(dressed._assembly,b)
	_check(a.size()==b.size(),"no geometry nodes added or removed")
	var stone:=0
	var copper:=0
	var wood:=0
	for i in mini(a.size(),b.size()):
		var old:=a[i];var preview:=b[i]
		var label:=String(preview.name)
		_check(old.name==preview.name and old.transform.is_equal_approx(preview.transform)
			and old.mesh.get_aabb().is_equal_approx(preview.mesh.get_aabb()),"same mesh and pose "+label)
		var mat:=preview.material_override as ShaderMaterial
		var prior:=old.material_override as StandardMaterial3D
		if mat!=null and mat.shader==Bike.CHASSIS_FINISH:
			if mat.get_shader_parameter(&"sugilite")==true:
				stone+=1
				_check(label in ["FuelTank","TailFairing"] or label.begins_with("ContouredMudguard") or label.begins_with("SugiliteSideCover"),
					"sugilite only covers former colored body panels, not "+label)
				_check(float(mat.get_shader_parameter(&"polish_roughness"))<.26,
					"the stone is polished, not an emissive decal")
			else:
				copper+=1
				_check(label!="RearViewGlass" and not label.begins_with("Dial"),
					"mirror glass and the gauge face stay readable")
		elif mat!=null and mat.shader==Bike.ROSEWOOD:
			wood+=1
			_check(label=="RosewoodSaddlePan" or label.begins_with("RosewoodSidePlate")
				or label.begins_with("RosewoodTankPlate") or label.begins_with("RosewoodTailPlate")
				or ("Sleeve" in label and label.begins_with("Rosewood")),
				"rosewood covers pan and inset geometry only, never the seat upholstery")
		elif prior!=null:
			var after:=preview.material_override as StandardMaterial3D
			_check(after!=null and after.albedo_color.is_equal_approx(prior.albedo_color)
				and after.emission.is_equal_approx(prior.emission)
				and is_equal_approx(after.emission_energy_multiplier,prior.emission_energy_multiplier),
				"all remaining nonmetal surfaces including tire, tread, rider, lights and gauge remain original")
	_check(wood==16,"original wood pan, six raised body plates and nine clamshell sleeves")
	for reference in ["RosewoodTankPlate","RosewoodTailPlate","RosewoodSidePlate","RosewoodCrossSleeve"]:
		var fitted := dressed.find_child(reference,true,false) as MeshInstance3D
		_check(fitted!=null and fitted.mesh.get_aabb().size.x>0.009 and
			fitted.mesh.get_faces().size()>70,"modeled bevel and thickness: "+reference)
	var finished_tank := dressed._assembly.get_node("FuelTank") as MeshInstance3D
	var finished_tail := dressed._assembly.get_node("TailFairing") as MeshInstance3D
	_check(finished_tank.mesh.get_surface_count()==1 and finished_tail.mesh.get_surface_count()==1 and
		finished_tank.material_override.get_shader_parameter(&"sugilite")==true and
		finished_tail.material_override.get_shader_parameter(&"sugilite")==true,
		"the complete original purple shells remain below actual mounted parts")
	_check(dressed.find_child("HandlebarCross",true,false).material_override.shader!=Bike.ROSEWOOD,
		"the actual handlebar is retained beneath the wood clamshells")
	_check(stone==6 and copper>=80,"exact six bobber panels and exposed copper steel (%d/%d)" % [stone,copper])
	_check(dressed.find_children("*","CollisionObject3D",true,false).is_empty(),"presentation adds no physical elements")
	_check(dressed._front_rim.global_position.is_equal_approx(Vector3(0,.333,-1.57)) and
		dressed._rear_rim.global_position.is_equal_approx(Vector3(0,.334,.81)),
		"art-only axles move along length while preserving exact heights")
	var cosmetic_wheelbase: float = dressed._rear_rim.global_position.z-dressed._front_rim.global_position.z
	_check(cosmetic_wheelbase/1.92>=1.22 and cosmetic_wheelbase/1.92<=1.25,
		"low cruiser art has roughly 24 percent longer wheelbase")
	_check(dressed._fork.position.is_equal_approx(Vector3(0,1.06,-.90)) and
		dressed.find_child("LeftGripContact",true,false).position.is_equal_approx(Vector3(-.3978,.2026,.1181)),
		"exact previous fork pivot and rider grip position")
	_check(dressed.find_children("VeeCylinderBarrel*","MeshInstance3D",true,false).size()==2 and
		dressed.find_children("VeeCoolingFin*","MeshInstance3D",true,false).size()==10 and
		dressed.find_children("TwinExhaustRing*","MeshInstance3D",true,false).size()==2,
		"two distinct finned cylinders and twin axle-length exhausts")
	var tank: MeshInstance3D = dressed._assembly.get_node("FuelTank")
	var seat: MeshInstance3D = dressed._assembly.get_node("RiderSaddle")
	var support: MeshInstance3D = dressed._assembly.get_node("RosewoodSaddlePan")
	_check(seat.material_override is StandardMaterial3D and
		support.material_override.shader==Bike.ROSEWOOD and
		support.mesh.get_aabb().end.y<seat.mesh.get_aabb().end.y,
		"original leather is still the rider contact surface over the wooden pan")
	_check(tank.mesh.get_aabb().end.y>=1.35 and seat.mesh.get_aabb().end.y<=1.012,
		"bulked teardrop tank reads clearly above the low solo seat")
	_check(tank.mesh.get_aabb().size.x>=.60 and tank.mesh.get_aabb().size.z>=1.01,
		"wide tank retains its strength while carrying the longer low profile")
	_check(is_equal_approx(Bike.PLAYER.MOTORCYCLE_SPEED,71.5264) and
		is_equal_approx(Bike.PLAYER.MOTORCYCLE_STEERING,2.1),
		"gameplay speed and steering are independent from cosmetic wheelbase")
	for pair: Array in [[dressed._front_rim,.333,.204],[dressed._rear_rim,.334,.253]]:
		var tire: MeshInstance3D = pair[0].get_node("RubberTire")
		var torus: TorusMesh = tire.mesh
		_check(is_equal_approx(torus.outer_radius,float(pair[1])) and
			is_equal_approx((torus.outer_radius-torus.inner_radius)*tire.scale.y,float(pair[2])),
			"wider cosmetic tire with the exact earlier rolling radius")
	for part: MeshInstance3D in dressed.find_children("TwinExhaust","MeshInstance3D",true,false):
		var shape: CylinderMesh = part.mesh
		_check(shape.top_radius>=.060 and shape.bottom_radius>=.058,"heavier dual exhaust")
	_check(dressed.find_children("CastSpokeFork*","MeshInstance3D",true,false).size()==14,
		"split cast wheel spokes remain intentional")
	_check(dressed._speed_display.text==stock._speed_display.text and dressed._mirrors.size()==stock._mirrors.size(),
		"same readout and mirror setup")
	for bike: Node3D in [stock,dressed]:
		bike.set_mirrors_enabled(false)
		bike.set_mounted(true,false)
		for _i in 12:
			bike.update_ride(1./60.,.85,.7,.6,false)
	_check(dressed._fork.transform.is_equal_approx(stock._fork.transform) and
		dressed._front_rim.transform.is_equal_approx(stock._front_rim.transform) and
		dressed._rear_rim.transform.is_equal_approx(stock._rear_rim.transform) and
		dressed._speed_display.text==stock._speed_display.text,"identical steering, wheel motion and speed gauge")
	stock.free()
	dressed.free()
	if faults==0:
		print("CRACKSHOT MOTORCYCLE FINISH PASS: ",stone," existing body panels, ",copper,
			" metal parts; bobber profile, unchanged control contacts, gauges and lights")
	quit(int(faults!=0))
