extends RefCounted
## Fit enlarged first-person presentation art without affecting the camera.

const SAFE_MARGIN := Vector2(.09,.09)
const FOCUS := Vector2(.59,.59)

# Only run on the first ordinary use of each enlarged style. Authored
# geometry is immutable between inspections; never scan it every frame.
static func mesh_bounds(base: Node3D) -> AABB:
	var total := AABB()
	var have_bounds := false
	var inverse := base.global_transform.affine_inverse()
	for node: Node in base.find_children("*","MeshInstance3D",true,false):
		var display := node as MeshInstance3D
		if display.layers==0 or not display.is_visible_in_tree() or display.mesh==null:
			continue
		var transformed := (inverse*display.global_transform) * display.get_aabb()
		total = total.merge(transformed) if have_bounds else transformed
		have_bounds = true
	return total

static func fit(camera: Camera3D, art: Node3D, hull: Node3D, bounds: AABB, weight: float) -> Vector3:
	if not bounds.has_volume() or weight<=0.0:
		return Vector3.ZERO
	var screen := camera.get_viewport().get_visible_rect()
	if screen.size.x<2.0 or screen.size.y<2.0:
		return Vector3.ZERO
	var view := camera.get_camera_transform()
	var render_pose := view.affine_inverse()*hull.global_transform
	var center := render_pose*bounds.get_center()
	var origin := screen.position
	var edges := _slope(camera,origin+screen.size*SAFE_MARGIN)
	var far_edges := _slope(camera,origin+screen.size*(Vector2.ONE-SAFE_MARGIN))
	var focus := _slope(camera,origin+screen.size*FOCUS)
	var depth := maxf(camera.near+.04,-center.z)
	# Fit all eight corners to the live viewport frustum. Preserve exact local
	# geometry scale and depth; change only the held art's viewport position.
	for i in 8:
		var p := render_pose*bounds.get_endpoint(i)-center
		depth=maxf(depth,camera.near+.04+p.z)
		depth=maxf(depth,(-edges.x*p.z-p.x)/maxf(.001,focus.x-edges.x))
		depth=maxf(depth,(far_edges.x*p.z+p.x)/maxf(.001,far_edges.x-focus.x))
		depth=maxf(depth,(-far_edges.y*p.z-p.y)/maxf(.001,focus.y-far_edges.y))
		depth=maxf(depth,(edges.y*p.z+p.y)/maxf(.001,edges.y-focus.y))
	var centered := Vector3(focus.x*depth,focus.y*depth,-depth)
	var local_basis: Basis = art.get_parent().global_basis
	return (local_basis.inverse()*view.basis*(centered-center))*weight

static func _slope(camera: Camera3D, pixel: Vector2) -> Vector2:
	var ray := camera.project_local_ray_normal(pixel)
	return Vector2(ray.x,ray.y)/maxf(.001,-ray.z)
