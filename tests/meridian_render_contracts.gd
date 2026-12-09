extends SceneTree
const ARENA := preload("res://scripts/arena.gd")
const TWIN_KEELS := preload("res://scripts/meridian_twin_keels.gd")
var problems:=0
func _require(ok:bool,message:String) -> void:
	if not ok:
		problems+=1
		printerr("MERIDIAN RENDER CONTRACT FAIL: ",message)
func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func _sample(a:Image,b:Image) -> Vector2i:
	if a==null or b==null or a.is_empty() or a.get_size()!=b.get_size():
		return Vector2i.ZERO
	var hits:=Vector2i()
	for y in range(14,a.get_height()-14,3):
		for x in range(16,a.get_width()-16,3):
			var pixel:=a.get_pixel(x,y)-b.get_pixel(x,y)
			var delta:=absf(pixel.r)+absf(pixel.g)+absf(pixel.b)
			hits.x+=int(delta>.027)
			hits.y+=int(delta<.005)
	return hits
func _darkened_samples(original: Image,darkened: Image) -> Vector2i:
	if original==null or darkened==null or original.get_size()!=darkened.get_size():
		return Vector2i.ZERO
	var samples := Vector2i.ZERO
	for y in range(20,original.get_height()-20,4):
		for x in range(20,original.get_width()-20,4):
			var a := original.get_pixel(x,y).get_luminance()
			var b := darkened.get_pixel(x,y).get_luminance()
			samples.x+=int(a-b>.022)
			samples.y+=int(absf(a-b)<.009)
	return samples

