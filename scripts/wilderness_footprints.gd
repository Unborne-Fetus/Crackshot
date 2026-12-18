extends RefCounted
## Small, terrain-space atlas. No decals, extra physics bodies, or saved state.
const WIDTH:=640
const SPAN:=12.0
const CAP:=48
const HISTORY:=30.0
var _origin:=Vector2.INF
var _epoch:float
var _atlas:Image
var _texture:ImageTexture
var _steps:Array[Dictionary]=[]

func record(material:ShaderMaterial,point:Vector2,heading:Vector2,left:bool,gait:StringName,clock:float) -> void:
	var inside:=Rect2(_origin+Vector2.ONE*2.3,Vector2.ONE*(SPAN-4.6))
	var refresh:=_atlas==null or not inside.has_point(point) or clock-_epoch>12.0 or clock<_epoch
	if clock<_epoch: _steps.clear()
	while not _steps.is_empty() and clock-float(_steps[0].time)>HISTORY:
		_steps.pop_front()
	var pose:Dictionary={"point":point,"forward":heading,"side":(-1.0 if left else 1.0),
		"time":clock,"weight":(.90 if gait==&"sprint" else (.53 if gait==&"crouch" else .74))}
	_steps.append(pose)
	if _steps.size()>CAP: _steps.pop_front()
	if refresh:
		_origin=(point-Vector2.ONE*(SPAN*.5)).floor()
		_epoch=clock
		if _atlas==null: _atlas=Image.create_empty(WIDTH,WIDTH,false,Image.FORMAT_RGBA8)
		_atlas.fill(Color(0.,0.,0.,0.))
		for old:Dictionary in _steps: _draw(old)
	else:
		_draw(pose)
	if _texture==null:
		_texture=ImageTexture.create_from_image(_atlas)
		material.set_shader_parameter(&"wilderness_print_map",_texture)
	else:
		_texture.update(_atlas)
	material.set_shader_parameter(&"wilderness_print_origin",_origin)
	material.set_shader_parameter(&"wilderness_print_epoch",_epoch)
	material.set_shader_parameter(&"wilderness_print_until",clock+HISTORY)

func _draw(step:Dictionary) -> void:
	var position:Vector2=step.point
	var direction:Vector2=step.forward
	var side:=Vector2(-direction.y,direction.x)*float(step.side)
	var density:=float(WIDTH)/SPAN
	var pixel:Vector2=(position-_origin)*density
	var extent:=ceili(.23*density)
	var stamp:=Vector2i(pixel.floor())
	var time_code:=clampf((float(step.time)-_epoch+30.)/60.,0.,1.)
	var weight:float=step.weight
	for y in range(maxi(0,stamp.y-extent),mini(WIDTH,stamp.y+extent+1)):
		for x in range(maxi(0,stamp.x-extent),mini(WIDTH,stamp.x+extent+1)):
			var d:Vector2=(Vector2(x+.5,y+.5)-pixel)/density
			var v:=d.dot(direction)
			var u:=d.dot(side)+maxf(v,0.0)*.16
			var front:=Vector2(u/.083,(v-.065)/.109).length()
			var back:=Vector2((u+.008)/.058,(v+.095)/.071).length()
			var inset:=minf(front,back)
			var outline:=1.0-smoothstep(.85,1.13,inset)
			if outline<=.012: continue
			var grooves:=.60+.40*smoothstep(.17,.67,fposmod(v*28.0+absf(u)*7.2,1.0))
			var sole:=outline*grooves*weight
			var edge:=outline*smoothstep(.52,.91,inset)*weight*.66
			var alpha:=maxf(sole,edge)
			_atlas.set_pixel(x,y,Color(sole,edge,time_code*alpha,alpha))
