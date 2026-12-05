extends MeshInstance3D
## Read-only world projection of the Atlas pin. One transparent quad, no
## actual light, scene render, collision, physics, streaming, or save state.
const BEAM := preload("res://shaders/atlas_beacon.gdshader")
const ARRIVAL_RADIUS := 10.0
const HEIGHT_MULTIPLIER := 5.0
const FAR_CORE_MAX := 62.0
var _pin := Vector2.INF
var _anchor := Vector3.ZERO

func _ready() -> void:
	name = "AtlasPinLight"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	var glow := ShaderMaterial.new()
	glow.shader = BEAM
	material_override = glow
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

func beyond_clip(eyes: Vector3,far_clip: float) -> bool:
	# Horizontal separation is a conservative lower bound on viewing range.
	return visible and Vector2(eyes.x-_anchor.x,eyes.z-_anchor.z).length()>far_clip

func update_pin(world: Node3D, pin: Vector2, feet: Vector3, eyes: Vector3, allowed: bool) -> void:
	if not allowed or not pin.is_finite():
		if not pin.is_finite():
			_pin = Vector2.INF
		hide()
		return
	var gap: Vector2 = world._map(feet) - pin
	var distance_sq := gap.length_squared()
	if distance_sq < ARRIVAL_RADIUS*ARRIVAL_RADIUS:
		hide()
		return
	if _pin!=pin:
		var at: Vector3 = world._world(pin)
		if not world.contains_position(at):
			hide()
			return
		var base: Vector3 = world.spawn_at_base()
		if Vector2(at.x,at.z).distance_squared_to(Vector2(base.x,base.z))<1.0:
			at.y = base.y
		else:
			at.y = world._rendered_height(pin)
			if at.y<world.WATER_LEVEL and world._water_depth(pin,world._cell(pin))>.01:
				at.y = world.WATER_LEVEL
		_anchor = at + Vector3.UP*.08
		_pin = pin
	var distance := sqrt(distance_sq)
	# Keep the core readable at map scale without turning nearby pins into
	# huge walls of light. Position always stays anchored to real terrain.
	var diameter := clampf(distance*.012,1.65,28.0)
	# Far pins retain a few pixels of apparent width instead of shrinking
	# to a nearly invisible single column at the highest render distance.
	diameter=maxf(diameter,minf(FAR_CORE_MAX,distance*.009))
	var height := HEIGHT_MULTIPLIER*clampf(145.0+distance*.095,155.0,420.0)
	var bearing := Vector2(eyes.x-_anchor.x,eyes.z-_anchor.z)
	if bearing.length_squared()>.01:
		rotation.y = atan2(bearing.x,bearing.y)
	scale = Vector3(diameter,height,1.0)
	global_position = _anchor + Vector3.UP*height*.5
	show()
