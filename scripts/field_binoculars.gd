extends RefCounted
## Independent observation optic; no target acquisition, traces or map writes.
const MAGNIFICATIONS := [3.0, 6.0, 9.0, 12.0, 16.0, 20.0, 25.0, 32.0, 40.0, 50.0]

const INSPECTION_STEPS := [1.5, 2.0, 3.0, 4.0, 6.0, 8.0]

static func steps(workshop: bool) -> Array:
	return INSPECTION_STEPS if workshop else MAGNIFICATIONS

static func fov(base: float, step: int, workshop: bool=false) -> float:
	return rad_to_deg(2.0*atan(tan(deg_to_rad(base*.5))/float(steps(workshop)[step])))

static func draw_mask(panel: Control, step: int, touch: bool, workshop: bool=false) -> void:
	var middle := panel.size*.5
	var radius := minf(middle.x*.67,middle.y*.74)
	var split := radius*.43
	var cover := Color("#050a11f5")
	var edge := Color("#98b6bc")
	# The outer contour of two overlapping lenses, with no dark overlap seam.
	var extent := middle.length()+8.0
	for i in 72:
		var a := Vector2.from_angle(TAU*float(i)/72.0)
		var b := Vector2.from_angle(TAU*float(i+1)/72.0)
		var pa := middle+a*_radius(a,split,radius)
		var pb := middle+b*_radius(b,split,radius)
		panel.draw_colored_polygon(PackedVector2Array([pa,middle+a*extent,middle+b*extent,pb]),cover)
		panel.draw_line(pa,pb,edge,1.8,true)
	var text := "%s   %s×   %s"%["INSPECTION" if workshop else "OBSERVATION",str(steps(workshop)[step]),"OPTICS / ZOOM" if touch else "SCROLL / Z ZOOM • H STOW"]
	panel.draw_string(ThemeDB.fallback_font,middle+Vector2(-182,radius+25),text,HORIZONTAL_ALIGNMENT_CENTER,364,14,edge)

static func _radius(ray: Vector2, split: float, radius: float) -> float:
	return absf(ray.x)*split+sqrt(maxf(0.0,radius*radius-split*split*ray.y*ray.y))
