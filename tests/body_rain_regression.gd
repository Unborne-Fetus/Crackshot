extends RefCounted
## Shared material-only regression for the imported suit.

static func check_finish(body: Node3D,check: Callable) -> void:
	body.update_rain_finish(.25,0.0)
	check.call(not body._rain_finish.is_empty(),"suit has its own weather-responsive finishes")
	var dry_records: Array = body._rain_finish.values()
	for i in 12:
		body.update_rain_finish(.25,1.0)
	check.call(is_equal_approx(body._rain_amount,1.0),"sustained rain wets the on-foot suit")
	var shinier := false
	for record: Dictionary in dry_records:
		var local: StandardMaterial3D = record.material
		var original: StandardMaterial3D = record.source
		check.call(local!=original and is_equal_approx(original.roughness,record.roughness) and is_equal_approx(original.metallic_specular,record.specular),"rain cannot mutate the shared dry material")
		shinier=shinier or local.roughness<float(record.roughness)-.05
	check.call(shinier,"rain visibly lowers suit roughness")
	body.update_rain_finish(.25,NAN)
	check.call(is_equal_approx(body._rain_amount,1.0),"invalid exposure cannot alter the finish")
	for i in 40:
		body.update_rain_finish(.25,0.0)
	check.call(is_zero_approx(body._rain_amount),"suit dries after leaving the rain")
	for record: Dictionary in dry_records:
		check.call(is_equal_approx(record.material.roughness,record.roughness) and is_equal_approx(record.material.metallic_specular,record.specular),"dry finish is restored exactly")
