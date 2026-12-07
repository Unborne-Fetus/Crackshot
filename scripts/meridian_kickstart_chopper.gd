extends Node3D
## 32 independent mesh panels, no gameplay vehicle or moving collision.
const MODEL := preload("res://art/meridian/kickstart_chopper.glb")
const FINISH := preload("res://assets/meridian_chopper_finish.gdshader")
const EXHAUST := preload("res://assets/meridian_chopper_exhaust.gdshader")
const LENGTH_METERS := 640.0
const PACK_SCALE := .0175
const MOUNT_EXTENSION_METERS := 32.0
const SHOW_CULL_MARGIN := 50000.0
const PANEL_COUNT := 32
const PER_PIPE := 9
const PUFF_LIFE := 1.85
const DISPLAY_TURN_RATE := .17
const PIPES := [Vector3(-2.38,1.56,.32),Vector3(-2.38,1.66,.44)]
const AXLES := [Vector3(-2.03,1.61,0.0),Vector3(2.61,1.62,0.0)]
# The authored lower rails rest on the existing mast collar; the wheels
# hang free and need no terrain contact in this suspended show.
const CRADLE := Vector3(.0,1.26,0.0)
var panels:Array[MeshInstance3D]=[]
var rest:Array[Transform3D]=[]
var looks:Array[ShaderMaterial]=[]
var model:Node3D
var mount:MeshInstance3D
var _anchor_world:=Vector3.INF
var _extent:=0.0
var smoke:MultiMeshInstance3D
var smoke_centers:=PackedVector3Array()
var smoke_payloads:=PackedColorArray()
var model_scale:=1.0
var packed_bottom:=0.0
var packed_top:=0.0
var packed_radius:=0.0
var idle_clock:=0.0
var wheel_roll := 0.0
var display_yaw := 0.0
var show_locked:=false
var _last_assembly:=-1.0
var _last_clip:=-1.0
var _shared_extent:=0.0

func build() -> void:
	model=MODEL.instantiate()
	add_child(model)
	panels.resize(PANEL_COUNT)
	rest.resize(PANEL_COUNT)
	var imported:=model.find_children("Panel*","MeshInstance3D",true,false)
	var bounds:=AABB()
	var first:=true
	var cached:Dictionary={}
	for item in imported:
		var panel:=item as MeshInstance3D
		var index:=int(str(panel.name).trim_prefix("Panel"))-1
		assert(index>=0 and index<PANEL_COUNT)
		# The GLB has a flat rig, with no hidden model/parent transforms.
		if panel.get_parent()!=model:
			panel.reparent(model)
		panels[index]=panel
		rest[index]=panel.transform
		var area:=panel.transform*panel.get_aabb()
		bounds=area if first else bounds.merge(area)
		first=false
		panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panel.extra_cull_margin=SHOW_CULL_MARGIN
		for surface in panel.mesh.get_surface_count():
			var original:=panel.mesh.surface_get_material(surface) as StandardMaterial3D
			if not is_instance_valid(original):
				continue
			if not cached.has(original):
				var mat:=ShaderMaterial.new()
				mat.shader=FINISH
				mat.set_shader_parameter(&"paint",original.albedo_color)
				mat.set_shader_parameter(&"metal",original.metallic)
				mat.set_shader_parameter(&"rough",original.roughness)
				cached[original]=mat
				looks.append(mat)
			panel.set_surface_override_material(surface,cached[original])
	model_scale=LENGTH_METERS/bounds.size.x
	scale=Vector3.ONE*model_scale
	_extent=bounds.size.length()*model_scale+MOUNT_EXTENSION_METERS
	for mat in looks:
		mat.set_shader_parameter(&"proxy_extent",_extent)
	# Pack into the original hatch; measure the actual transformed plates.
	_pose(0.0)
	packed_bottom=INF
	packed_top=-INF
	for panel in panels:
		var a:=panel.transform*panel.get_aabb()
		packed_bottom=minf(packed_bottom,(a.position.y-CRADLE.y)*model_scale)
		packed_top=maxf(packed_top,(a.end.y-CRADLE.y)*model_scale)
		for x:float in [a.position.x,a.end.x]:
			for z:float in [a.position.z,a.end.z]:
				packed_radius=maxf(packed_radius,Vector2(x,z).length()*model_scale)
	_last_assembly=-1.0
	model.position=-CRADLE
	_build_mount()
	_build_smoke()
	hide()

func _build_mount() -> void:
	# A fixed socket overlaps the original mast collar and reaches the
	# anchored cradle point of the enlarged display, not either wheel.
	mount=MeshInstance3D.new()
	mount.name="KickstartCradleMount"
	var socket:=CylinderMesh.new()
	socket.top_radius=1.65/model_scale
	socket.bottom_radius=1.18/model_scale
	socket.height=(MOUNT_EXTENSION_METERS+1.0)/model_scale
	socket.radial_segments=24
	mount.mesh=socket
	mount.position.y=-MOUNT_EXTENSION_METERS*.5/model_scale
	var finish:=ShaderMaterial.new()
	finish.shader=FINISH
	finish.set_shader_parameter(&"paint",Color("#56616b"))
	finish.set_shader_parameter(&"metal",.35)
	finish.set_shader_parameter(&"proxy_extent",_extent)
	mount.material_override=finish
	looks.append(finish)
	mount.extra_cull_margin=SHOW_CULL_MARGIN
	mount.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mount)
	mount.hide()

