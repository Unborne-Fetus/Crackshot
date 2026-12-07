extends SceneTree
const Game := preload("res://main.tscn")
const Optics := preload("res://scripts/field_binoculars.gd")
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,note: String) -> void:
	if not ok:
		bad+=1
		printerr("BINOCULARS FAIL: "+note)

func key(game:Node,code:Key, pressed: bool = true) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=pressed
	game._input(e)

func scroll(game: Node, button: MouseButton, pressed: bool = true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	game._input(e)

func _check_specimen() -> void:
	var museum := Optics.specimen_model()
	var held := Optics.lowered_model()
	var held_specimen := held.get_node("BinocularSpecimen") as Node3D
	check(museum.get_child_count()==14 and held_specimen.get_child_count()==14,"both views share the complete rounded binocular design")
	for side: String in ["Left","Right"]:
		var tube := museum.get_node("OpticsTube"+side) as MeshInstance3D
		var rim := museum.get_node("OpticsObjectiveRim"+side) as MeshInstance3D
		var front := museum.get_node("OpticsFrontGlass"+side) as MeshInstance3D
		var rear := museum.get_node("OpticsRearGlass"+side) as MeshInstance3D
		var cup := museum.get_node("OpticsEyeCup"+side) as MeshInstance3D
		var copper := tube.material_override as StandardMaterial3D
		check(tube.mesh is CylinderMesh and rim.mesh is ArrayMesh and cup.mesh is ArrayMesh,"restored tube and hollow rims are round")
		for pair:Array in [[rim,front],[cup,rear]]:
			var housing:MeshInstance3D=pair[0]
			var lens_part:MeshInstance3D=pair[1]
			var ring_bounds:AABB=housing.transform*housing.get_aabb()
			var lens_bounds:AABB=lens_part.transform*lens_part.get_aabb()
			check(lens_bounds.position.x>ring_bounds.position.x and lens_bounds.end.x<ring_bounds.end.x,"optical glass is seated inside its housing")
			var minimum_radius:=INF
			for vertex:Vector3 in housing.mesh.get_faces():
				minimum_radius=minf(minimum_radius,Vector2(vertex.x,vertex.z).length())
			check(minimum_radius>.12 and minimum_radius<.16,"ring has an open central aperture rather than a solid cap")
			var faces:PackedVector3Array=housing.mesh.get_faces()
			check(faces.size()==24*24,"each annular segment has four complete quadrilateral faces")
			for k in range(0,faces.size(),3):
				var a:=faces[k]
				var b:=faces[k+1]
				var c:=faces[k+2]
				var normal:Vector3=(c-a).cross(b-a).normalized()
				var center:Vector3=(a+b+c)/3.0
				var radial:=Vector3(center.x,0,center.z).normalized()
				var face_group:int=(k%24)/6
				var expected:Vector3=radial if face_group==0 else (-radial if face_group==1 else (Vector3.UP if face_group==2 else Vector3.DOWN))
				check(normal.dot(expected)>.98,"ring face winding points toward its visible side")
			var arrays:Array=housing.mesh.surface_get_arrays(0)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			check(normals.size()==vertices.size(),"all ring vertices carry authored normals")
			for k in mini(vertices.size(),normals.size()):
				var radial:=Vector3(vertices[k].x,0,vertices[k].z).normalized()
				var face_group:int=(k%24)/6
				var taper:float=.005/.11 if housing==cup else 0.0
				var expected:Vector3=(radial+Vector3.UP*taper).normalized() if face_group==0 else (-radial if face_group==1 else (Vector3.UP if face_group==2 else Vector3.DOWN))
				check(normals[k].dot(expected)>.999,"curved walls remain smooth and flat shoulders retain crisp normals")
		check(copper.metallic>=.8 and copper.roughness<=.3 and copper.albedo_color.r>copper.albedo_color.g and copper.albedo_color.g>copper.albedo_color.b,"body uses a warm polished metal finish")
		check(front.position.x<tube.position.x and rear.position.x>tube.position.x,"distinct front and rear lenses face their respective ends")
		check(absf(tube.basis.y.dot(Vector3.RIGHT))>.999,"barrel axis follows the original exhibit alignment")
	for node: Node in museum.get_children():
		var part := node as MeshInstance3D
		var twin := held_specimen.get_node(NodePath(part.name)) as MeshInstance3D
		check(twin.mesh==part.mesh and twin.material_override==part.material_override and twin.transform.is_equal_approx(part.transform),"held and museum views share geometry, material and part alignment")
	check(held_specimen.scale.is_equal_approx(Vector3.ONE*.19),"original held model scale is preserved")
	museum.free()
	held.free()

func _check_caption_layout() -> void:
	var font := ThemeDB.fallback_font
	var full := "OBSERVATION   50×   CLICK / SCROLL / Z ZOOM • H STOW"
	for size:Vector2 in [Vector2(1920,1080),Vector2(640,360),Vector2(320,180),Vector2(180,110)]:
		var radius := Optics.lens_radius(size,font)
		var authored := minf(size.x*.5*.67,size.y*.5*.74)
		check(radius>0.0 and radius<=authored and radius>=authored*.5,"caption reservation preserves a usable optical view")
		if size.y>=360.0:
			check(is_equal_approx(radius,authored),"ordinary display retains original lens dimensions")
		var layout := Optics.caption_layout(size,radius,full,font)
		check(not layout.is_empty(),"optic magnification caption fits compact viewport "+str(size))
		if layout.is_empty():
			continue
		var extent := font.get_string_size(layout.text,HORIZONTAL_ALIGNMENT_LEFT,-1,layout.font_size)
		check(extent.x<=layout.width and layout.position.x+layout.width<=size.x,"caption remains inside horizontal bounds")
		check(layout.position.y-font.get_ascent(layout.font_size)>=size.y*.5+radius and layout.position.y+font.get_descent(layout.font_size)<=size.y,"caption stays in the lower strip without clipping")
		check(String(layout.text).contains("50×"),"compact fallback preserves magnification")
	check(Optics.caption_layout(Vector2(10,10),3.0,full,font).is_empty(),"unusable viewport omits caption safely")

func _run() -> void:
	_check_specimen()
	_check_caption_layout()
	var game:=Game.instantiate()
	game.campaign_save_path="user://optics_campaign.cfg"
	game.reward_save_path="user://optics_rewards.cfg"
	root.add_child(game)
	for i in 3:
		await process_frame
	game._start(false)
	for i in 18:
		await process_frame
	check(game._can_use_binoculars(),"field equipment is available without unlock")
	var old_rifle: int=game.rifle_zoom_index
	var old_slot: int=game.arsenal.slot
	key(game,KEY_H)
	check(game._binoculars_active and game.arsenal.observing and not game.arsenal._view.visible
		and game.arsenal.input_suspended and not game.aimed,"H raises optics and hides all held weapon art")
	var start: float=game.player.aim_fov
	check(is_equal_approx(start,Optics.fov(game.player.base_fov,0)),"first mode uses 3x field of view")
	key(game,KEY_Z)
	check(game.player.aim_fov<start and game.rifle_zoom_index==old_rifle,"Z cycles independent optics, not the rifle")
	scroll(game,MOUSE_BUTTON_WHEEL_UP)
	check(Optics.MAGNIFICATIONS[game._binoculars_step]==9.0 and game.arsenal.slot==old_slot,
		"wheel up zooms in without switching weapon or stowing optics")
	scroll(game,MOUSE_BUTTON_WHEEL_DOWN,false)
	check(Optics.MAGNIFICATIONS[game._binoculars_step]==9.0,"mouse wheel release does not add a notch")
	scroll(game,MOUSE_BUTTON_WHEEL_DOWN)
	check(Optics.MAGNIFICATIONS[game._binoculars_step]==6.0,"wheel down zooms out one notch")
	scroll(game,MOUSE_BUTTON_LEFT)
	check(Optics.MAGNIFICATIONS[game._binoculars_step]==9.0 and game._binoculars_active,"left click increases independent optic magnification")
	scroll(game,MOUSE_BUTTON_LEFT,false)
	check(Optics.MAGNIFICATIONS[game._binoculars_step]==9.0,"release does not repeat zoom")
	scroll(game,MOUSE_BUTTON_RIGHT)
	check(Optics.MAGNIFICATIONS[game._binoculars_step]==6.0 and game._binoculars_active,"right click decreases optic magnification")
	var previous := game.player.aim_fov as float
	for i in range(2,Optics.MAGNIFICATIONS.size()):
		scroll(game,MOUSE_BUTTON_WHEEL_UP)
		check(game.player.aim_fov<previous,"every higher notch narrows the field further")
		previous = game.player.aim_fov
	for i in 3:
		scroll(game,MOUSE_BUTTON_WHEEL_UP)
	check(game._binoculars_active and Optics.MAGNIFICATIONS[game._binoculars_step]==50.0,"scroll clamps at 50x rather than cycling")
	game.player._update_camera(1.0/60.0)
	game.player._process(2.0)
	var lens_fov: float = game.player.camera.fov
	var rendered_power := tan(deg_to_rad(game.player.base_fov*0.5))/tan(deg_to_rad(lens_fov*0.5))
	check(lens_fov<2.0 and absf(rendered_power-50.0)<0.05,"camera renders a true 50x, below the weapon FOV floor")
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(100.0,0.0)
	var before_yaw: float = game.player.rotation.y
	game.player._apply_mouse_motion(motion)
	var look_scale: float = absf(wrapf(game.player.rotation.y-before_yaw,-PI,PI))/(100.0*game.player.look_sensitivity)
	check(absf(look_scale-.02)<0.0001,"50x mouse panning scales with the lens for controllable observation")
	key(game,KEY_Z)
	check(Optics.MAGNIFICATIONS[game._binoculars_step]==3.0,"Z and the shared touch button still cycle from 50x back to 3x")
	scroll(game,MOUSE_BUTTON_WHEEL_DOWN)
	check(Optics.MAGNIFICATIONS[game._binoculars_step]==3.0,"wheel down clamps at the base 3x")
	check(game.arsenal.slot==old_slot and game.rifle_zoom_index==old_rifle,"optics input never changes weapon slot or rifle zoom")
	key(game,KEY_E)
	game._update_utility_hold(game._utility_down_at+game.WHEEL_HOLD_MS+4)
	var before_pick: int = game.utility_wheel.selection
	scroll(game,MOUSE_BUTTON_WHEEL_DOWN)
	check(game.utility_wheel.visible and game.utility_wheel.selection!=before_pick and not game._binoculars_active
		and not game._utility_radio.tuned,"E wheel has scroll priority and never activates radio on selection")
	key(game,KEY_ESCAPE)
	key(game,KEY_E,false)
	scroll(game,MOUSE_BUTTON_WHEEL_DOWN)
	check(game.arsenal.slot==posmod(old_slot+1,4) and not game.player.observation_fov,"after stowing, scroll swaps weapons as before")
	game.arsenal.select_weapon(old_slot)
	key(game,KEY_H)
	game.arsenal.select_weapon((old_slot+1)%4)
	game._tick_binoculars()
	check(not game._binoculars_active and not game.arsenal.observing and game.player.aim_fov==0.0,"swapping stows")
	key(game,KEY_H)
	game.player._set_motorcycle_active(true)
	game._tick_binoculars()
	check(not game._binoculars_active,"mounting stows")
	key(game,KEY_H)
	check(not game._binoculars_active,"cannot raise during vehicle travel")
	game.player._set_motorcycle_active(false)
	key(game,KEY_H)
	check(game._binoculars_active,"raising after dismount still works")
	game._pause(false)
	check(not game._binoculars_active and game.player.aim_fov==0.0 and not game.arsenal.observing,"pause clears the optic and its zoom")
	if bad==0:
		print("CRACKSHOT BINOCULARS PASS: bounded independent 3–50x, actual lens FOV, wheel routing, and clean equipment, ride, and menu transitions")
	quit(int(bad>0))