func _mode(mode:String,out:String,prefix:String) -> void:
	var arena:=ARENA.new()
	root.add_child(arena)
	arena.build()
	var base:Node3D=arena.open_world.base
	var hub:Node3D=base._new_hub
	var render:=DisplayServer.get_name()!="headless"
	var guides:=hub.get_node("KeelRouteGuideLenses")
	var panel:ShaderMaterial=base._materials[&"wall_steel"]
	var deck:ShaderMaterial=base._materials[&"deck"]
	var cladding:ShaderMaterial=base._materials[&"cladding"]
	var trim:ShaderMaterial=base._materials[&"trim"]
	var dark:ShaderMaterial=base._materials[&"dark"]
	var lens:StandardMaterial3D=base._materials[&"floor_guide_amber"]
	var actual:Array[Array]=[
		["PortKeel/FlightDeck",deck],["StarboardKeel/ChamferedPlating",panel],
		["StarboardPanoramicMuseum/ContinuousMuseumRoof",cladding],
		["OpenSkyCircularTrack/OutsideTrackBarrier",trim],["PortKeel/RecessedDeckRim",dark]
	]
	var comparison: Array[ShaderMaterial] = [panel,deck,cladding,trim,dark]
	if mode in ["unified","finish"]:
		var fresh := TWIN_KEELS.new()
		root.add_child(fresh)
		for side: String in ["PortKeel","StarboardKeel"]:
			var fallback: StandardMaterial3D = fresh.get_node(side+"/ChamferedPlating").material_override
			var walking: StandardMaterial3D = fresh.get_node(side+"/FlightDeck").material_override
			_require(fallback.albedo_color.get_luminance()<.30
				and walking.albedo_color.get_luminance()>.55,"cold hull is charcoal but the flight deck is uncoated: "+side)
		fresh.free()
		var bridge_deck := hub.get_node_or_null("SkybridgeBelowTrack/BridgeDeck") as MeshInstance3D
		_require(bridge_deck!=null and bridge_deck.material_override==deck,"skybridge uses the same walking finish as both flight decks")
		var seen:Dictionary={}
		for i in actual.size():
			var mesh:=hub.get_node_or_null(actual[i][0]) as MeshInstance3D
			var finish:ShaderMaterial=actual[i][1]
			var code:Vector3=finish.get_shader_parameter(&"station_steel_finish")
			var bound := mesh.material_override as ShaderMaterial if mesh!=null else null
			_require(bound!=null and bound.shader==finish.shader
				and bound.get_shader_parameter(&"station_steel_finish")==code
				and bound.get_shader_parameter(&"station_finish_detail"),"live finish is bound to "+actual[i][0])
			_require(bound!=null and (bound.get_shader_parameter(&"station_exterior_charcoal")==true)==(i>0)
				and (bound!=finish)==(i>0),"charcoal binds only to the outer silhouette: "+actual[i][0])
			if bound!=null and bound not in comparison:
				comparison.append(bound)
			_require(not seen.has(code.z),"each finish has a distinct recipe")
			seen[code.z]=true
		# Assert broad silhouette coverage, plus witnesses for unaffected
		# finishes and glass. For the primitive dark parts, compare their
		# actual authored material, not an inferred function or flag.
		for path: String in [
			"PortKeel/ShadowChine", "StarboardKeel/ShadowChine", "PortKeel/ChamferedPlating",
			"StarboardKeel/ThrusterHousing", "StarboardArrival/RecessedPortalLintel",
			"StarboardArrival/IntegratedBowOverhang", "StarboardArrival/IntegratedBowSoffit",
			"StarboardArrival/ArrivalRampSoffit", "CoveredMuseumAtriumWalk/GalleryWalkCanopy",
			"OpenSkyCircularTrack/StructuralRaceBowl", "OpenSkyCircularTrack/StructuralRaceBowlUnderside",
			"ContinuousPortRoofAndGlazedTrainingElevation/PortFlushUpperDeck",
			"SkybridgeBelowTrack/BridgeRoof", "OpenSkyCircularTrack/OutsideTrackBarrierReverse"
		]:
			var mesh := hub.get_node_or_null(path) as MeshInstance3D
			var material := mesh.material_override if mesh!=null else null
			var toned: bool = (material.get_shader_parameter(&"station_exterior_charcoal")==true) if material is ShaderMaterial else (
				material is StandardMaterial3D and material.albedo_color.get_luminance()<.18 and material.roughness>=.43)
			_require(toned,"actual outer surface dark on every viewing route: "+path)
		var port_rails := hub.get_node("ContinuousPortRoofAndGlazedTrainingElevation")
		var outboard_coat := (port_rails.get_node("IntegratedOutboardBrow") as MeshInstance3D).material_override as ShaderMaterial
		_require(outboard_coat!=null and outboard_coat.get_shader_parameter(&"station_exterior_charcoal")==true,
			"joined outboard rails use the original charcoal finish")
		for wing: String in ["PortSternInner","PortSternOuter","IntegratedOutboard","PortBow"]:
			for channel: String in ["Brow","Sill"]:
				var m := port_rails.get_node_or_null(wing+channel) as MeshInstance3D
				_require(m!=null and m.material_override==outboard_coat,"same finish continues around each rail miter: "+wing+channel)
		var clear_port := port_rails.get_node("IntegratedOutboardTrainingGlass") as MeshInstance3D
		_require(clear_port.material_override==hub._sheet_glass
			and hub._sheet_glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"port rails do not darken the actual window")
		for path: String in ["StarboardArrival/SlopingArrivalLane","SkybridgeBelowTrack/BridgeDeck","OpenSkyCircularTrack/ContinuousRingRoad","StarboardPanoramicMuseum/MuseumEndGlass","CoveredMuseumAtriumWalk/OutboardDiagonalReturn","CoveredMuseumAtriumWalk/InboardDiagonalReturn"]:
			var mesh := hub.get_node_or_null(path) as MeshInstance3D
			var material := mesh.material_override if mesh!=null else null
			_require(material!=null and (not material is ShaderMaterial or not (material.get_shader_parameter(&"station_exterior_charcoal")==true)),
				"walking/driving and glazing finishes are unchanged: "+path)
	if mode=="floor":
		var count:=0
		for n:Node in guides.get_children():
			if n is MeshInstance3D and n.material_override==lens:
				count+=1
				_require((n.mesh as BoxMesh).size.y<.04 and n.position.y<11.04,"lens physically recessed into new deck")
		_require(count==8,"eight real route guide strips")
		for finish:ShaderMaterial in base._atrium_steel_materials:
			_require(is_equal_approx(float(finish.get_shader_parameter(&"station_boundary_blend")),.30),"new route still uses the current room-edge blend")
			_require(finish.shader.code.contains("station_weight*(reflected") and finish.shader.code.contains("mix(underlying_albedo,ALBEDO,station_weight)"),"material and reflection both fade across each room boundary")
			_require(finish.shader.code.contains("return exp(-x*x);") and finish.shader.code.contains("gaussian((abs(hit.x)-16.2)") and not finish.shader.code.contains("pow((abs(hit.x)-16.2)"),"signed window reflection distances use defined Gaussian math")
		base.set_atrium_night(0.0)
		_require(lens.emission_energy_multiplier<.01,"no amber glow during the day")
		base.set_atrium_night(1.0)
		_require(lens.emission_energy_multiplier>.7,"night reveals the actual low amber guidance")
		for phase:float in [0.0,.25,.5,.75,1.0,0.0]:
			hub.set_cabin_night(phase)
			_require(is_zero_approx(float(hub._cabin_floor_finish.get_shader_parameter(&"powered_strip"))),"cabin floor itself never glows")
			_require(is_equal_approx(float(hub._cabin_floor_strip.get_shader_parameter(&"strip_gain")),lerpf(.40,.30,smoothstep(0.0,1.0,phase))),"dim cabin floor lenses interpolate across day/night")
			_require(is_equal_approx(float(hub._cabin_side_finish.get_shader_parameter(&"strip_gain")),1.0),"side lamps remain independent from dimmed floor strips")
		for suffix:String in ["Left","Right"]:
			var strip:MeshInstance3D=hub._lift.get_node("FloorGlow"+suffix)
			_require(strip.material_override==hub._cabin_floor_strip and (strip.mesh as BoxMesh).size.x<.131,"only two narrow floor strips have powered cabin shading")
	if render and problems==0:
		var camera:=Camera3D.new()
		camera.fov=59.0
		camera.far=2450.0
		root.add_child(camera)
		camera.make_current()
		root.size=Vector2i(960,540)
		var save_dir:=ProjectSettings.globalize_path(out)
		_require(DirAccess.make_dir_recursive_absolute(save_dir)==OK,"output capture directory")
		var shots:Array=[
			["01-deck",Vector3(89,12.5,58),Vector3(88,11.01,49)],
			["02-wall",Vector3(123,9.1,47),Vector3(114,9.7,44)],
			["03-honed-roof",Vector3(122,55,-22),Vector3(93,22.1,-22)]
		] if mode=="finish" else [
			["01-arrival",Vector3(94,12.9,69),Vector3(95.04,11.02,58)],
			["02-training",Vector3(-83,13.8,37),Vector3(-102,14.3,38)],
			["03-museum",Vector3(91,13.5,30),Vector3(100,15.5,-12)]
		]
		for shot:Array in shots:
			camera.position=hub.to_global(shot[1])
			camera.look_at(hub.to_global(shot[2]))
			var before:Image
			var after:Image
			if mode=="finish":
				for material:ShaderMaterial in comparison:
					material.set_shader_parameter(&"station_finish_detail",false)
				before=await _frame()
				for material:ShaderMaterial in comparison:
					material.set_shader_parameter(&"station_finish_detail",true)
				after=await _frame()
				var dif:=_sample(before,after)
				_require(dif.x>100 and dif.y>500,"actual finish contrast and control pixels "+shot[0]+" "+str(dif))
				if shot[0] in ["02-wall","03-honed-roof"]:
					var exterior: Array[ShaderMaterial] = []
					for material:ShaderMaterial in comparison:
						if material.get_shader_parameter(&"station_exterior_charcoal"):
							exterior.append(material)
							material.set_shader_parameter(&"station_exterior_charcoal",false)
					var uncoated := await _frame()
					for material:ShaderMaterial in exterior:
						material.set_shader_parameter(&"station_exterior_charcoal",true)
					var toned := await _frame()
					var witness := _darkened_samples(uncoated,toned)
					_require(witness.x>=28 and witness.y>=500,
						"charcoal lowers exterior lightness while retaining surrounding control pixels: "+shot[0]+" "+str(witness))
					_require(uncoated.save_png(out+shot[0]+"-uncoated.png")==OK
						and toned.save_png(out+shot[0]+"-charcoal.png")==OK,"capture the actual outer finish from "+shot[0])
			else:
				base.set_atrium_night(0.0)
				before=await _frame()
				base.set_atrium_night(1.0)
				after=await _frame()
				var dif:=_sample(before,after)
				_require(dif.x>100,"warm lighting is visible in the actual "+shot[0]+" "+str(dif))
			_require(before.save_png(out+shot[0]+"-day.png")==OK and after.save_png(out+shot[0]+"-finish.png")==OK,"write actual day and comparison frames for "+shot[0])
		if mode=="floor":
			camera.position=hub._lift.to_global(Vector3(0,1.69,.65))
			camera.look_at(hub._lift.to_global(Vector3(0,.25,-.65)))
			hub.set_cabin_night(0.0)
			var cabin_day:=await _frame()
			hub.set_cabin_night(1.0)
			var cabin_night:=await _frame()
			_require(cabin_day.save_png(out+"06-cabin-floor-day.png")==OK and cabin_night.save_png(out+"07-cabin-floor-night.png")==OK,"actual lift focus captures show both phases")
		camera.queue_free()
	arena.queue_free()
	await process_frame
	if problems==0:
		print("CRACKSHOT "+prefix+" PASS ("+("Compatibility" if render else "headless")+")")
	quit(int(problems>0))