func _build_smoke() -> void:
	smoke=MultiMeshInstance3D.new()
	smoke.name="KickstartTwinExhaustPlumes"
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	var mat:=ShaderMaterial.new()
	mat.shader=EXHAUST
	mat.set_shader_parameter(&"proxy_extent",_extent)
	looks.append(mat)
	quad.material=mat
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=quad
	batch.instance_count=PER_PIPE*2
	smoke_centers.resize(PER_PIPE*2)
	smoke_payloads.resize(PER_PIPE*2)
	batch.custom_aabb=AABB(Vector3(-8,-3,-3),Vector3(16,10,6))
	smoke.multimesh=batch
	smoke.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.extra_cull_margin=SHOW_CULL_MARGIN
	model.add_child(smoke)
	smoke.hide()

func tick(assembly:float,delta:float) -> void:
	var locked:=assembly>=.9999
	if locked:
		idle_clock+=delta
		display_yaw=wrapf(display_yaw+delta*DISPLAY_TURN_RATE,-PI,PI)
		wheel_roll=fposmod(wheel_roll-delta*lerpf(0.0,4.6,smoothstep(0.0,.85,idle_clock)),TAU)
	elif show_locked:
		idle_clock=0.0
		wheel_roll=0.0
	if locked and (delta>0.0 or not show_locked) or not is_equal_approx(_last_assembly,assembly):
		_pose(assembly)
	_last_assembly=assembly
	show_locked=locked
	# Rotate and rock around the exact cradle contact point. Fade the
	# heading back to its packed orientation before entering the hatch.
	# The mast and mount remain stationary.
	if assembly<=.4:
		display_yaw=0.0
	var n:=sin(idle_clock*TAU*7.2)
	var rocking:=Vector3(n*.0012,0.0,sin(idle_clock*TAU*7.2+.65)*.0010) if locked else Vector3.ZERO
	var turn_gain:=smoothstep(.4,.9999,assembly)
	var pose:=Basis(Vector3.UP,display_yaw*turn_gain)*Basis.from_euler(rocking)
	model.transform=Transform3D(pose,-(pose*CRADLE))
	mount.visible=locked
	_sync_proxy_anchor()
	smoke.visible=locked
	if locked and delta>0.0:
		_update_smoke()

func _pose(assembly:float) -> void:
	for i in panels.size():
		var panel:=panels[i]
		var dst:=rest[i]
		if assembly>=.9999:
			if i<10:
				var axle:Vector3=AXLES[i/5]
				var turn:=Basis(Vector3.BACK,wheel_roll)
				dst=Transform3D(turn*dst.basis,axle+turn*(dst.origin-axle))
			panel.transform=dst
			continue
		var slot:=i%4
		var stowed:=CRADLE+Vector3((float(slot%2)-.5)*.067, .025+floorf(float(i)*.25)*.003,(float(slot/2)-.5)*.068)*.5
		var delay:=float(i%7)*.024+(float(i/8)*.065)
		var p:=smoothstep(0.0,1.0,clampf((assembly-delay)/(1.0-delay),0.0,1.0))
		var fold:=Quaternion(Vector3(1,.42,.26).normalized(),(.94+float(i%4)*.43)*(-1.0 if i%2==0 else 1.0))
		var turn:=fold.slerp(dst.basis.get_rotation_quaternion(),p)
		var scale_now:=lerpf(PACK_SCALE,1.0,p)
		var arc:=sin(PI*p)
		var center:=stowed.lerp(dst.origin,p)+Vector3(sin(float(i)*2.4)*.28,.65,cos(float(i)*2.4)*.31)*arc
		panel.transform=Transform3D(Basis(turn).scaled(Vector3.ONE*scale_now),center)

func _update_smoke() -> void:
	for i in range(PIPES.size()):
		var nozzle:Vector3=PIPES[i]
		for x in PER_PIPE:
			var offset:=float(x)/float(PER_PIPE)
			var life:=fposmod(idle_clock/PUFF_LIFE+offset+float(i)*.061,1.0)
			var size:=lerpf(.075,.63,life)
			var drift:=Vector3(-1.54*life,.12*life+.48*life*life,.13*sin(life*5.4+float(i))*life)
			var density:=smoothstep(0.0,.05,life)*(1.0-smoothstep(.36,1.0,life))
			var index:=i*PER_PIPE+x
			smoke_centers[index]=nozzle+drift
			smoke.multimesh.set_instance_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),smoke_centers[index]))
			smoke_payloads[index]=Color(density,offset,1.0-smoothstep(.07,.26,life),1.0)
			smoke.multimesh.set_instance_custom_data(index,smoke_payloads[index])

func set_shared_show_extent(extent:float) -> void:
	if is_equal_approx(extent,_shared_extent):
		return
	_shared_extent=extent
	for mat in looks:
		mat.set_shader_parameter(&"proxy_extent",maxf(_extent,extent))

func set_party_view_distance(clip:float) -> void:
	if is_equal_approx(_last_clip,clip):
		return
	_last_clip=clip
	for mat in looks:
		mat.set_shader_parameter(&"view_far",clip)
	_sync_proxy_anchor()

func _sync_proxy_anchor() -> void:
	var anchor:=global_position
	if anchor.is_equal_approx(_anchor_world):
		return
	_anchor_world=anchor
	for mat in looks:
		mat.set_shader_parameter(&"anchor_world",anchor)
